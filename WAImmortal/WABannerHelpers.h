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

static inline BOOL waimmortal_isASCIIAlnum(unichar ch) {
    return (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || (ch >= '0' && ch <= '9');
}

// ASCII-only word boundary so "studios" does not match "iOS", while CJK/Thai
// text glued directly around "iOS" (e.g. "旧バージョンのiOSは") still matches.
static BOOL waimmortal_containsWordCI(NSString *haystack, NSString *word) {
    NSUInteger len = haystack.length;
    NSUInteger wordLen = word.length;
    if (!len || !wordLen || len < wordLen) return NO;
    NSRange searchRange = NSMakeRange(0, len);
    while (searchRange.location < len) {
        NSRange found = [haystack rangeOfString:word
                                        options:(NSCaseInsensitiveSearch | NSLiteralSearch)
                                          range:searchRange];
        if (found.location == NSNotFound) return NO;
        BOOL leftOK = (found.location == 0) || !waimmortal_isASCIIAlnum([haystack characterAtIndex:found.location - 1]);
        NSUInteger after = NSMaxRange(found);
        BOOL rightOK = (after >= len) || !waimmortal_isASCIIAlnum([haystack characterAtIndex:after]);
        if (leftOK && rightOK) return YES;
        searchRange.location = found.location + 1;
        searchRange.length = len - searchRange.location;
    }
    return NO;
}

static NSString *waimmortal_normalizeBannerText(NSString *rawText) {
    NSString *text = rawText.precomposedStringWithCanonicalMapping ?: rawText;
    static NSCharacterSet *specialChars = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        specialChars = [NSCharacterSet characterSetWithCharactersInString:@"\u00A0\u202F\u2018\u2019\u200B\u200C\u200D\u200E\u200F\u2066\u2067\u2068\u2069"];
    });
    if ([text rangeOfCharacterFromSet:specialChars].location != NSNotFound) {
        NSMutableString *clean = [text mutableCopy];
        [clean replaceOccurrencesOfString:@"\u00A0" withString:@" " options:0 range:NSMakeRange(0, clean.length)];
        [clean replaceOccurrencesOfString:@"\u202F" withString:@" " options:0 range:NSMakeRange(0, clean.length)];
        [clean replaceOccurrencesOfString:@"\u2019" withString:@"'" options:0 range:NSMakeRange(0, clean.length)];
        [clean replaceOccurrencesOfString:@"\u2018" withString:@"'" options:0 range:NSMakeRange(0, clean.length)];
        static NSArray<NSString *> *stripChars = nil;
        static dispatch_once_t stripOnce;
        dispatch_once(&stripOnce, ^{
            stripChars = @[@"\u200B", @"\u200C", @"\u200D", @"\u200E", @"\u200F", @"\u2066", @"\u2067", @"\u2068", @"\u2069"];
        });
        for (NSString *ch in stripChars) {
            [clean replaceOccurrencesOfString:ch withString:@"" options:0 range:NSMakeRange(0, clean.length)];
        }
        return clean;
    }
    return text;
}

typedef struct {
    const char *locale;
    const char *const *phrases;
    size_t count;
} WAIOSWarningLocaleEntry;

#define WAI_LOCALE_ENTRY(code, arr) { code, arr, sizeof(arr) / sizeof((arr)[0]) }

