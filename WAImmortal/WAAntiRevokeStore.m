#import "WAAntiRevokeStore.h"
#import <UIKit/UIKit.h>
#include <os/lock.h>
#include <stdatomic.h>

static os_unfair_lock gWAIRevokedLock = OS_UNFAIR_LOCK_INIT;
static NSMutableOrderedSet<NSString *> *gWAIRevokedKeys = nil;
static BOOL gWAIRevokedDirty = NO;
static BOOL gWAIRevokedSaveScheduled = NO;
static NSUInteger gWAIRevokedRetryCount = 0;
static atomic_size_t gWAIRevokedCount = 0;
static const NSUInteger kWAIMaxRevokedKeys = 5000;
static const NSUInteger kWAIMaxRevokedWriteRetries = 3;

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
    });
    return queue;
}

size_t waimmortal_revokedStoreCount(void) {
    return atomic_load(&gWAIRevokedCount);
}

void waimmortal_preloadRevokedStoreAsync(void) {
    dispatch_async(waimmortal_revokedPersistQueue(), ^{
        waimmortal_ensureRevokedLoaded();
    });
}

void waimmortal_ensureRevokedLoaded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSMutableOrderedSet<NSString *> *loaded = [NSMutableOrderedSet orderedSet];
        NSString *path = waimmortal_revokedStorePath();
        if (path.length) {
            NSArray *arr = [NSArray arrayWithContentsOfFile:path];
            if ([arr isKindOfClass:[NSArray class]]) {
                for (id item in arr) {
                    if ([item isKindOfClass:[NSString class]] && ((NSString *)item).length > 0) {
                        [loaded addObject:(NSString *)item];
                    }
                }
            }
        }
        while (loaded.count > kWAIMaxRevokedKeys) {
            [loaded removeObjectAtIndex:0];
        }
        os_unfair_lock_lock(&gWAIRevokedLock);
        gWAIRevokedKeys = loaded;
        atomic_store(&gWAIRevokedCount, (size_t)loaded.count);
        os_unfair_lock_unlock(&gWAIRevokedLock);
    });
}

BOOL waimmortal_isMessageRevokedByKey(NSString *key) {
    waimmortal_ensureRevokedLoaded();
    if (atomic_load(&gWAIRevokedCount) == 0 || !key.length) return NO;
    os_unfair_lock_lock(&gWAIRevokedLock);
    BOOL found = [gWAIRevokedKeys containsObject:key];
    os_unfair_lock_unlock(&gWAIRevokedLock);
    return found;
}

static void waimmortal_writeRevokedStoreNow(void) {
    NSArray<NSString *> *snapshot = nil;
    os_unfair_lock_lock(&gWAIRevokedLock);
    gWAIRevokedSaveScheduled = NO;
    if (gWAIRevokedDirty && gWAIRevokedKeys) {
        gWAIRevokedDirty = NO;
        snapshot = [gWAIRevokedKeys.array copy];
    }
    os_unfair_lock_unlock(&gWAIRevokedLock);
    if (!snapshot) return;
    NSString *path = waimmortal_revokedStorePath();
    if (!path.length) return;
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    if ([snapshot writeToFile:path atomically:YES]) {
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
