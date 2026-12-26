// Shared between WAImmortal (Full) and WAImmortal_Lite.
// Keep the spoof table here so both editions report identical versions.
#pragma once
#import <Foundation/Foundation.h>

#define WAIMMORTAL_VERSION "2027.1.7"

static inline BOOL waimmortal_machineMatches(NSString *machine, NSArray<NSString *> *prefixes, NSArray<NSString *> *exact) {
    for (NSString *p in prefixes) {
        if ([machine hasPrefix:p]) return YES;
    }
    for (NSString *e in exact) {
        if ([machine isEqualToString:e]) return YES;
    }
    return NO;
}

// profile: 0 = Auto (device-matched latest patched OS), 1 = Safe (latest patched build on the real major branch)
static inline void waimmortal_selectSpoofTarget(NSString *machine, NSInteger realMajor, NSInteger profile,
                                                NSString * __autoreleasing *outVersion,
                                                NSString * __autoreleasing *outBuild) {
    NSString *v15 = @"15.8.8",   *b15 = @"19H422";
    NSString *v16 = @"16.7.16",  *b16 = @"20H392";
    NSString *v17p = @"17.7.12", *b17p = @"21H472";
    NSString *v17 = @"17.7.2",   *b17 = @"21H221";
    NSString *v18  = @"18.7.13", *b18  = @"22H401";
    NSString *v26p = @"26.7.5",  *b26p = @"23H250";
    NSString *v26  = @"26.7.3",  *b26  = @"23H131";
    NSString *v27  = @"27.3.1",  *b27  = @"24C101";

    BOOL iPadOS17Cap = waimmortal_machineMatches(machine, @[], @[@"iPad7,1", @"iPad7,2", @"iPad7,3", @"iPad7,4", @"iPad7,5", @"iPad7,6"]);
    BOOL iPadOS26Cap = waimmortal_machineMatches(machine, @[@"iPad11,"], @[@"iPad8,1", @"iPad8,2", @"iPad8,3", @"iPad8,4", @"iPad8,5", @"iPad8,6", @"iPad8,7", @"iPad8,8"]);
    NSString *version = v27, *build = b27;

    if (profile == 1) {
        if (realMajor <= 15)                     { version = v15; build = b15; }
        else if (realMajor == 16)                { version = v16; build = b16; }
        else if (realMajor == 17)                { version = iPadOS17Cap ? v17p : v17; build = iPadOS17Cap ? b17p : b17; }
        else if (realMajor == 18)                { version = v18; build = b18; }
        else if (realMajor == 26)                { version = iPadOS26Cap ? v26p : v26; build = iPadOS26Cap ? b26p : b26; }
        else if (iPadOS26Cap)                    { version = v26p; build = b26p; }
        else                                     { version = v27; build = b27; }
    } else if (waimmortal_machineMatches(machine, @[@"iPhone8,", @"iPhone9,", @"iPod9,", @"iPad5,"], @[])) {
        version = v15; build = b15;
    } else if (waimmortal_machineMatches(machine, @[@"iPhone10,"], @[@"iPad6,3", @"iPad6,4", @"iPad6,7", @"iPad6,8", @"iPad6,11", @"iPad6,12"])) {
        version = v16; build = b16;
    } else if (iPadOS17Cap) {
        version = v17p; build = b17p;
    } else if (waimmortal_machineMatches(machine, @[@"iPhone11,"], @[@"iPad7,11", @"iPad7,12"])) {
        version = v18; build = b18;
    } else if (iPadOS26Cap) {
        version = v26p; build = b26p;
    } else if (waimmortal_machineMatches(machine, @[@"iPhone12,", @"iPhone13,", @"iPhone14,", @"iPhone15,", @"iPhone16,",
                                                    @"iPhone17,", @"iPhone18,", @"iPhone19,", @"iPad8,", @"iPad12,",
                                                    @"iPad13,", @"iPad14,", @"iPad15,", @"iPad16,", @"iPad17,"], @[])) {
        version = v27; build = b27;
    } else if (realMajor >= 17) {
        version = v27; build = b27;
    } else if (realMajor == 16) {
        version = v16; build = b16;
    } else {
        version = v15; build = b15;
    }
    if (outVersion) *outVersion = version;
    if (outBuild) *outBuild = build;
}