// Strong single-phrase OS-update & deprecation matches sourced from WhatsApp 26.44.72
// Localizable.localite.values (slots 729, 17890, 17906, 18997 and SharedModules 5047)
// plus legacy wording kept for older clients/banners.
static const char *const kWAI_Phrases_en[] = {
    "iOS update required",
    "Update your software to protect your account",
    "software to log back in",
    "Update your phone's software",
    "Update your phone to a newer version of iOS",
    "stop supporting this version of iOS",
    "Update to the latest version of iOS",
    "unsupported version of iOS",
    "WhatsApp will stop supporting",
    "no longer supports older versions of iOS",
    "no longer supports your phone",
    "Settings > General > Software Update",
};
static const char *const kWAI_Phrases_tr[] = {
    "iOS güncellemesi gerekli",
    "telefonunuzun yazılımını güncelleyin",
    "yazılımınızı güncelleyin",
    "iOS'in daha eski sürümlerini desteklemiyor",
    "iOS'i en yeni sürümüne güncelleyin",
    "daha yeni bir iOS sürümüne güncelleyin",
    "bu iOS sürümünü desteklemeye son verecek",
    "iOS sürümünü desteklemeyi durduracak",
    "telefonunuzu desteklemiyor",
    "Ayarlar > Genel > Yazılım Güncelleme",
};
static const char *const kWAI_Phrases_es[] = {
    "actualización de iOS",
    "versiones anteriores de iOS",
    "versión más reciente de iOS",
    "Actualiza iOS a la versión más reciente",
    "dejará de ser compatible con esta versión de iOS",
    "actualiza el software de tu teléfono",
    "tu teléfono ya no es compatible con WhatsApp",
    "Configuración > General > Actualización de software",
    "Ajustes > General > Actualización de software",
};
static const char *const kWAI_Phrases_pt[] = {
    "atualização do iOS",
    "essa versão do iOS e anteriores",
    "versão mais recente do iOS",
    "deixará de ser compatível com esta versão do iOS",
    "deixará de ser compatível com sua versão do iOS",
    "atualize o software do seu aparelho",
    "não é mais compatível com o seu dispositivo",
    "Ajustes > Geral > Atualização de Software",
};
static const char *const kWAI_Phrases_fr[] = {
    "mise à jour iOS",
    "anciennes versions d'iOS",
    "dernière version d'iOS",
    "ne prendra plus en charge cette version d'iOS",
    "arrêtera de prendre en charge cette version d'iOS",
    "mettez à jour le logiciel de votre téléphone",
    "ne supporte plus votre téléphone",
    "Réglages > Général > Mise à jour logicielle",
    "Paramètres > Général > Mise à jour logicielle",
};
static const char *const kWAI_Phrases_de[] = {
    "iOS-Update erforderlich",
    "ältere Versionen von iOS nicht mehr",
    "neueste iOS-Version",
    "neuere Version von iOS",
    "unterstützt diese iOS-Version nicht mehr",
    "aktualisiere die Software deines Telefons",
    "unterstützt dein Telefon nicht mehr",
    "Einstellungen > Allgemein > Softwareupdate",
};
static const char *const kWAI_Phrases_it[] = {
    "aggiornamento di iOS",
    "versioni obsolete di iOS",
    "versione più recente di iOS",
    "non supporterà più questa versione di iOS",
    "aggiorna il software del telefono",
    "non è più supportata sul tuo telefono",
    "Impostazioni > Generali > Aggiornamento software",
};
static const char *const kWAI_Phrases_ar[] = {
    "تحديث نظام iOS",
    "الإصدارات القديمة من iOS",
    "آخر إصدار من iOS",
    "إصدار أحدث من iOS",
    "سوف يتوقف واتساب عن دعم هذا الإصدار من iOS",
    "سيتوقف واتساب عن دعم",
    "تحديث برنامج هاتفك",
    "لم يعد واتساب يدعم هاتفك",
    "الإعدادات > عام > تحديث البرنامج",
    "الإعدادات > عام > تحديث البرامج",
};
static const char *const kWAI_Phrases_ru[] = {
    "обновление iOS",
    "старые версии iOS",
    "Обновите iOS до последней версии",
    "прекратит поддержку этой версии iOS",
    "обновите ПО",
    "Настройки > Основные > Обновление ПО",
};
static const char *const kWAI_Phrases_id[] = {
    "pembaruan iOS",
    "versi iOS yang lama",
    "iOS versi terbaru",
    "versi iOS yang lebih baru",
    "tidak lagi mendukung versi iOS",
    "tidak lagi mendukung iOS versi ini",
    "tidak lagi mendukung telepon Anda",
    "perbarui perangkat lunak ponsel",
    "Pengaturan > Umum > Pembaruan Perangkat Lunak",
};
static const char *const kWAI_Phrases_nl[] = {
    "oudere versies van iOS niet meer",
    "nieuwste iOS-versie",
    "nieuwere iOS-versie",
    "stopt WhatsApp met ondersteuning voor deze iOS-versie",
    "ondersteunt je telefoon niet meer",
    "Instellingen > Algemeen > Software-update",
};
static const char *const kWAI_Phrases_pl[] = {
    "nie obsługuje już starszych wersji systemu iOS",
    "najnowszej wersji iOS",
    "nowszej wersji systemu iOS",
    "nie będzie obsługiwać tej wersji systemu iOS",
    "Twój model telefonu nie jest już obsługiwany",
    "Ustawienia > Ogólne > Uaktualnienia",
};
static const char *const kWAI_Phrases_vi[] = {
    "không hỗ trợ phiên bản iOS cũ",
    "phiên bản iOS mới nhất",
    "phiên bản iOS mới hơn",
    "ngừng hỗ trợ phiên bản iOS này",
    "không còn hỗ trợ điện thoại của bạn",
    "Cài đặt > Chung > Cập nhật phần mềm",
};
static const char *const kWAI_Phrases_hi[] = {
    "iOS के पुराने वर्जन को सपोर्ट नहीं करता",
    "नए iOS वर्जन से अपडेट करें",
    "iOS के नए वर्जन पर अपडेट करें",
    "iOS के इस वर्जन को सपोर्ट करना बंद",
    "आपके फ़ोन में WhatsApp सपोर्ट नहीं करता",
    "'सेटिंग्ज़' > 'सामान्य' > 'सॉफ़्टवेयर अपडेट'",
};
static const char *const kWAI_Phrases_ja[] = {
    "旧バージョンのiOSは",
    "最新バージョンのiOSにアップデート",
    "iOSを新しいバージョンにアップデート",
    "このバージョンのiOSでは利用できなくなります",
    "すでにこの端末をサポートしていません",
    "設定 > 一般 > ソフトウェアアップデート",
    "設定 > 一般 > ソフトウェア・アップデート",
};
static const char *const kWAI_Phrases_ko[] = {
    "iOS의 이전 버전을 지원하지 않습니다",
    "iOS 최신버전으로 업데이트",
    "iOS의 최신 버전으로 업데이트",
    "현재 iOS 버전을 지원하지 않게 됩니다",
    "사용중인 휴대전화를 지원하지 않습니다",
    "설정 > 일반 > 소프트웨어 업데이트",
};
static const char *const kWAI_Phrases_zh_Hans[] = {
    "不再支持旧版 iOS",
    "更新到最新版本的 iOS",
    "更新到较新版本的 iOS",
    "停止支持这个版本的 iOS",
    "不再支持你的手机",
    "“设置”>“通用”>“软件更新”",
};
static const char *const kWAI_Phrases_zh_Hant[] = {
    "不再支援較舊版本的 iOS",
    "更新至最新版本的 iOS",
    "更新至較新版本的 iOS",
    "停止支援此版本的 iOS",
    "不再支援你的手機",
    "「設定」>「一般」「軟體更新」",
};
static const char *const kWAI_Phrases_th[] = {
    "ไม่รองรับ iOS เวอร์ชันเก่า",
    "อัปเดต iOS เป็นเวอร์ชันล่าสุด",
    "อัปเดตโทรศัพท์เป็น iOS เวอร์ชันใหม่กว่า",
    "ไม่รองรับ iOS เวอร์ชันนี้",
    "ไม่สนับสนุนโทรศัพท์ของคุณอีกต่อไป",
    "การตั้งค่า > ทั่วไป > รายการอัปเดตซอฟต์แวร์",
};

