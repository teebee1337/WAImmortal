// Shared OS-update banner & Quick Promotion detection helpers for WAImmortal (Full & Lite).
#pragma once
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

static BOOL waimmortal_isProxyObject(id obj) {
    if (!obj) return YES;
    Class cls = object_getClass(obj);
    if (!cls || class_isMetaClass(cls)) return YES;
    Class proxyClass = [NSProxy class];
    while (cls) {
        if (cls == proxyClass) return YES;
        cls = class_getSuperclass(cls);
    }
    return NO;
}

static BOOL waimmortal_inheritsFromNSObject(Class cls) {
    Class root = [NSObject class];
    while (cls) {
        if (cls == root) return YES;
        cls = class_getSuperclass(cls);
    }
    return NO;
}

static inline BOOL waimmortal_containsLiteralCI(NSString *haystack, NSString *needle) {
    return [haystack rangeOfString:needle options:(NSCaseInsensitiveSearch | NSLiteralSearch)].location != NSNotFound;
}

static BOOL waimmortal_containsWordCI(NSString *haystack, NSString *word) {
    NSUInteger len = haystack.length;
    NSUInteger wordLen = word.length;
    if (!len || !wordLen || len < wordLen) return NO;
    NSCharacterSet *alnum = [NSCharacterSet alphanumericCharacterSet];
    NSRange searchRange = NSMakeRange(0, len);
    while (searchRange.location < len) {
        NSRange found = [haystack rangeOfString:word
                                        options:(NSCaseInsensitiveSearch | NSLiteralSearch)
                                          range:searchRange];
        if (found.location == NSNotFound) return NO;
        BOOL leftOK = (found.location == 0) || ![alnum characterIsMember:[haystack characterAtIndex:found.location - 1]];
        NSUInteger after = NSMaxRange(found);
        BOOL rightOK = (after >= len) || ![alnum characterIsMember:[haystack characterAtIndex:after]];
        if (leftOK && rightOK) return YES;
        searchRange.location = found.location + 1;
        searchRange.length = len - searchRange.location;
    }
    return NO;
}

static NSCache<NSString *, NSNumber *> *waimmortal_osWarningTextCache(void) {
    static NSCache<NSString *, NSNumber *> *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [[NSCache alloc] init];
        cache.countLimit = 256;
    });
    return cache;
}