// Validates an optional custom spoof override ("27.3.2" + "24C105").
static inline BOOL waimmortal_isValidSpoofOverride(NSString *version, NSString *build) {
    if (![version isKindOfClass:[NSString class]] || ![build isKindOfClass:[NSString class]]) return NO;
    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *v = [version stringByTrimmingCharactersInSet:ws];
    NSString *b = [build stringByTrimmingCharactersInSet:ws];
    if (v.length < 3 || v.length > 16 || b.length < 4 || b.length > 16) return NO;
    BOOL sawDot = NO;
    unichar prev = 0;
    for (NSUInteger i = 0; i < v.length; i++) {
        unichar c = [v characterAtIndex:i];
        BOOL isDigit = (c >= '0' && c <= '9');
        if (c == '.') {
            if (i == 0 || i == v.length - 1 || prev == '.') return NO;
            sawDot = YES;
        } else if (!isDigit) {
            return NO;
        }
        prev = c;
    }
    if (!sawDot) return NO;
    for (NSUInteger i = 0; i < b.length; i++) {
        unichar c = [b characterAtIndex:i];
        BOOL ok = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z');
        if (!ok) return NO;
    }
    return YES;
}

// Returns the path to the optional Documents/WAImmortal.spoof override file.
static inline NSString *waimmortal_spoofOverrideFilePath(void) {
    return [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/WAImmortal.spoof"];
}

// Validates that a custom spoof override is well-formed, fits the sysctl buffer, and is not older than realVersion.
static inline BOOL waimmortal_isUsableSpoofOverride(NSString *version, NSString *build, NSString *realVersion) {
    if (!waimmortal_isValidSpoofOverride(version, build)) return NO;
    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *v = [version stringByTrimmingCharactersInSet:ws];
    NSString *b = [build stringByTrimmingCharactersInSet:ws];
    if ([b lengthOfBytesUsingEncoding:NSUTF8StringEncoding] >= 32) return NO;
    BOOL realIsNumeric = (realVersion.length > 0 && [realVersion characterAtIndex:0] >= '0' && [realVersion characterAtIndex:0] <= '9');
    if (realIsNumeric && [v compare:realVersion options:NSNumericSearch] == NSOrderedAscending) return NO;
    return YES;
}

// Reads optional Documents/WAImmortal.spoof ("<version> <build>"), shared by Full, Lite and Settings UI.
static inline BOOL waimmortal_readFileSpoofOverride(NSString * __autoreleasing *outVersion, NSString * __autoreleasing *outBuild) {
    NSString *overridePath = waimmortal_spoofOverrideFilePath();
    NSString *fileText = [NSString stringWithContentsOfFile:overridePath encoding:NSUTF8StringEncoding error:nil];
    if (!fileText.length) return NO;
    NSArray<NSString *> *parts = [fileText componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSMutableArray<NSString *> *tokens = [NSMutableArray arrayWithCapacity:2];
    for (NSString *p in parts) {
        if (p.length > 0) {
            [tokens addObject:p];
            if (tokens.count == 2) break;
        }
    }
    if (tokens.count == 2 && waimmortal_isValidSpoofOverride(tokens[0], tokens[1])) {
        if (outVersion) *outVersion = tokens[0];
        if (outBuild) *outBuild = tokens[1];
        return YES;
    }
    return NO;
}

// Extensions (share, notification service, intents, widgets) must never load the tweak's UI hooks.
static inline BOOL waimmortal_isAppExtensionProcess(void) {
    NSBundle *main = [NSBundle mainBundle];
    if ([[main bundlePath] hasSuffix:@".appex"]) return YES;
    if ([main objectForInfoDictionaryKey:@"NSExtension"] != nil) return YES;
    return [[main bundleIdentifier] hasSuffix:@"Extension"];
}