static const WAIOSWarningLocaleEntry kWAI_OSWarningLocales[] = {
    WAI_LOCALE_ENTRY("en", kWAI_Phrases_en),
    WAI_LOCALE_ENTRY("tr", kWAI_Phrases_tr),
    WAI_LOCALE_ENTRY("es", kWAI_Phrases_es),
    WAI_LOCALE_ENTRY("pt", kWAI_Phrases_pt),
    WAI_LOCALE_ENTRY("fr", kWAI_Phrases_fr),
    WAI_LOCALE_ENTRY("de", kWAI_Phrases_de),
    WAI_LOCALE_ENTRY("it", kWAI_Phrases_it),
    WAI_LOCALE_ENTRY("ar", kWAI_Phrases_ar),
    WAI_LOCALE_ENTRY("ru", kWAI_Phrases_ru),
    WAI_LOCALE_ENTRY("id", kWAI_Phrases_id),
    WAI_LOCALE_ENTRY("nl", kWAI_Phrases_nl),
    WAI_LOCALE_ENTRY("pl", kWAI_Phrases_pl),
    WAI_LOCALE_ENTRY("vi", kWAI_Phrases_vi),
    WAI_LOCALE_ENTRY("hi", kWAI_Phrases_hi),
    WAI_LOCALE_ENTRY("ja", kWAI_Phrases_ja),
    WAI_LOCALE_ENTRY("ko", kWAI_Phrases_ko),
    WAI_LOCALE_ENTRY("zh-Hans", kWAI_Phrases_zh_Hans),
    WAI_LOCALE_ENTRY("zh-Hant", kWAI_Phrases_zh_Hant),
    WAI_LOCALE_ENTRY("th", kWAI_Phrases_th),
};