static BOOL waimmortal_textIsOSUpdateWarningUncached(NSString *rawText) {
    NSString *text = rawText.precomposedStringWithCanonicalMapping ?: rawText;
    if (waimmortal_containsLiteralCI(text, @"iOS update required") ||
        waimmortal_containsLiteralCI(text, @"Update your software to protect your account") ||
        waimmortal_containsLiteralCI(text, @"software to log back in") ||
        waimmortal_containsLiteralCI(text, @"Update your phone's software") ||
        waimmortal_containsLiteralCI(text, @"Update your phone to a newer version of iOS") ||
        waimmortal_containsLiteralCI(text, @"stop supporting this version of iOS") ||
        waimmortal_containsLiteralCI(text, @"Update to the latest version of iOS") ||
        waimmortal_containsLiteralCI(text, @"unsupported version of iOS") ||
        waimmortal_containsLiteralCI(text, @"WhatsApp will stop supporting") ||
        waimmortal_containsLiteralCI(text, @"no longer supports older versions of iOS") ||
        waimmortal_containsLiteralCI(text, @"no longer supports your phone") ||
        waimmortal_containsLiteralCI(text, @"Settings > General > Software Update") ||
        // Turkish
        waimmortal_containsLiteralCI(text, @"iOS güncellemesi gerekli") ||
        waimmortal_containsLiteralCI(text, @"telefonunuzun yazılımını güncelleyin") ||
        waimmortal_containsLiteralCI(text, @"yazılımınızı güncelleyin") ||
        waimmortal_containsLiteralCI(text, @"iOS sürümünü desteklemeyi durduracak") ||
        waimmortal_containsLiteralCI(text, @"Ayarlar > Genel > Yazılım Güncelleme") ||
        // Spanish
        waimmortal_containsLiteralCI(text, @"actualización de iOS") ||
        waimmortal_containsLiteralCI(text, @"dejará de ser compatible con esta versión de iOS") ||
        waimmortal_containsLiteralCI(text, @"actualiza el software de tu teléfono") ||
        waimmortal_containsLiteralCI(text, @"Configuración > General > Actualización de software") ||
        waimmortal_containsLiteralCI(text, @"Ajustes > General > Actualización de software") ||
        // Portuguese
        waimmortal_containsLiteralCI(text, @"atualização do iOS") ||
        waimmortal_containsLiteralCI(text, @"deixará de ser compatível com esta versão do iOS") ||
        waimmortal_containsLiteralCI(text, @"atualize o software do seu aparelho") ||
        waimmortal_containsLiteralCI(text, @"Ajustes > Geral > Atualização de Software") ||
        // French
        waimmortal_containsLiteralCI(text, @"mise à jour iOS") ||
        waimmortal_containsLiteralCI(text, @"ne prendra plus en charge cette version d'iOS") ||
        waimmortal_containsLiteralCI(text, @"mettez à jour le logiciel de votre téléphone") ||
        waimmortal_containsLiteralCI(text, @"Réglages > Général > Mise à jour logicielle") ||
        // German
        waimmortal_containsLiteralCI(text, @"iOS-Update erforderlich") ||
        waimmortal_containsLiteralCI(text, @"unterstützt diese iOS-Version nicht mehr") ||
        waimmortal_containsLiteralCI(text, @"aktualisiere die Software deines Telefons") ||
        waimmortal_containsLiteralCI(text, @"Einstellungen > Allgemein > Softwareupdate") ||
        // Italian
        waimmortal_containsLiteralCI(text, @"aggiornamento di iOS") ||
        waimmortal_containsLiteralCI(text, @"non supporterà più questa versione di iOS") ||
        waimmortal_containsLiteralCI(text, @"aggiorna il software del telefono") ||
        waimmortal_containsLiteralCI(text, @"Impostazioni > Generali > Aggiornamento software") ||
        // Arabic
        waimmortal_containsLiteralCI(text, @"تحديث نظام iOS") ||
        waimmortal_containsLiteralCI(text, @"تحديث برنامج هاتفك") ||
        waimmortal_containsLiteralCI(text, @"سيتوقف واتساب عن دعم") ||
        waimmortal_containsLiteralCI(text, @"الإعدادات > عام > تحديث البرنامج") ||
        // Russian
        waimmortal_containsLiteralCI(text, @"обновление iOS") ||
        waimmortal_containsLiteralCI(text, @"прекратит поддержку этой версии iOS") ||
        waimmortal_containsLiteralCI(text, @"обновите ПО") ||
        waimmortal_containsLiteralCI(text, @"Настройки > Основные > Обновление ПО") ||
        // Indonesian
        waimmortal_containsLiteralCI(text, @"pembaruan iOS") ||
        waimmortal_containsLiteralCI(text, @"tidak lagi mendukung versi iOS") ||
        waimmortal_containsLiteralCI(text, @"perbarui perangkat lunak ponsel") ||
        waimmortal_containsLiteralCI(text, @"Pengaturan > Umum > Pembaruan Perangkat Lunak")) {
        return YES;
    }
    BOOL mentionsOS = (waimmortal_containsWordCI(text, @"iOS") ||
                       waimmortal_containsLiteralCI(text, @"operating system") ||
                       waimmortal_containsLiteralCI(text, @"phone's software") ||
                       waimmortal_containsLiteralCI(text, @"device's software") ||
                       waimmortal_containsLiteralCI(text, @"your software") ||
                       waimmortal_containsLiteralCI(text, @"işletim sistemi") ||
                       waimmortal_containsLiteralCI(text, @"yazılım") ||
                       waimmortal_containsLiteralCI(text, @"sistema operativo") ||
                       waimmortal_containsLiteralCI(text, @"sistema operacional") ||
                       waimmortal_containsLiteralCI(text, @"système d'exploitation") ||
                       waimmortal_containsLiteralCI(text, @"logiciel") ||
                       waimmortal_containsLiteralCI(text, @"Betriebssystem") ||
                       waimmortal_containsLiteralCI(text, @"نظام التشغيل") ||
                       waimmortal_containsLiteralCI(text, @"операционной системы") ||
                       waimmortal_containsLiteralCI(text, @"sistem operasi") ||
                       waimmortal_containsLiteralCI(text, @"perangkat lunak"));
    if (mentionsOS &&
        (waimmortal_containsLiteralCI(text, @"Software Update") ||
         waimmortal_containsLiteralCI(text, @"protect your account") ||
         waimmortal_containsLiteralCI(text, @"security update") ||
         waimmortal_containsLiteralCI(text, @"continue using WhatsApp") ||
         waimmortal_containsLiteralCI(text, @"newer version") ||
         waimmortal_containsLiteralCI(text, @"latest version") ||
         waimmortal_containsLiteralCI(text, @"outdated") ||
         waimmortal_containsLiteralCI(text, @"Yazılım Güncelleme") ||
         waimmortal_containsLiteralCI(text, @"hesabınızı korumak") ||
         waimmortal_containsLiteralCI(text, @"güvenlik güncellemesi") ||
         waimmortal_containsLiteralCI(text, @"kullanmaya devam etmek") ||
         waimmortal_containsLiteralCI(text, @"daha yeni bir sürüm") ||
         waimmortal_containsLiteralCI(text, @"actualización de software") ||
         waimmortal_containsLiteralCI(text, @"proteger tu cuenta") ||
         waimmortal_containsLiteralCI(text, @"versión más reciente") ||
         waimmortal_containsLiteralCI(text, @"atualização de software") ||
         waimmortal_containsLiteralCI(text, @"proteger sua conta") ||
         waimmortal_containsLiteralCI(text, @"versão mais recente") ||
         waimmortal_containsLiteralCI(text, @"mise à jour logicielle") ||
         waimmortal_containsLiteralCI(text, @"protéger votre compte") ||
         waimmortal_containsLiteralCI(text, @"version plus récente") ||
         waimmortal_containsLiteralCI(text, @"Softwareupdate") ||
         waimmortal_containsLiteralCI(text, @"Konto zu schützen") ||
         waimmortal_containsLiteralCI(text, @"neuere Version") ||
         waimmortal_containsLiteralCI(text, @"aggiornamento software") ||
         waimmortal_containsLiteralCI(text, @"proteggere il tuo account") ||
         waimmortal_containsLiteralCI(text, @"versione più recente") ||
         waimmortal_containsLiteralCI(text, @"تحديث البرنامج") ||
         waimmortal_containsLiteralCI(text, @"لحماية حسابك") ||
         waimmortal_containsLiteralCI(text, @"إصدار أحدث") ||
         waimmortal_containsLiteralCI(text, @"обновление ПО") ||
         waimmortal_containsLiteralCI(text, @"защитить ваш аккаунт") ||
         waimmortal_containsLiteralCI(text, @"более новую версию") ||
         waimmortal_containsLiteralCI(text, @"pembaruan perangkat lunak") ||
         waimmortal_containsLiteralCI(text, @"melindungi akun") ||
         waimmortal_containsLiteralCI(text, @"versi terbaru"))) {
        return YES;
    }
    return NO;
}

