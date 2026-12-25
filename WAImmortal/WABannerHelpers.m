// Shared OS-update banner & Quick Promotion detection helpers for WAImmortal (Full & Lite).
#import "WABannerHelpers.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <os/lock.h>

BOOL waimmortal_isProxyObject(id obj) {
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

NSString *waimmortal_normalizeBannerText(NSString *rawText) {
    NSString *text = rawText.precomposedStringWithCanonicalMapping ?: rawText;
    static NSCharacterSet *specialChars = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        specialChars = [NSCharacterSet characterSetWithCharactersInString:@"\u00A0\u202F\u2018\u2019\u200B\u200C\u200D\u200E\u200F\u202A\u202B\u202C\u202D\u202E\u2066\u2067\u2068\u2069"];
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
            stripChars = @[
                @"\u200B", @"\u200C", @"\u200D", @"\u200E", @"\u200F",
                @"\u202A", @"\u202B", @"\u202C", @"\u202D", @"\u202E",
                @"\u2066", @"\u2067", @"\u2068", @"\u2069"
            ];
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
// Localizable.localite.values across all 41 WhatsApp locales (slots 729, 17890, 17906, 18997
// and SharedModules 5047) plus legacy wording kept for older clients/banners.
// All phrases are stored pre-normalized (NFC, ASCII spaces/apostrophes, no ZWNJ/bidi marks)
// to match the output of waimmortal_normalizeBannerText().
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
    "New registrations are no longer allowed on this device",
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
    "Bu cihazda yeni kayıtlara artık izin verilmiyor",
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
    "ya no es compatible para nuevos registros",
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
    "Novos registros neste tipo de dispositivo não são mais compatíveis",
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
    "plus possible de s'enregistrer sur cet appareil",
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
    "Neue Registrierungen sind auf diesem Gerät nicht mehr möglich",
    "Einstellungen > Allgemein > Softwareupdate",
};
static const char *const kWAI_Phrases_it[] = {
    "aggiornamento di iOS",
    "versioni obsolete di iOS",
    "versione più recente di iOS",
    "non supporterà più questa versione di iOS",
    "aggiorna il software del telefono",
    "non è più supportata sul tuo telefono",
    "Non è più possibile effettuare nuove registrazioni su questo dispositivo",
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
    "لم نعد نتيح عمليات تسجيل حساب في واتساب على هذا الجهاز",
    "الإعدادات > عام > تحديث البرنامج",
    "الإعدادات > عام > تحديث البرامج",
};
static const char *const kWAI_Phrases_ru[] = {
    "обновление iOS",
    "старые версии iOS",
    "Обновите iOS до последней версии",
    "Обновите телефон до более новой версии iOS",
    "прекратит поддержку этой версии iOS",
    "завершит поддержку этой версии iOS",
    "больше не поддерживает ваш телефон",
    "не можем подтвердить новый номер на этом устройстве",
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
    "Pendaftaran baru tidak lagi diizinkan di perangkat ini",
    "perbarui perangkat lunak ponsel",
    "Pengaturan > Umum > Pembaruan Perangkat Lunak",
};
static const char *const kWAI_Phrases_nl[] = {
    "oudere versies van iOS niet meer",
    "nieuwste iOS-versie",
    "nieuwere iOS-versie",
    "stopt WhatsApp met ondersteuning voor deze iOS-versie",
    "ondersteunt je telefoon niet meer",
    "Nieuwe registraties zijn niet langer toegestaan op dit apparaat",
    "Instellingen > Algemeen > Software-update",
};
static const char *const kWAI_Phrases_pl[] = {
    "nie obsługuje już starszych wersji systemu iOS",
    "najnowszej wersji iOS",
    "nowszej wersji systemu iOS",
    "nie będzie obsługiwać tej wersji systemu iOS",
    "Twój model telefonu nie jest już obsługiwany",
    "Nie można dokonać nowej rejestracji na tym urządzeniu",
    "Ustawienia > Ogólne > Uaktualnienia",
};
static const char *const kWAI_Phrases_vi[] = {
    "không hỗ trợ phiên bản iOS cũ",
    "phiên bản iOS mới nhất",
    "phiên bản iOS mới hơn",
    "ngừng hỗ trợ phiên bản iOS này",
    "không còn hỗ trợ điện thoại của bạn",
    "Thiết bị này không được phép đăng ký mới nữa",
    "Cài đặt > Chung > Cập nhật phần mềm",
};
static const char *const kWAI_Phrases_hi[] = {
    "iOS के पुराने वर्जन को सपोर्ट नहीं करता",
    "नए iOS वर्जन से अपडेट करें",
    "iOS के नए वर्जन पर अपडेट करें",
    "iOS के इस वर्जन को सपोर्ट करना बंद",
    "आपके फ़ोन में WhatsApp सपोर्ट नहीं करता",
    "इस डिवाइस पर नए रजिस्ट्रेशन नहीं किए जा सकते",
    "'सेटिंग्ज़' > 'सामान्य' > 'सॉफ़्टवेयर अपडेट'",
};
static const char *const kWAI_Phrases_ja[] = {
    "旧バージョンのiOSは",
    "最新バージョンのiOSにアップデート",
    "iOSを新しいバージョンにアップデート",
    "このバージョンのiOSでは利用できなくなります",
    "すでにこの端末をサポートしていません",
    "この端末では新規登録ができなくなりました",
    "設定 > 一般 > ソフトウェアアップデート",
    "設定 > 一般 > ソフトウェア・アップデート",
};
static const char *const kWAI_Phrases_ko[] = {
    "iOS의 이전 버전을 지원하지 않습니다",
    "iOS 최신버전으로 업데이트",
    "iOS의 최신 버전으로 업데이트",
    "현재 iOS 버전을 지원하지 않게 됩니다",
    "사용중인 휴대전화를 지원하지 않습니다",
    "이 기기로는 더 이상 신규 등록을 할 수 없습니다",
    "설정 > 일반 > 소프트웨어 업데이트",
};
static const char *const kWAI_Phrases_zh_Hans[] = {
    "不再支持旧版 iOS",
    "更新到最新版本的 iOS",
    "更新到较新版本的 iOS",
    "停止支持这个版本的 iOS",
    "不再支持你的手机",
    "此装置不再允许新用户注册",
    "“设置”>“通用”>“软件更新”",
};
static const char *const kWAI_Phrases_zh_Hant[] = {
    "不再支援較舊版本的 iOS",
    "更新至最新版本的 iOS",
    "更新至較新版本的 iOS",
    "停止支援此版本的 iOS",
    "不再支援你的手機",
    "此裝置不再允許進行新使用者註冊",
    "「設定」>「一般」「軟體更新」",
};
static const char *const kWAI_Phrases_th[] = {
    "ไม่รองรับ iOS เวอร์ชันเก่า",
    "อัปเดต iOS เป็นเวอร์ชันล่าสุด",
    "อัปเดตโทรศัพท์เป็น iOS เวอร์ชันใหม่กว่า",
    "ไม่รองรับ iOS เวอร์ชันนี้",
    "ไม่สนับสนุนโทรศัพท์ของคุณอีกต่อไป",
    "ไม่อนุญาตให้ลงทะเบียนใหม่บนอุปกรณ์นี้อีกต่อไป",
    "การตั้งค่า > ทั่วไป > รายการอัปเดตซอฟต์แวร์",
};
static const char *const kWAI_Phrases_bn[] = {
    "iOS-এর পুরনো ভার্সন সাপোর্ট করে না",
    "iOS-এর সর্বশেষ ভার্সনে আপডেট করুন",
    "ফোনে iOS-এর নতুন ভার্সন আপডেট করুন",
    "iOS-এর এই ভার্সন সাপোর্ট করা বন্ধ করবে",
    "আর আপনার ফোন সাপোর্ট করে না",
    "নতুন রেজিস্ট্রেশন আর এই ডিভাইসে অনুমোদিত নয়",
    "সেটিংস > সাধারণ > 'সফ্টওয়্যার আপডেট'",
};
static const char *const kWAI_Phrases_ca[] = {
    "ja no admet versions anteriors d'iOS",
    "Actualitza a la versió més recent de l'iOS",
    "nova versió d'iOS",
    "deixarà d'admetre aquesta versió de l'iOS",
    "ja no admet el teu telèfon",
    "No pots realitzar més registres des d'aquest dispositiu",
    "Configuració > General > Actualització de programari",
};
static const char *const kWAI_Phrases_cs[] = {
    "už nepodporuje starší verze systému iOS",
    "aktualizujte iOS na nejnovější verzi",
    "aktualizujte telefon na novější verzi iOS",
    "Tuto verzi iOS přestane aplikace WhatsApp",
    "už nepodporuje váš typ telefonu",
    "Na tomto zařízení není možná nová registrace",
    "Nastavení > Obecné a zvolte možnost Aktualizace softwaru",
};
static const char *const kWAI_Phrases_da[] = {
    "understøtter ikke længere ældre iOS-versioner",
    "Opdater til den nyeste version af iOS",
    "Opdater din telefon til en nyere iOS-version",
    "understøtter WhatsApp ikke længere denne version af iOS",
    "understøtter ikke længere din telefon",
    "ikke længere tilladt at lave nye registreringer på denne enhed",
    "Indstillinger > Generelt > Softwareopdatering",
};
static const char *const kWAI_Phrases_el[] = {
    "δεν υποστηρίζει πλέον παλαιότερες εκδόσεις iOS",
    "τελευταία έκδοση του iOS",
    "πιο πρόσφατη έκδοση iOS",
    "σταματήσει να υποστηρίζει αυτήν την έκδοση του iOS",
    "δεν υποστηρίζει πλέον το τηλέφωνό σας",
    "Καινούριες εγγραφές δεν επιτρέπονται πλέον από αυτήν τη συσκευή",
    "Ρυθμίσεις > Γενικά > Ενημέρωση λογισμικού",
};
static const char *const kWAI_Phrases_fa[] = {
    "نسخههای قدیمیتر iOS پشتیبانی نمیکند",
    "جدیدترین نسخه iOS بهروزرسانی کنید",
    "نسخه جدیدتر iOS بهروزرسانی کنید",
    "از این نسخه iOS پشتیبانی نمیکند",
    "از گوشی تلفن شما پشتیبانی نمیکند",
    "دیگر نمی توانید روی این دستگاه تأیید شماره کنید",
    "Software Update (بهروزرسانی نرمافزار)",
};
static const char *const kWAI_Phrases_fi[] = {
    "ei enää tue iOS:n vanhempia versioita",
    "Päivitä uusimpaan iOS-versioon",
    "puhelimeesi uudempi iOS-versio",
    "ei enää tue tätä iOS-versiota",
    "ei enää tue puhelintasi",
    "Tällä laitteella ei voi enää rekisteröityä WhatsAppiin",
    "Asetukset > Yleiset > Ohjelmistopäivitys",
};
static const char *const kWAI_Phrases_ga[] = {
    "leaganacha níos sine de iOS níos mó",
    "Nuashonraigh chuig an leagan iOS is déanaí",
    "leagan níos nuaí de iOS",
    "tacaíocht a thabhairt don leagan seo de iOS",
    "tacaíocht do do ghuthán a thuilleadh",
    "Ní cheadaítear cláruithe nua a dhéanamh ar an ngléas seo",
    "Socruithe > Ginearálta > Nuashonrú Bogearraí",
};
static const char *const kWAI_Phrases_gu[] = {
    "iOSના જૂના વર્ઝનને સપોર્ટ કરતું નથી",
    "iOSના લેટેસ્ટ વર્ઝન પર અપડેટ કરો",
    "ફોનને iOSના નવા વર્ઝન પર અપડેટ કરો",
    "iOSના આ વર્ઝનને સપોર્ટ કરશે નહિ",
    "ફોનમાં WhatsApp દ્વારા સહાયતા હવે પ્રાપ્ય નથી",
    "આ ઉપકરણ પર હવે નવી નોંધણીઓની મંજૂરી અપાતી નથી",
    "સેટિંગ > જનરલ > સોફ્ટવેર અપડેટ",
};
static const char *const kWAI_Phrases_he[] = {
    "אין יותר תמיכה בגרסאות ישנות של iOS",
    "לעדכן לגרסה העדכנית ביותר של iOS",
    "לעדכן את הטלפון לגרסה חדשה של iOS",
    "תפסיק לתמוך בגרסה זו של iOS",
    "לא תומכת במכשיר הטלפון שלך יותר",
    "הרשמות חדשות אינן מורשות יותר במכשיר זה",
    "הגדרות > כללי > עדכון תוכנה",
};
static const char *const kWAI_Phrases_hr[] = {
    "više ne podržava starije verzije iOS-a",
    "Ažurirajte na najnoviju verziju iOS-a",
    "noviju verziju iOS-a",
    "prestati podržavati ovu verziju sustava iOS",
    "više ne podržava vaš telefon",
    "Nove registracije više nisu dozvoljene na ovom uređaju",
    "Postavke > Općenito > Ažuriranje softvera",
};
static const char *const kWAI_Phrases_hu[] = {
    "nem támogatja az iOS régebbi verzióit",
    "frissíts az iOS legújabb verziójára",
    "frissítsd a telefonodat az iOS egy újabb verziójára",
    "leállítja az iOS e verziójának támogatását",
    "már nem támogatja a telefonodat",
    "Új regisztráció már nem engedélyezett ezen a készüléken",
    "Beállítások > Általános > Szoftverfrissítés",
};
static const char *const kWAI_Phrases_mr[] = {
    "iOS च्या जुन्या आवृत्त्यांना सपोर्ट करणार नाही",
    "iOS च्या नवीनतम आवृत्तीवर अपडेट करा",
    "iOS च्या आणखी नवीन आवृत्तीवर अपडेट करा",
    "iOS च्या या आवृत्तीला सपोर्ट केला जाणार नाही",
    "आता तुमच्या फोनला सपोर्ट करत नाही",
    "या डिव्हाइसवर आता नवीन नोंदणी करण्याची अनुमती नाही",
    "सेटिंग > सर्वसाधारण > सॉफ्टवेअर अपडेट",
};
static const char *const kWAI_Phrases_ms[] = {
    "tidak lagi menyokong iOS versi lama",
    "Kemas kini kepada iOS versi terbaharu",
    "telefon anda kepada iOS versi terbaharu",
    "berhenti menyokong versi iOS ini",
    "tidak lagi menyokong telefon anda",
    "Pendaftaran baru tidak lagi dibenarkan di peranti ini",
    "Seting > Umum > Pengemaskinian Perisian",
};
static const char *const kWAI_Phrases_nb[] = {
    "støtter ikke lenger eldre versjoner av iOS",
    "Oppdater til siste versjon av iOS",
    "Oppdater telefonen til en nyere versjon av iOS",
    "slutte å støtte denne versjonen av iOS",
    "støtter ikke telefonen din lenger",
    "Nye registreringer er ikke lenger tillatt på denne enheten",
    "Innstillinger > Generelt > Programvareoppdatering",
};
static const char *const kWAI_Phrases_pt_PT[] = {
    "já não é compatível com versões mais antigas do iOS",
    "Atualizar para a versão mais recente do iOS",
    "telemóvel para uma versão mais recente do iOS",
    "deixará de dar suporte a esta versão do iOS",
    "deixou de ser compatível com este dispositivo",
    "Não é possível criar mais contas a partir deste dispositivo",
    "Definições > Geral > Atualização de software",
};
static const char *const kWAI_Phrases_ro[] = {
    "nu mai acceptă versiunile de iOS mai vechi",
    "Actualizează la cea mai recentă versiune de iOS",
    "versiune de iOS mai recentă",
    "nu va mai accepta această versiune de iOS",
    "nu mai acceptă telefonul tău",
    "Nu mai acceptăm înregistrări noi de pe acest dispozitiv",
    "Configurări > General > Actualizare software",
};
static const char *const kWAI_Phrases_sk[] = {
    "už nepodporuje staršie verzie systému iOS",
    "aktualizujte systém iOS na novšiu verziu",
    "aktualizujte systém iOS v telefóne na novšiu verziu",
    "nebude podporovať túto verziu systému iOS",
    "už nepodporuje váš telefón",
    "Na tomto zariadení nie je možná nová registrácia",
    "Nastavenia > Všeobecné > Aktualizácia softvéru",
};
static const char *const kWAI_Phrases_sv[] = {
    "stöder inte längre äldre versioner av iOS",
    "Uppdatera till den senaste versionen av iOS",
    "Uppdatera din telefon till en nyare version av iOS",
    "slutar att stödja den här versionen av iOS",
    "stödjer inte längre din telefon",
    "inte längre möjligt att registrera sig på denna enhet",
    "Inställningar > Allmänt > Programvaruuppdatering",
};
static const char *const kWAI_Phrases_uk[] = {
    "Попередні версії iOS більше не підтримуються",
    "оновіть iOS до останньої версії",
    "оновіть телефон до новішої версії iOS",
    "не підтримуватиме цю версію iOS",
    "не підтримує модель вашого телефона",
    "Цей пристрій більше не підтримує реєстрацію нових користувачів",
    "«Параметри» > «Загальні» та виберіть «Оновлення ПЗ»",
};
static const char *const kWAI_Phrases_ur[] = {
    "iOS کے پرانے ورژنز کی معاونت نہیں کرتی",
    "iOS کے تازہ ترین ورژن پر اپ ڈیٹ کریں",
    "فون کو iOS کے نئے ورژن پر اپ ڈیٹ کریں",
    "iOS کے اس ورژن کو سپورٹ کرنا بند کر دے گا",
    "اب آپ کے فون کو سپورٹ نہیں کرتا",
    "اس آلے پر اب نئے رجسٹریشنس کی اجازت نہیں دی جاتی",
    "سیٹنگز > جنرل > سافٹ ویئر اپ ڈیٹ",
};
static const char *const kWAI_Phrases_zh_HK[] = {
    "不再支援較舊的 iOS 版本",
    "更新至最新版本的 iOS",
    "更新至較新的 iOS 版本",
    "停止支援此版本的 iOS",
    "不再支援你的手機",
    "此裝置不再允許新註冊",
    "設定 > 一般 > 軟件更新",
};

static const WAIOSWarningLocaleEntry kWAI_OSWarningLocales[] = {
    WAI_LOCALE_ENTRY("en", kWAI_Phrases_en),
    WAI_LOCALE_ENTRY("tr", kWAI_Phrases_tr),
    WAI_LOCALE_ENTRY("es", kWAI_Phrases_es),
    WAI_LOCALE_ENTRY("pt", kWAI_Phrases_pt),
    WAI_LOCALE_ENTRY("pt-PT", kWAI_Phrases_pt_PT),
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
    WAI_LOCALE_ENTRY("zh-HK", kWAI_Phrases_zh_HK),
    WAI_LOCALE_ENTRY("th", kWAI_Phrases_th),
    WAI_LOCALE_ENTRY("bn", kWAI_Phrases_bn),
    WAI_LOCALE_ENTRY("ca", kWAI_Phrases_ca),
    WAI_LOCALE_ENTRY("cs", kWAI_Phrases_cs),
    WAI_LOCALE_ENTRY("da", kWAI_Phrases_da),
    WAI_LOCALE_ENTRY("el", kWAI_Phrases_el),
    WAI_LOCALE_ENTRY("fa", kWAI_Phrases_fa),
    WAI_LOCALE_ENTRY("fi", kWAI_Phrases_fi),
    WAI_LOCALE_ENTRY("ga", kWAI_Phrases_ga),
    WAI_LOCALE_ENTRY("gu", kWAI_Phrases_gu),
    WAI_LOCALE_ENTRY("he", kWAI_Phrases_he),
    WAI_LOCALE_ENTRY("hr", kWAI_Phrases_hr),
    WAI_LOCALE_ENTRY("hu", kWAI_Phrases_hu),
    WAI_LOCALE_ENTRY("mr", kWAI_Phrases_mr),
    WAI_LOCALE_ENTRY("ms", kWAI_Phrases_ms),
    WAI_LOCALE_ENTRY("nb", kWAI_Phrases_nb),
    WAI_LOCALE_ENTRY("ro", kWAI_Phrases_ro),
    WAI_LOCALE_ENTRY("sk", kWAI_Phrases_sk),
    WAI_LOCALE_ENTRY("sv", kWAI_Phrases_sv),
    WAI_LOCALE_ENTRY("uk", kWAI_Phrases_uk),
    WAI_LOCALE_ENTRY("ur", kWAI_Phrases_ur),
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
    "অপারেটিং সিস্টেম", "sistema operatiu", "operační systém", "operativsystem",
    "λειτουργικό σύστημα", "سیستم عامل", "käyttöjärjestelmä", "córas oibriúcháin",
    "ઓપરેটিং સિસ્ટમ", "מערכת הפעלה", "operativni sustav", "operációs rendszer",
    "ऑपरेटिंग सिस्टीम", "sistem pengendalian", "sistem de operare", "operačný systém",
    "операційна система", "آپریٹنگ سسٹم",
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
    "軟體更新", "軟件更新", "較新版本",
    "รายการอัปเดตซอฟต์แวร์", "เวอร์ชันล่าสุด", "เวอร์ชันใหม่กว่า",
    "সফ্টওয়্যার আপডেট", "সর্বশেষ ভার্সন", "নতুন ভার্সন",
    "actualització de programari", "versió més recent",
    "aktualizace softwaru", "nejnovější verzi", "novější verzi",
    "softwareopdatering", "nyeste version", "nyere iOS-version",
    "ενημέρωση λογισμικού", "τελευταία έκδοση",
    "بهروزرسانی نرمافزار", "جدیدترین نسخه", "نسخه جدیدتر",
    "ohjelmistopäivitys", "uusimpaan", "uudempi",
    "nuashonrú bogearraí", "leagan iOS is déanaí",
    "સોફ્ટવેર અપડેટ", "લેટેસ્ટ વર્ઝન", "નવા વર્ઝન",
    "עדכון תוכנה", "עדכוני תוכנה", "לגרסה העדכנית",
    "ažuriranje softvera", "najnoviju verziju", "noviju verziju",
    "szoftverfrissítés", "legújabb verzió", "újabb verzió",
    "सॉफ्टवेअर अपडेट", "नवीनतम आवृत्ती", "नवीन आवृत्ती",
    "pengemaskinian perisian", "versi terbaharu",
    "programvareoppdatering", "siste versjon", "nyere versjon",
    "actualizare software", "cea mai recentă versiune",
    "aktualizácia softvéru", "novšiu verziu",
    "programvaruuppdatering", "uppdatera programvara", "senaste versionen",
    "оновлення ПЗ", "останньої версії", "новішої версії",
    "سافٹ ویئر اپ ڈیٹ", "تازہ ترین ورژن", "نئے ورژن",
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

NSString *waimmortal_canonicalLocaleCode(NSString *rawLang) {
    if (![rawLang isKindOfClass:[NSString class]] || rawLang.length == 0) return @"en";
    NSString *lower = [[rawLang stringByReplacingOccurrencesOfString:@"_" withString:@"-"] lowercaseString];
    if ([lower hasPrefix:@"zh"]) {
        if ([lower containsString:@"hans"]) return @"zh-Hans";
        if ([lower containsString:@"-hk"]) return @"zh-HK";
        if ([lower containsString:@"hant"] || [lower containsString:@"-tw"] || [lower containsString:@"-mo"]) return @"zh-Hant";
        return @"zh-Hans";
    }
    if ([lower hasPrefix:@"pt-pt"]) return @"pt-PT";
    if ([lower hasPrefix:@"pt"]) return @"pt";
    if ([lower hasPrefix:@"no"] || [lower hasPrefix:@"nb"] || [lower hasPrefix:@"nn"]) return @"nb";
    if ([lower hasPrefix:@"iw"] || [lower hasPrefix:@"he"]) return @"he";
    if ([lower hasPrefix:@"in"] || [lower hasPrefix:@"id"]) return @"id";
    NSRange dash = [lower rangeOfString:@"-"];
    return (dash.location != NSNotFound) ? [lower substringToIndex:dash.location] : lower;
}

static NSArray<NSString *> *waimmortal_allOSWarningPhrases(void) {
    static NSArray<NSString *> *phrases = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSMutableArray<NSString *> *priority = [NSMutableArray array];
        for (NSString *lang in [NSBundle mainBundle].preferredLocalizations) {
            if ([lang caseInsensitiveCompare:@"Base"] == NSOrderedSame) continue;
            NSString *code = waimmortal_canonicalLocaleCode(lang);
            if (![priority containsObject:code]) [priority addObject:code];
            if (priority.count >= 2) break;
        }
        for (NSString *lang in [NSLocale preferredLanguages]) {
            if ([lang caseInsensitiveCompare:@"Base"] == NSOrderedSame) continue;
            NSString *code = waimmortal_canonicalLocaleCode(lang);
            if (![priority containsObject:code]) [priority addObject:code];
            if (priority.count >= 3) break;
        }
        if (![priority containsObject:@"en"]) [priority addObject:@"en"];

        NSMutableArray<NSString *> *all = [NSMutableArray array];
        enum { kWAILocaleCount = sizeof(kWAI_OSWarningLocales) / sizeof(kWAI_OSWarningLocales[0]) };
        BOOL added[kWAILocaleCount] = {0};
        for (NSString *pref in priority) {
            for (size_t i = 0; i < kWAILocaleCount; i++) {
                if (added[i]) continue;
                NSString *code = [NSString stringWithUTF8String:kWAI_OSWarningLocales[i].locale];
                if ([code isEqualToString:pref]) {
                    [all addObjectsFromArray:waimmortal_buildNSStringArray(kWAI_OSWarningLocales[i].phrases, kWAI_OSWarningLocales[i].count)];
                    added[i] = YES;
                }
            }
        }
        for (size_t i = 0; i < kWAILocaleCount; i++) {
            if (added[i]) continue;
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

BOOL waimmortal_textMatchesExactOSUpdatePhrase(NSString *rawText) {
    if (!rawText || waimmortal_isProxyObject(rawText) || ![rawText isKindOfClass:[NSString class]] || rawText.length < 6) return NO;
    NSString *text = waimmortal_normalizeBannerText(rawText);
    return waimmortal_textMatchesAnyString(text, waimmortal_allOSWarningPhrases());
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

BOOL waimmortal_textIsOSUpdateWarning(NSString *text) {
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

BOOL waimmortal_urlIsOSUpdateTarget(NSString *urlStr) {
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

id waimmortal_safeObjectProperty(id obj, SEL sel) {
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

NSString *waimmortal_safeStringProperty(id obj, SEL sel) {
    id val = waimmortal_safeObjectProperty(obj, sel);
    if (!val) return nil;
    @try {
        if ([val isKindOfClass:[NSString class]]) return (NSString *)val;
        if ([val isKindOfClass:[NSAttributedString class]]) return [(NSAttributedString *)val string];
    } @catch (NSException *e) {}
    return nil;
}

BOOL waimmortal_isOSUpdateQuickPromotion(id promo) {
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

NSArray *waimmortal_filterOSUpdatePromotions(NSArray *promotions) {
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

BOOL waimmortal_bannerViewContainsOSUpdateWarning(UIView *v, int depth) {
    if (!v || depth > 10 || waimmortal_isProxyObject(v)) return NO;
    if ([v isKindOfClass:[UITabBar class]] || [v isKindOfClass:[UINavigationBar class]]) {
        return NO;
    }

    if ([v isKindOfClass:[UILabel class]]) {
        UILabel *lbl = (UILabel *)v;
        NSString *plain = lbl.text;
        NSString *candidate = plain.length > 0 ? plain : lbl.attributedText.string;
        if (waimmortal_textIsOSUpdateWarning(candidate)) {
            return YES;
        }
    } else if ([v isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)v;
        NSString *plain = tv.text;
        NSString *candidate = plain.length > 0 ? plain : tv.attributedText.string;
        if (waimmortal_textIsOSUpdateWarning(candidate)) {
            return YES;
        }
    } else if ([v isKindOfClass:[UIButton class]]) {
        UIButton *btn = (UIButton *)v;
        NSString *plain = btn.currentTitle;
        NSString *candidate = plain.length > 0 ? plain : btn.currentAttributedTitle.string;
        if (waimmortal_textIsOSUpdateWarning(candidate)) {
            return YES;
        }
    } else {
        // Handles custom WhatsApp text views such as WDSAttributedLabel (UIView subclass with -text)
        // and WDSInsetBanner (with -config returning WDSBannerConfiguration having -title and -body).
        NSString *plain = waimmortal_safeStringProperty(v, @selector(text));
        NSString *candidate = plain.length > 0 ? plain : waimmortal_safeStringProperty(v, @selector(attributedText));
        if (waimmortal_textIsOSUpdateWarning(candidate)) {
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

static char kWAICollapsedBannerStateKey;
static NSHashTable<UIView *> *gWAICollapsedBannerViews = nil;
static __thread BOOL tWAIReassigningTableHeader = NO;

static NSHashTable<UIView *> *waimmortal_collapsedBannerViews(void) {
    if (!gWAICollapsedBannerViews) {
        gWAICollapsedBannerViews = [NSHashTable weakObjectsHashTable];
    }
    return gWAICollapsedBannerViews;
}

static void waimmortal_refreshTableHeaderIfNeeded(UITableView *tv, UIView *header) {
    if (!tv || !header || tv.tableHeaderView != header || tWAIReassigningTableHeader) return;
    tWAIReassigningTableHeader = YES;
    @try {
        tv.tableHeaderView = header;
    } @finally {
        tWAIReassigningTableHeader = NO;
    }
}

void waimmortal_collapseBannerView(UIView *v) {
    if (!v) return;
    if (!objc_getAssociatedObject(v, &kWAICollapsedBannerStateKey)) {
        NSDictionary *saved = @{
            @"hidden": @(v.hidden),
            @"alpha": @(v.alpha),
            @"uie": @(v.userInteractionEnabled),
            @"height": @(v.frame.size.height),
        };
        objc_setAssociatedObject(v, &kWAICollapsedBannerStateKey, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [waimmortal_collapsedBannerViews() addObject:v];
    BOOL changed = NO;
    if (!v.hidden || v.alpha > 0.01f || v.userInteractionEnabled) {
        v.hidden = YES;
        v.alpha = 0.0;
        v.userInteractionEnabled = NO;
        changed = YES;
    }
    CGRect f = v.frame;
    if (f.size.height > 0.5f) {
        f.size.height = 0.0;
        v.frame = f;
        changed = YES;
    }
    if (changed && [v.superview isKindOfClass:[UITableView class]]) {
        waimmortal_refreshTableHeaderIfNeeded((UITableView *)v.superview, v);
    }
}

BOOL waimmortal_restoreCollapsedBannerViewIfNeeded(UIView *v) {
    if (!v) return NO;
    NSDictionary *saved = objc_getAssociatedObject(v, &kWAICollapsedBannerStateKey);
    if (!saved) return NO;
    objc_setAssociatedObject(v, &kWAICollapsedBannerStateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [waimmortal_collapsedBannerViews() removeObject:v];
    v.hidden = [saved[@"hidden"] boolValue];
    v.alpha = [saved[@"alpha"] doubleValue];
    v.userInteractionEnabled = [saved[@"uie"] boolValue];
    CGFloat savedHeight = [saved[@"height"] doubleValue];
    CGRect f = v.frame;
    if (f.size.height < 0.5f && savedHeight > 0.5f) {
        f.size.height = savedHeight;
        v.frame = f;
    }
    if ([v.superview isKindOfClass:[UITableView class]]) {
        waimmortal_refreshTableHeaderIfNeeded((UITableView *)v.superview, v);
    }
    [v setNeedsLayout];
    [v.superview setNeedsLayout];
    return YES;
}

void waimmortal_restoreAllCollapsedBannerViews(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ waimmortal_restoreAllCollapsedBannerViews(); });
        return;
    }
    for (UIView *v in waimmortal_collapsedBannerViews().allObjects) {
        waimmortal_restoreCollapsedBannerViewIfNeeded(v);
    }
    [waimmortal_collapsedBannerViews() removeAllObjects];
}

void waimmortal_collapseOSUpdateTableHeader(UITableView *tv) {
    if (!tv || tWAIReassigningTableHeader) return;
    UIView *header = tv.tableHeaderView;
    if (!header) return;
    if (waimmortal_bannerViewContainsOSUpdateWarning(header, 0)) {
        BOOL needsRefresh = (!header.hidden || header.frame.size.height > 0.5f);
        waimmortal_collapseBannerView(header);
        if (needsRefresh) {
            // Reassign so UITableView recalculates reserved header height instead of leaving a blank gap.
            waimmortal_refreshTableHeaderIfNeeded(tv, header);
        }
    } else if (waimmortal_restoreCollapsedBannerViewIfNeeded(header)) {
        waimmortal_refreshTableHeaderIfNeeded(tv, header);
    }
}

BOOL waimmortal_isBannerLikeClassName(NSString *className) {
    if (!className.length) return NO;
    return [className containsString:@"Banner"] ||
           [className containsString:@"Notice"] ||
           [className containsString:@"Promotion"];
}

static CFMutableDictionaryRef gWAIBannerClassCache = NULL;
static os_unfair_lock gWAIBannerClassLock = OS_UNFAIR_LOCK_INIT;

BOOL waimmortal_isBannerLikeClass(Class cls) {
    if (!cls) return NO;
    os_unfair_lock_lock(&gWAIBannerClassLock);
    if (!gWAIBannerClassCache) {
        gWAIBannerClassCache = CFDictionaryCreateMutable(kCFAllocatorDefault, 0, NULL, NULL);
    }
    uintptr_t cached = (uintptr_t)CFDictionaryGetValue(gWAIBannerClassCache, (__bridge const void *)cls);
    os_unfair_lock_unlock(&gWAIBannerClassLock);
    if (cached) return cached == 2;

    BOOL banner = waimmortal_isBannerLikeClassName(NSStringFromClass(cls));
    os_unfair_lock_lock(&gWAIBannerClassLock);
    CFDictionarySetValue(gWAIBannerClassCache, (__bridge const void *)cls, (const void *)(uintptr_t)(banner ? 2 : 1));
    os_unfair_lock_unlock(&gWAIBannerClassLock);
    return banner;
}

void waimmortal_scanAndHideOSUpdateBanner(UIView *v, int depth) {
    if (!v || depth > 8) return;
    if ([v isKindOfClass:[UITabBar class]] ||
        [v isKindOfClass:[UINavigationBar class]]) {
        return;
    }
    if ([v isKindOfClass:[UITableView class]]) {
        UITableView *tv = (UITableView *)v;
        waimmortal_collapseOSUpdateTableHeader(tv);
        // Walk existing subviews without touching tv.visibleCells (which forces UITableView layout mid-layout).
        for (UIView *sub in tv.subviews) {
            waimmortal_scanAndHideOSUpdateBanner(sub, depth + 1);
        }
        return;
    }
    if ([v isKindOfClass:[UITableViewCell class]]) {
        if (waimmortal_isBannerLikeClass([v class])) {
            if (waimmortal_bannerViewContainsOSUpdateWarning(v, 0)) {
                waimmortal_collapseBannerView(v);
            } else {
                waimmortal_restoreCollapsedBannerViewIfNeeded(v);
            }
        }
        return;
    }
    if (waimmortal_isBannerLikeClass([v class])) {
        if (waimmortal_bannerViewContainsOSUpdateWarning(v, 0)) {
            waimmortal_collapseBannerView(v);
            return;
        }
        waimmortal_restoreCollapsedBannerViewIfNeeded(v);
    }
    for (UIView *sub in v.subviews) {
        waimmortal_scanAndHideOSUpdateBanner(sub, depth + 1);
    }
}

BOOL waimmortal_isBlockedExpiryOrDeprecationVCClassName(NSString *className) {
    if (!className.length) return NO;
    return [className containsString:@"WAExpired"] ||
           [className containsString:@"BuildExpired"] ||
           [className containsString:@"OSDeprecated"] ||
           [className containsString:@"PlatformDeprecated"] ||
           [className containsString:@"UnsupportedOS"] ||
           [className containsString:@"DeviceNotSupported"] ||
           [className containsString:@"JailbrokenDeviceNotSupported"];
}

BOOL waimmortal_shouldBlockPresentedViewController(UIViewController *vc, BOOL hideOSUpdateBanner) {
    if (!vc) return NO;
    NSString *className = NSStringFromClass([vc class]);
    if (waimmortal_isBlockedExpiryOrDeprecationVCClassName(className)) {
        return YES;
    }
    if (hideOSUpdateBanner && [vc isKindOfClass:[UIAlertController class]]) {
        UIAlertController *alert = (UIAlertController *)vc;
        NSString *combined = [NSString stringWithFormat:@"%@ %@", alert.title ?: @"", alert.message ?: @""];
        if (waimmortal_textMatchesExactOSUpdatePhrase(combined)) {
            return YES;
        }
    }
    return NO;
}
