#pragma once

#ifdef WAIMMORTAL_FULL
#import <Foundation/Foundation.h>

// Record only the first invocation per hook in this process, never arguments or message data.
extern void waimmortal_observeHook(const char *cls, SEL selector);
#define WAI_OBSERVE(cls, selector) do { \
    static dispatch_once_t observed; \
    dispatch_once(&observed, ^{ waimmortal_observeHook(#cls, selector); }); \
} while (0)
#else
#define WAI_OBSERVE(cls, selector) ((void)0)
#endif