static BOOL waimmortal_textIsOSUpdateWarning(NSString *text) {
    if (!text || waimmortal_isProxyObject(text) || ![text isKindOfClass:[NSString class]] || text.length < 10) return NO;
    BOOL canCache = (text.length <= 512);
    if (canCache) {
        NSNumber *cached = [waimmortal_osWarningTextCache() objectForKey:text];
        if (cached) return cached.boolValue;
    }
    BOOL matched = waimmortal_textIsOSUpdateWarningUncached(text);
    if (canCache) {
        [waimmortal_osWarningTextCache() setObject:@(matched) forKey:[text copy]];
    }
    return matched;
}

static BOOL waimmortal_urlIsOSUpdateTarget(NSString *urlStr) {
    if (!urlStr || waimmortal_isProxyObject(urlStr) || ![urlStr isKindOfClass:[NSString class]] || urlStr.length == 0) return NO;
    if (waimmortal_containsLiteralCI(urlStr, @"SOFTWARE_UPDATE") ||
        waimmortal_containsLiteralCI(urlStr, @"about-supported-operating-systems") ||
        waimmortal_containsLiteralCI(urlStr, @"supported-operating-systems")) {
        return YES;
    }
    if (waimmortal_containsLiteralCI(urlStr, @"faq.whatsapp.com") &&
        ([urlStr containsString:@"235550611220347"] ||
         [urlStr containsString:@"525561442958906"] ||
         [urlStr containsString:@"1464212650794302"])) {
        return YES;
    }
    return NO;
}