static const char *const kWAI_OSNouns[] = {
    "operating system", "phone's software", "device's software", "your software",
    "işletim sistemi", "yazılım",
    "sistema operativo", "sistema operacional",
    "système d'exploitation", "logiciel",
    "Betriebssystem", "نظام التشغيل",
    "операционной системы", "sistem operasi", "perangkat lunak",
    "besturingssysteem", "system operacyjny", "hệ điều hành",
    "ऑपरेटिंग सिस्टम", "オペレーティングシステム", "운영 체제",
    "操作系统", "作業系統", "ระบบปฏิบัติการ",
};

static const char *const kWAI_UpdateActions[] = {
    "Software Update", "protect your account", "security update", "continue using WhatsApp",
    "newer version", "latest version", "outdated",
    "Yazılım Güncelleme", "hesabınızı korumak", "güvenlik güncellemesi", "kullanmaya devam etmek", "daha yeni bir sürüm",
    "actualización de software", "proteger tu cuenta", "versión más reciente",
    "atualização de software", "proteger sua conta", "versão mais recente",
    "mise à jour logicielle", "protéger votre compte", "version plus récente",
    "Softwareupdate", "Konto zu schützen", "neuere Version",
    "aggiornamento software", "proteggere il tuo account", "versione più recente",
    "تحديث البرنامج", "تحديث البرامج", "لحماية حسابك", "إصدار أحدث",
    "обновление ПО", "защитить ваш аккаунт", "более новую версию",
    "pembaruan perangkat lunak", "melindungi akun", "versi terbaru",
    "software-update", "nieuwe versie", "nieuwste versie",
    "uaktualnienia", "najnowszej wersji", "nowszej wersji",
    "cập nhật phần mềm", "phiên bản mới nhất", "phiên bản mới hơn",
    "सॉफ़्टवेयर अपडेट", "नया वर्जन", "नए वर्जन",
    "ソフトウェアアップデート", "ソフトウェア・アップデート", "最新バージョン", "新しいバージョン",
    "소프트웨어 업데이트", "최신 버전", "최신버전",
    "软件更新", "最新版本", "较新版本",
    "軟體更新", "較新版本",
    "รายการอัปเดตซอฟต์แวร์", "เวอร์ชันล่าสุด", "เวอร์ชันใหม่กว่า",
};

static NSCache<NSString *, NSNumber *> *waimmortal_osWarningTextCache(void) {
    static NSCache<NSString *, NSNumber *> *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [[NSCache alloc] init];
        cache.countLimit = 256;
    });
    return cache;
}

