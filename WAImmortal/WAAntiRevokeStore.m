#import "WAAntiRevokeStore.h"
#import <UIKit/UIKit.h>
#include <os/lock.h>
#include <stdatomic.h>
#include <time.h>

enum {
    kWAIRevokedStateUnloaded = 0,
    kWAIRevokedStateLoaded = 1,
    kWAIRevokedStateLoadFailed = 2,
};

static os_unfair_lock gWAIRevokedLock = OS_UNFAIR_LOCK_INIT;
static NSMutableOrderedSet<NSString *> *gWAIRevokedKeys = nil;
static BOOL gWAIRevokedDirty = NO;
static BOOL gWAIRevokedSaveScheduled = NO;
static uint64_t gWAIRevokedLastLoadAttemptNs = 0;
static NSUInteger gWAIRevokedRetryCount = 0;
static atomic_size_t gWAIRevokedCount = 0;
static atomic_uint_fast64_t gWAIRevokedGeneration = 1;
static atomic_int gWAIRevokedLoadState = kWAIRevokedStateUnloaded;
static BOOL gWAIPreloadInFlight = NO;
static BOOL gWAIPreloadForcePending = NO;
static NSMutableArray<void (^)(void)> *gWAIPreloadCompletions = nil;
static char kWAIRevokedPersistQueueKey;
static const NSUInteger kWAIMaxRevokedKeys = 5000;
static const NSUInteger kWAIMaxRevokedWriteRetries = 3;
static const uint64_t kWAILoadRetryIntervalNs = 2000000000ULL;

static NSString *waimmortal_revokedStorePath(void) {
    NSString *appSupport = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
    if (!appSupport.length) return nil;
    return [[appSupport stringByAppendingPathComponent:@"WAImmortal"] stringByAppendingPathComponent:@"revoked_messages.plist"];
}

static dispatch_queue_t waimmortal_revokedPersistQueue(void) {
    static dispatch_queue_t queue = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        queue = dispatch_queue_create("com.turkbro.waimmortal.revoked.persist", DISPATCH_QUEUE_SERIAL);
        dispatch_queue_set_specific(queue, &kWAIRevokedPersistQueueKey, &kWAIRevokedPersistQueueKey, NULL);
    });
    return queue;
}

size_t waimmortal_revokedStoreCount(void) {
    return atomic_load(&gWAIRevokedCount);
}

uint64_t waimmortal_revokedStoreGeneration(void) {
    return (uint64_t)atomic_load(&gWAIRevokedGeneration);
}

static void waimmortal_writeRevokedStoreNow(void);