static id waimmortal_safeObjectProperty(id obj, SEL sel) {
    if (!obj || !sel || waimmortal_isProxyObject(obj)) return nil;
    Class cls = object_getClass(obj);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m && waimmortal_inheritsFromNSObject(cls)) {
        @try {
            if ([cls resolveInstanceMethod:sel]) {
                m = class_getInstanceMethod(cls, sel);
            }
        } @catch (NSException *e) {
            return nil;
        }
    }
    if (!m || method_getNumberOfArguments(m) != 2) return nil;
    char retType[16] = {0};
    method_getReturnType(m, retType, sizeof(retType));
    if (retType[0] != '@') return nil;
    @try {
        id val = ((id (*)(id, SEL))objc_msgSend)(obj, sel);
        if (!val || waimmortal_isProxyObject(val)) return nil;
        return val;
    } @catch (NSException *e) {}
    return nil;
}

static NSString *waimmortal_safeStringProperty(id obj, SEL sel) {
    id val = waimmortal_safeObjectProperty(obj, sel);
    if (!val) return nil;
    @try {
        if ([val isKindOfClass:[NSString class]]) return (NSString *)val;
        if ([val isKindOfClass:[NSAttributedString class]]) return [(NSAttributedString *)val string];
    } @catch (NSException *e) {}
    return nil;
}

static BOOL waimmortal_isOSUpdateQuickPromotion(id promo) {
    if (!promo) return NO;
    id creative = waimmortal_safeObjectProperty(promo, NSSelectorFromString(@"qpCreative"));
    if (!creative) return NO;

    NSArray<NSString *> *textSels = @[@"title", @"content", @"header", @"footer"];
    for (NSString *selName in textSels) {
        NSString *s = waimmortal_safeStringProperty(creative, NSSelectorFromString(selName));
        if (waimmortal_textIsOSUpdateWarning(s)) return YES;
    }

    NSArray<NSString *> *actionSels = @[@"primaryAction", @"secondaryAction"];
    for (NSString *selName in actionSels) {
        id action = waimmortal_safeObjectProperty(creative, NSSelectorFromString(selName));
        if (!action) continue;
        if (waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(action, NSSelectorFromString(@"title")))) {
            return YES;
        }
        if (waimmortal_urlIsOSUpdateTarget(waimmortal_safeStringProperty(action, NSSelectorFromString(@"URL"))) ||
            waimmortal_urlIsOSUpdateTarget(waimmortal_safeStringProperty(action, NSSelectorFromString(@"fallbackURL")))) {
            return YES;
        }
    }

    id bullets = waimmortal_safeObjectProperty(creative, NSSelectorFromString(@"bulletListArray"));
    if ([bullets isKindOfClass:[NSArray class]]) {
        for (id bullet in (NSArray *)bullets) {
            if (waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(bullet, NSSelectorFromString(@"title"))) ||
                waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(bullet, NSSelectorFromString(@"subtitle")))) {
                return YES;
            }
        }
    }
    return NO;
}

