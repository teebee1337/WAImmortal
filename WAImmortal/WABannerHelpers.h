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

static BOOL waimmortal_textIsOSUpdateWarning(NSString *text) {
    if (!text || waimmortal_isProxyObject(text) || ![text isKindOfClass:[NSString class]] || text.length < 10) return NO;
    if ([text localizedCaseInsensitiveContainsString:@"iOS update required"] ||
        [text localizedCaseInsensitiveContainsString:@"Update your software to protect your account"] ||
        [text localizedCaseInsensitiveContainsString:@"software to log back in"] ||
        [text localizedCaseInsensitiveContainsString:@"Update your phone's software"] ||
        [text localizedCaseInsensitiveContainsString:@"Update your phone to a newer version of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"stop supporting this version of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"Update to the latest version of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"unsupported version of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"WhatsApp will stop supporting"] ||
        [text localizedCaseInsensitiveContainsString:@"no longer supports older versions of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"no longer supports your phone"] ||
        [text localizedCaseInsensitiveContainsString:@"Settings > General > Software Update"] ||
        // Turkish
        [text localizedCaseInsensitiveContainsString:@"iOS güncellemesi gerekli"] ||
        [text localizedCaseInsensitiveContainsString:@"telefonunuzun yazılımını güncelleyin"] ||
        [text localizedCaseInsensitiveContainsString:@"yazılımınızı güncelleyin"] ||
        [text localizedCaseInsensitiveContainsString:@"iOS sürümünü desteklemeyi durduracak"] ||
        [text localizedCaseInsensitiveContainsString:@"Ayarlar > Genel > Yazılım Güncelleme"] ||
        // Spanish
        [text localizedCaseInsensitiveContainsString:@"actualización de iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"dejará de ser compatible con esta versión de iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"actualiza el software de tu teléfono"] ||
        [text localizedCaseInsensitiveContainsString:@"Configuración > General > Actualización de software"] ||
        [text localizedCaseInsensitiveContainsString:@"Ajustes > General > Actualización de software"] ||
        // Portuguese
        [text localizedCaseInsensitiveContainsString:@"atualização do iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"deixará de ser compatível com esta versão do iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"atualize o software do seu aparelho"] ||
        [text localizedCaseInsensitiveContainsString:@"Ajustes > Geral > Atualização de Software"] ||
        // French
        [text localizedCaseInsensitiveContainsString:@"mise à jour iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"ne prendra plus en charge cette version d'iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"mettez à jour le logiciel de votre téléphone"] ||
        [text localizedCaseInsensitiveContainsString:@"Réglages > Général > Mise à jour logicielle"] ||
        // German
        [text localizedCaseInsensitiveContainsString:@"iOS-Update erforderlich"] ||
        [text localizedCaseInsensitiveContainsString:@"unterstützt diese iOS-Version nicht mehr"] ||
        [text localizedCaseInsensitiveContainsString:@"aktualisiere die Software deines Telefons"] ||
        [text localizedCaseInsensitiveContainsString:@"Einstellungen > Allgemein > Softwareupdate"] ||
        // Italian
        [text localizedCaseInsensitiveContainsString:@"aggiornamento di iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"non supporterà più questa versione di iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"aggiorna il software del telefono"] ||
        [text localizedCaseInsensitiveContainsString:@"Impostazioni > Generali > Aggiornamento software"] ||
        // Arabic
        [text localizedCaseInsensitiveContainsString:@"تحديث نظام iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"تحديث برنامج هاتفك"] ||
        [text localizedCaseInsensitiveContainsString:@"سيتوقف واتساب عن دعم"] ||
        [text localizedCaseInsensitiveContainsString:@"الإعدادات > عام > تحديث البرنامج"] ||
        // Russian
        [text localizedCaseInsensitiveContainsString:@"обновление iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"прекратит поддержку этой версии iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"обновите ПО"] ||
        [text localizedCaseInsensitiveContainsString:@"Настройки > Основные > Обновление ПО"] ||
        // Indonesian
        [text localizedCaseInsensitiveContainsString:@"pembaruan iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"tidak lagi mendukung versi iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"perbarui perangkat lunak ponsel"] ||
        [text localizedCaseInsensitiveContainsString:@"Pengaturan > Umum > Pembaruan Perangkat Lunak"]) {
        return YES;
    }
    BOOL mentionsOS = ([text localizedCaseInsensitiveContainsString:@"iOS"] ||
                       [text localizedCaseInsensitiveContainsString:@"operating system"] ||
                       [text localizedCaseInsensitiveContainsString:@"phone's software"] ||
                       [text localizedCaseInsensitiveContainsString:@"device's software"] ||
                       [text localizedCaseInsensitiveContainsString:@"your software"] ||
                       [text localizedCaseInsensitiveContainsString:@"işletim sistemi"] ||
                       [text localizedCaseInsensitiveContainsString:@"yazılım"] ||
                       [text localizedCaseInsensitiveContainsString:@"sistema operativo"] ||
                       [text localizedCaseInsensitiveContainsString:@"sistema operacional"] ||
                       [text localizedCaseInsensitiveContainsString:@"système d'exploitation"] ||
                       [text localizedCaseInsensitiveContainsString:@"logiciel"] ||
                       [text localizedCaseInsensitiveContainsString:@"Betriebssystem"] ||
                       [text localizedCaseInsensitiveContainsString:@"نظام التشغيل"] ||
                       [text localizedCaseInsensitiveContainsString:@"операционной системы"] ||
                       [text localizedCaseInsensitiveContainsString:@"sistem operasi"] ||
                       [text localizedCaseInsensitiveContainsString:@"perangkat lunak"]);
    if (mentionsOS &&
        ([text localizedCaseInsensitiveContainsString:@"Software Update"] ||
         [text localizedCaseInsensitiveContainsString:@"protect your account"] ||
         [text localizedCaseInsensitiveContainsString:@"security update"] ||
         [text localizedCaseInsensitiveContainsString:@"continue using WhatsApp"] ||
         [text localizedCaseInsensitiveContainsString:@"newer version"] ||
         [text localizedCaseInsensitiveContainsString:@"latest version"] ||
         [text localizedCaseInsensitiveContainsString:@"outdated"] ||
         [text localizedCaseInsensitiveContainsString:@"Yazılım Güncelleme"] ||
         [text localizedCaseInsensitiveContainsString:@"hesabınızı korumak"] ||
         [text localizedCaseInsensitiveContainsString:@"güvenlik güncellemesi"] ||
         [text localizedCaseInsensitiveContainsString:@"kullanmaya devam etmek"] ||
         [text localizedCaseInsensitiveContainsString:@"daha yeni bir sürüm"] ||
         [text localizedCaseInsensitiveContainsString:@"actualización de software"] ||
         [text localizedCaseInsensitiveContainsString:@"proteger tu cuenta"] ||
         [text localizedCaseInsensitiveContainsString:@"versión más reciente"] ||
         [text localizedCaseInsensitiveContainsString:@"atualização de software"] ||
         [text localizedCaseInsensitiveContainsString:@"proteger sua conta"] ||
         [text localizedCaseInsensitiveContainsString:@"versão mais recente"] ||
         [text localizedCaseInsensitiveContainsString:@"mise à jour logicielle"] ||
         [text localizedCaseInsensitiveContainsString:@"protéger votre compte"] ||
         [text localizedCaseInsensitiveContainsString:@"version plus récente"] ||
         [text localizedCaseInsensitiveContainsString:@"Softwareupdate"] ||
         [text localizedCaseInsensitiveContainsString:@"Konto zu schützen"] ||
         [text localizedCaseInsensitiveContainsString:@"neuere Version"] ||
         [text localizedCaseInsensitiveContainsString:@"aggiornamento software"] ||
         [text localizedCaseInsensitiveContainsString:@"proteggere il tuo account"] ||
         [text localizedCaseInsensitiveContainsString:@"versione più recente"] ||
         [text localizedCaseInsensitiveContainsString:@"تحديث البرنامج"] ||
         [text localizedCaseInsensitiveContainsString:@"لحماية حسابك"] ||
         [text localizedCaseInsensitiveContainsString:@"إصدار أحدث"] ||
         [text localizedCaseInsensitiveContainsString:@"обновление ПО"] ||
         [text localizedCaseInsensitiveContainsString:@"защитить ваш аккаунт"] ||
         [text localizedCaseInsensitiveContainsString:@"более новую версию"] ||
         [text localizedCaseInsensitiveContainsString:@"pembaruan perangkat lunak"] ||
         [text localizedCaseInsensitiveContainsString:@"melindungi akun"] ||
         [text localizedCaseInsensitiveContainsString:@"versi terbaru"])) {
        return YES;
    }
    return NO;
}

static BOOL waimmortal_urlIsOSUpdateTarget(NSString *urlStr) {
    if (!urlStr || waimmortal_isProxyObject(urlStr) || ![urlStr isKindOfClass:[NSString class]] || urlStr.length == 0) return NO;
    if ([urlStr localizedCaseInsensitiveContainsString:@"SOFTWARE_UPDATE"] ||
        [urlStr localizedCaseInsensitiveContainsString:@"about-supported-operating-systems"] ||
        [urlStr localizedCaseInsensitiveContainsString:@"supported-operating-systems"]) {
        return YES;
    }
    if ([urlStr localizedCaseInsensitiveContainsString:@"faq.whatsapp.com"] &&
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

static BOOL waimmortal_bannerViewContainsOSUpdateWarning(UIView *v, int depth, BOOL allowTableCells) {
    if (!v || depth > 10 || waimmortal_isProxyObject(v)) return NO;
    if ([v isKindOfClass:[UITabBar class]] || [v isKindOfClass:[UINavigationBar class]]) {
        return NO;
    }
    if (!allowTableCells && ([v isKindOfClass:[UITableView class]] || [v isKindOfClass:[UITableViewCell class]])) {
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
        if (waimmortal_bannerViewContainsOSUpdateWarning(sub, depth + 1, allowTableCells)) {
            return YES;
        }
    }
    return NO;
}