static BOOL waimmortal_loadRevokedStoreOnPersistQueue(BOOL force) {
    if (atomic_load(&gWAIRevokedLoadState) == kWAIRevokedStateLoaded) return YES;

    uint64_t nowNs = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    os_unfair_lock_lock(&gWAIRevokedLock);
    int curState = atomic_load(&gWAIRevokedLoadState);
    if (curState == kWAIRevokedStateLoaded) {
        os_unfair_lock_unlock(&gWAIRevokedLock);
        return YES;
    }
    if (!force && curState == kWAIRevokedStateLoadFailed &&
        gWAIRevokedLastLoadAttemptNs != 0 && nowNs - gWAIRevokedLastLoadAttemptNs < kWAILoadRetryIntervalNs) {
        os_unfair_lock_unlock(&gWAIRevokedLock);
        return NO;
    }
    gWAIRevokedLastLoadAttemptNs = nowNs;
    os_unfair_lock_unlock(&gWAIRevokedLock);

    BOOL loadSucceeded = NO;
    NSMutableOrderedSet<NSString *> *loaded = nil;
    NSString *path = waimmortal_revokedStorePath();
    if (path.length) {
        NSError *readErr = nil;
        NSData *raw = [NSData dataWithContentsOfFile:path options:0 error:&readErr];
        if (raw) {
            id parsed = [NSPropertyListSerialization propertyListWithData:raw
                                                                  options:NSPropertyListImmutable
                                                                   format:NULL
                                                                    error:nil];
            if ([parsed isKindOfClass:[NSArray class]]) {
                loaded = [NSMutableOrderedSet orderedSet];
                for (id item in (NSArray *)parsed) {
                    if ([item isKindOfClass:[NSString class]] && ((NSString *)item).length > 0) {
                        [loaded addObject:(NSString *)item];
                    }
                }
                loadSucceeded = YES;
            } else {
                NSString *corruptPath = [path stringByAppendingString:@".corrupt"];
                NSFileManager *fm = [NSFileManager defaultManager];
                [fm removeItemAtPath:corruptPath error:nil];
                NSError *moveErr = nil;
                if ([fm moveItemAtPath:path toPath:corruptPath error:&moveErr]) {
                    NSLog(@"[WAImmortal] Quarantined corrupt revoked_messages.plist to .corrupt and reset store");
                    loaded = [NSMutableOrderedSet orderedSet];
                    loadSucceeded = YES;
                } else {
                    NSLog(@"[WAImmortal] Failed to quarantine corrupt revoked_messages.plist (%@); keeping original file untouched", moveErr.localizedDescription ?: @"unknown error");
                }
            }
        } else if ([readErr.domain isEqualToString:NSCocoaErrorDomain] &&
                   readErr.code == NSFileReadNoSuchFileError &&
                   ![[NSFileManager defaultManager] fileExistsAtPath:path]) {
            loaded = [NSMutableOrderedSet orderedSet];
            loadSucceeded = YES;
        }
    }

    BOOL scheduleMergedWrite = NO;
    os_unfair_lock_lock(&gWAIRevokedLock);
    if (loadSucceeded) {
        BOOL mergedInMemory = NO;
        if (gWAIRevokedKeys.count > 0) {
            for (NSString *key in gWAIRevokedKeys) {
                if (![loaded containsObject:key]) {
                    [loaded addObject:key];
                    mergedInMemory = YES;
                }
            }
        }
        while (loaded.count > kWAIMaxRevokedKeys) {
            [loaded removeObjectAtIndex:0];
        }
        gWAIRevokedKeys = loaded;
        atomic_store(&gWAIRevokedCount, (size_t)loaded.count);
        if (loaded.count > 0) {
            atomic_fetch_add(&gWAIRevokedGeneration, 1);
        }
        if (mergedInMemory) {
            gWAIRevokedDirty = YES;
            if (!gWAIRevokedSaveScheduled) {
                gWAIRevokedSaveScheduled = YES;
                scheduleMergedWrite = YES;
            }
        }
        atomic_store(&gWAIRevokedLoadState, kWAIRevokedStateLoaded);
    } else {
        atomic_store(&gWAIRevokedLoadState, kWAIRevokedStateLoadFailed);
    }
    os_unfair_lock_unlock(&gWAIRevokedLock);
    if (scheduleMergedWrite) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), waimmortal_revokedPersistQueue(), ^{
            waimmortal_writeRevokedStoreNow();
        });
    }
    return loadSucceeded;
}

static BOOL waimmortal_loadRevokedStore(BOOL force) {
    if (atomic_load(&gWAIRevokedLoadState) == kWAIRevokedStateLoaded) return YES;
    dispatch_queue_t q = waimmortal_revokedPersistQueue();
    if (dispatch_get_specific(&kWAIRevokedPersistQueueKey) == &kWAIRevokedPersistQueueKey) {
        return waimmortal_loadRevokedStoreOnPersistQueue(force);
    }
    __block BOOL loaded = NO;
    dispatch_sync(q, ^{
        loaded = waimmortal_loadRevokedStoreOnPersistQueue(force);
    });
    return loaded;
}