static NSArray *waimmortal_filterOSUpdatePromotions(NSArray *promotions) {
    if (!promotions || waimmortal_isProxyObject(promotions) || ![promotions isKindOfClass:[NSArray class]] || promotions.count == 0) return promotions;
    NSMutableArray *filtered = nil;
    for (NSUInteger i = 0; i < promotions.count; i++) {
        id promo = promotions[i];
        if (waimmortal_isOSUpdateQuickPromotion(promo)) {
            if (!filtered) {
                filtered = [NSMutableArray arrayWithCapacity:promotions.count - 1];
                for (NSUInteger j = 0; j < i; j++) {
                    [filtered addObject:promotions[j]];
                }
            }
        } else if (filtered) {
            [filtered addObject:promo];
        }
    }
    return filtered ? [filtered copy] : promotions;
}

static BOOL waimmortal_bannerViewContainsOSUpdateWarning(UIView *v, int depth) {
    if (!v || depth > 10 || waimmortal_isProxyObject(v)) return NO;
    if ([v isKindOfClass:[UITabBar class]] || [v isKindOfClass:[UINavigationBar class]]) {
        return NO;
    }

    if ([v isKindOfClass:[UILabel class]]) {
        UILabel *lbl = (UILabel *)v;
        if (waimmortal_textIsOSUpdateWarning(lbl.text) ||
            waimmortal_textIsOSUpdateWarning(lbl.attributedText.string)) {
            return YES;
        }
    } else if ([v isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)v;
        if (waimmortal_textIsOSUpdateWarning(tv.text) ||
            waimmortal_textIsOSUpdateWarning(tv.attributedText.string)) {
            return YES;
        }
    } else if ([v isKindOfClass:[UIButton class]]) {
        UIButton *btn = (UIButton *)v;
        if (waimmortal_textIsOSUpdateWarning(btn.currentTitle) ||
            waimmortal_textIsOSUpdateWarning(btn.currentAttributedTitle.string)) {
            return YES;
        }
    } else {
        // Handles custom WhatsApp text views such as WDSAttributedLabel (UIView subclass with -text)
        // and WDSInsetBanner (with -config returning WDSBannerConfiguration having -title and -body).
        if (waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(v, @selector(text))) ||
            waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(v, @selector(attributedText)))) {
            return YES;
        }
        id cfg = waimmortal_safeObjectProperty(v, NSSelectorFromString(@"config"));
        if (cfg) {
            if (waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(cfg, NSSelectorFromString(@"title"))) ||
                waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(cfg, NSSelectorFromString(@"body")))) {
                return YES;
            }
        }
    }

    @try {
        if (waimmortal_textIsOSUpdateWarning(v.accessibilityLabel) ||
            waimmortal_textIsOSUpdateWarning(v.accessibilityValue)) {
            return YES;
        }
    } @catch (NSException *e) {}

    for (UIView *sub in v.subviews) {
        if (waimmortal_bannerViewContainsOSUpdateWarning(sub, depth + 1)) {
            return YES;
        }
    }
    return NO;
}

static void waimmortal_collapseBannerView(UIView *v) {
    if (!v.hidden || v.alpha > 0.01f || v.userInteractionEnabled) {
        v.hidden = YES;
        v.alpha = 0.0;
        v.userInteractionEnabled = NO;
    }
    CGRect f = v.frame;
    if (f.size.height > 0.5f) {
        f.size.height = 0.0;
        v.frame = f;
    }
}

static void waimmortal_collapseOSUpdateTableHeader(UITableView *tv) {
    UIView *header = tv.tableHeaderView;
    if (!header || header.hidden) return;
    if (waimmortal_bannerViewContainsOSUpdateWarning(header, 0)) {
        waimmortal_collapseBannerView(header);
        // Reassign so UITableView recalculates reserved header height instead of leaving a blank gap.
        tv.tableHeaderView = header;
    }
}
