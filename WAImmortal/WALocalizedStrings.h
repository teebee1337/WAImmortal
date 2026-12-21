// Compiled-in UI localization helper for WAImmortal.
// Avoids external .lproj bundles so rootless, rootful and standalone jailed dylibs all localize identically.
#pragma once
#import <Foundation/Foundation.h>

static inline BOOL waimmortal_isTurkishUI(void) {
    static BOOL isTR = NO;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSString *lang = [NSLocale preferredLanguages].firstObject ?: @"en";
        isTR = [lang.lowercaseString hasPrefix:@"tr"];
    });
    return isTR;
}

#define WAI_LOC(en, tr) (waimmortal_isTurkishUI() ? (tr) : (en))
