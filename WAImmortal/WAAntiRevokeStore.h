#pragma once
#import <Foundation/Foundation.h>

FOUNDATION_EXPORT size_t waimmortal_revokedStoreCount(void);
FOUNDATION_EXPORT uint64_t waimmortal_revokedStoreGeneration(void);
FOUNDATION_EXPORT void waimmortal_ensureRevokedLoaded(void);
FOUNDATION_EXPORT void waimmortal_preloadRevokedStoreAsync(void);
FOUNDATION_EXPORT void waimmortal_preloadRevokedStoreAsyncWithCompletion(void (^onLoaded)(void));
FOUNDATION_EXPORT void waimmortal_reloadRevokedStoreAfterUnlockAsync(void (^onLoaded)(void));
FOUNDATION_EXPORT BOOL waimmortal_isMessageRevokedByKey(NSString *key);
FOUNDATION_EXPORT BOOL waimmortal_isMessageRevokedByKeyNonBlocking(NSString *key);
FOUNDATION_EXPORT void waimmortal_markMessageRevokedByKey(NSString *key, void (^onAdded)(void));
FOUNDATION_EXPORT void waimmortal_flushRevokedStoreIfNeeded(void);
FOUNDATION_EXPORT void waimmortal_flushRevokedStoreSync(void);