static void waimmortal_preloadRevokedStoreAsyncInternal(BOOL force, void (^onLoaded)(void)) {
    if (atomic_load(&gWAIRevokedLoadState) == kWAIRevokedStateLoaded) return;

    os_unfair_lock_lock(&gWAIRevokedLock);
    if (atomic_load(&gWAIRevokedLoadState) == kWAIRevokedStateLoaded) {
        os_unfair_lock_unlock(&gWAIRevokedLock);
        return;
    }
    if (onLoaded) {
        if (!gWAIPreloadCompletions) {
            gWAIPreloadCompletions = [NSMutableArray array];
        }
        void (^copied)(void) = [onLoaded copy];
        if (gWAIPreloadCompletions.count < 64 && ![gWAIPreloadCompletions containsObject:copied]) {
            [gWAIPreloadCompletions addObject:copied];
        }
    }
    if (force) {
        gWAIPreloadForcePending = YES;
    }
    if (gWAIPreloadInFlight) {
        os_unfair_lock_unlock(&gWAIRevokedLock);
        return;
    }
    gWAIPreloadInFlight = YES;
    BOOL shouldForce = force || gWAIPreloadForcePending;
    gWAIPreloadForcePending = NO;
    os_unfair_lock_unlock(&gWAIRevokedLock);

    dispatch_async(waimmortal_revokedPersistQueue(), ^{
        BOOL forceAttempt = shouldForce;
        for (;;) {
            BOOL loaded = waimmortal_loadRevokedStore(forceAttempt);
            NSArray<void (^)(void)> *completions = nil;
            os_unfair_lock_lock(&gWAIRevokedLock);
            if (!loaded && gWAIPreloadForcePending) {
                gWAIPreloadForcePending = NO;
                forceAttempt = YES;
                os_unfair_lock_unlock(&gWAIRevokedLock);
                continue;
            }
            gWAIPreloadInFlight = NO;
            gWAIPreloadForcePending = NO;
            if (gWAIPreloadCompletions.count > 0) {
                completions = [gWAIPreloadCompletions copy];
                [gWAIPreloadCompletions removeAllObjects];
            }
            os_unfair_lock_unlock(&gWAIRevokedLock);
            if (loaded && completions.count > 0) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    for (void (^block)(void) in completions) {
                        block();
                    }
                });
            }
            break;
        }
    });
}

void waimmortal_preloadRevokedStoreAsyncWithCompletion(void (^onLoaded)(void)) {
    waimmortal_preloadRevokedStoreAsyncInternal(NO, onLoaded);
}

void waimmortal_reloadRevokedStoreAfterUnlockAsync(void (^onLoaded)(void)) {
    waimmortal_preloadRevokedStoreAsyncInternal(YES, onLoaded);
}

void waimmortal_preloadRevokedStoreAsync(void) {
    waimmortal_preloadRevokedStoreAsyncWithCompletion(nil);
}

void waimmortal_ensureRevokedLoaded(void) {
    if (atomic_load(&gWAIRevokedLoadState) == kWAIRevokedStateLoaded) return;
    waimmortal_loadRevokedStore(NO);
}

BOOL waimmortal_isMessageRevokedByKeyNonBlocking(NSString *key) {
    if (atomic_load(&gWAIRevokedCount) == 0 || !key.length) return NO;
    os_unfair_lock_lock(&gWAIRevokedLock);
    BOOL found = [gWAIRevokedKeys containsObject:key];
    os_unfair_lock_unlock(&gWAIRevokedLock);
    return found;
}

BOOL waimmortal_isMessageRevokedByKey(NSString *key) {
    waimmortal_ensureRevokedLoaded();
    return waimmortal_isMessageRevokedByKeyNonBlocking(key);
}

static void waimmortal_writeRevokedStoreNow(void) {
    // Never overwrite an existing store file whose initial load failed (e.g. Data Protection lock or failed quarantine).
    if (atomic_load(&gWAIRevokedLoadState) != kWAIRevokedStateLoaded &&
        !waimmortal_loadRevokedStore(YES)) {
        os_unfair_lock_lock(&gWAIRevokedLock);
        gWAIRevokedSaveScheduled = NO;
        os_unfair_lock_unlock(&gWAIRevokedLock);
        return;
    }

    NSString *path = waimmortal_revokedStorePath();
    if (!path.length) {
        os_unfair_lock_lock(&gWAIRevokedLock);
        gWAIRevokedSaveScheduled = NO;
        os_unfair_lock_unlock(&gWAIRevokedLock);
        return;
    }

    NSArray<NSString *> *snapshot = nil;
    os_unfair_lock_lock(&gWAIRevokedLock);
    gWAIRevokedSaveScheduled = NO;
    if (gWAIRevokedDirty && gWAIRevokedKeys) {
        gWAIRevokedDirty = NO;
        snapshot = [gWAIRevokedKeys.array copy];
    }
    os_unfair_lock_unlock(&gWAIRevokedLock);
    if (!snapshot) return;
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    NSError *serErr = nil;
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:snapshot
                                                              format:NSPropertyListBinaryFormat_v1_0
                                                             options:0
                                                               error:&serErr];
    if (data && [data writeToFile:path options:NSDataWritingAtomic error:nil]) {
        [[NSURL fileURLWithPath:path] setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
        os_unfair_lock_lock(&gWAIRevokedLock);
        gWAIRevokedRetryCount = 0;
        os_unfair_lock_unlock(&gWAIRevokedLock);
    } else {
        BOOL retry = NO;
        os_unfair_lock_lock(&gWAIRevokedLock);
        gWAIRevokedDirty = YES;
        if (!gWAIRevokedSaveScheduled && gWAIRevokedRetryCount < kWAIMaxRevokedWriteRetries) {
            gWAIRevokedSaveScheduled = YES;
            gWAIRevokedRetryCount++;
            retry = YES;
        }
        os_unfair_lock_unlock(&gWAIRevokedLock);
        if (retry) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), waimmortal_revokedPersistQueue(), ^{
                waimmortal_writeRevokedStoreNow();
            });
        }
    }
}