static NSArray<NSString *> *waimmortal_buildNSStringArray(const char *const *list, size_t count) {
    NSMutableArray<NSString *> *arr = [NSMutableArray arrayWithCapacity:count];
    for (size_t i = 0; i < count; i++) {
        NSString *s = [NSString stringWithUTF8String:list[i]];
        if (s.length) [arr addObject:s];
    }
    return [arr copy];
}

static NSArray<NSString *> *waimmortal_allOSWarningPhrases(void) {
    static NSArray<NSString *> *phrases = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSMutableArray<NSString *> *all = [NSMutableArray array];
        size_t localeCount = sizeof(kWAI_OSWarningLocales) / sizeof(kWAI_OSWarningLocales[0]);
        for (size_t i = 0; i < localeCount; i++) {
            [all addObjectsFromArray:waimmortal_buildNSStringArray(kWAI_OSWarningLocales[i].phrases, kWAI_OSWarningLocales[i].count)];
        }
        phrases = [all copy];
    });
    return phrases;
}

static NSArray<NSString *> *waimmortal_osNounPhrases(void) {
    static NSArray<NSString *> *phrases = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        phrases = waimmortal_buildNSStringArray(kWAI_OSNouns, sizeof(kWAI_OSNouns) / sizeof(kWAI_OSNouns[0]));
    });
    return phrases;
}

static NSArray<NSString *> *waimmortal_updateActionPhrases(void) {
    static NSArray<NSString *> *phrases = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        phrases = waimmortal_buildNSStringArray(kWAI_UpdateActions, sizeof(kWAI_UpdateActions) / sizeof(kWAI_UpdateActions[0]));
    });
    return phrases;
}

static BOOL waimmortal_textMatchesAnyString(NSString *text, NSArray<NSString *> *list) {
    for (NSString *needle in list) {
        if (waimmortal_containsLiteralCI(text, needle)) {
            return YES;
        }
    }
    return NO;
}

static BOOL waimmortal_textIsOSUpdateWarningUncached(NSString *rawText) {
    NSString *text = waimmortal_normalizeBannerText(rawText);
    if (waimmortal_textMatchesAnyString(text, waimmortal_allOSWarningPhrases())) {
        return YES;
    }
    BOOL mentionsOS = waimmortal_containsWordCI(text, @"iOS") ||
                      waimmortal_textMatchesAnyString(text, waimmortal_osNounPhrases());
    if (mentionsOS && waimmortal_textMatchesAnyString(text, waimmortal_updateActionPhrases())) {
        return YES;
    }
    return NO;
}

static BOOL waimmortal_textIsOSUpdateWarning(NSString *text) {
    if (!text || waimmortal_isProxyObject(text) || ![text isKindOfClass:[NSString class]] || text.length < 6) return NO;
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

static BOOL waimmortal_isBlockedExpiryOrDeprecationVCClassName(NSString *className) {
    if (!className.length) return NO;
    return [className containsString:@"WAExpired"] ||
           [className containsString:@"BuildExpired"] ||
           [className containsString:@"OSDeprecated"] ||
           [className containsString:@"PlatformDeprecated"] ||
           [className containsString:@"UnsupportedOS"] ||
           [className containsString:@"DeviceNotSupported"] ||
           [className containsString:@"JailbrokenDeviceNotSupported"];
}

static BOOL waimmortal_shouldBlockPresentedViewController(UIViewController *vc, BOOL hideOSUpdateBanner) {
    if (!vc) return NO;
    NSString *className = NSStringFromClass([vc class]);
    if (waimmortal_isBlockedExpiryOrDeprecationVCClassName(className)) {
        return YES;
    }
    if (hideOSUpdateBanner && [vc isKindOfClass:[UIAlertController class]]) {
        UIAlertController *alert = (UIAlertController *)vc;
        NSString *combined = [NSString stringWithFormat:@"%@ %@", alert.title ?: @"", alert.message ?: @""];
        if (waimmortal_textIsOSUpdateWarning(combined)) {
            return YES;
        }
    }
    return NO;
}