void waimmortal_flushRevokedStoreIfNeeded(void) {
    os_unfair_lock_lock(&gWAIRevokedLock);
    BOOL dirty = gWAIRevokedDirty;
    os_unfair_lock_unlock(&gWAIRevokedLock);
    if (!dirty) return;

    void (^endBGTask)(void) = nil;
    if ([NSThread isMainThread]) {
        UIApplication *app = [UIApplication sharedApplication];
        if (app.applicationState != UIApplicationStateActive) {
            __block BOOL ended = NO;
            __block UIBackgroundTaskIdentifier taskID = UIBackgroundTaskInvalid;
            void (^finish)(void) = ^{
                if (ended || taskID == UIBackgroundTaskInvalid) return;
                ended = YES;
                UIBackgroundTaskIdentifier idToEnd = taskID;
                taskID = UIBackgroundTaskInvalid;
                [app endBackgroundTask:idToEnd];
            };
            taskID = [app beginBackgroundTaskWithName:@"WAImmortalRevokedFlush" expirationHandler:finish];
            if (taskID != UIBackgroundTaskInvalid) {
                endBGTask = finish;
            }
        }
    }
    dispatch_async(waimmortal_revokedPersistQueue(), ^{
        @try {
            waimmortal_writeRevokedStoreNow();
        } @finally {
            if (endBGTask) {
                dispatch_async(dispatch_get_main_queue(), endBGTask);
            }
        }
    });
}

BOOL waimmortal_flushRevokedStoreSync(void) {
    // The writer clears dirty before serializing. Always join its queue before testing the flag.
    __block BOOL saved = NO;
    void (^flush)(void) = ^{
        os_unfair_lock_lock(&gWAIRevokedLock);
        BOOL dirty = gWAIRevokedDirty;
        os_unfair_lock_unlock(&gWAIRevokedLock);
        if (dirty) waimmortal_writeRevokedStoreNow();
        os_unfair_lock_lock(&gWAIRevokedLock);
        saved = !gWAIRevokedDirty;
        os_unfair_lock_unlock(&gWAIRevokedLock);
    };
    dispatch_queue_t q = waimmortal_revokedPersistQueue();
    if (dispatch_get_specific(&kWAIRevokedPersistQueueKey) == &kWAIRevokedPersistQueueKey) {
        flush();
    } else {
        dispatch_sync(q, flush);
    }
    return saved;
}

void waimmortal_markMessageRevokedByKey(NSString *key, void (^onAdded)(void)) {
    if (!key.length) return;
    waimmortal_ensureRevokedLoaded();
    BOOL added = NO;
    BOOL scheduleWrite = NO;
    os_unfair_lock_lock(&gWAIRevokedLock);
    if (!gWAIRevokedKeys) gWAIRevokedKeys = [NSMutableOrderedSet orderedSet];
    if (![gWAIRevokedKeys containsObject:key]) {
        [gWAIRevokedKeys addObject:key];
        while (gWAIRevokedKeys.count > kWAIMaxRevokedKeys) {
            [gWAIRevokedKeys removeObjectAtIndex:0];
        }
        atomic_store(&gWAIRevokedCount, (size_t)gWAIRevokedKeys.count);
        atomic_fetch_add(&gWAIRevokedGeneration, 1);
        gWAIRevokedDirty = YES;
        gWAIRevokedRetryCount = 0;
        added = YES;
        if (!gWAIRevokedSaveScheduled) {
            gWAIRevokedSaveScheduled = YES;
            scheduleWrite = YES;
        }
    }
    os_unfair_lock_unlock(&gWAIRevokedLock);

    if (scheduleWrite) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), waimmortal_revokedPersistQueue(), ^{
            waimmortal_writeRevokedStoreNow();
        });
    }
    if (added && onAdded) {
        dispatch_async(dispatch_get_main_queue(), onAdded);
    }
}
