// Exact WhatsApp UI labels across all 41 WhatsApp locales (sourced from WhatsApp 26.44.72
// Localizable.localite.values) for the moved Archived chats footer and tab-hiding title fallbacks.
#pragma once
#import <Foundation/Foundation.h>
#import "WABannerHelpers.h"

typedef struct {
    const char *locale;
    const char *archived;
    const char *chats;
    const char *calls;
    const char *updates;     // Updates | Status | Channels (pipe-separated)
    const char *communities;
} WAIAppLocaleEntry;

static const WAIAppLocaleEntry kWAI_AppLocales[] = {
    {"ar",      "مؤرشفة",              "الدردشات",      "المكالمات",         "التحديثات|الحالة|القنوات",         "المجتمعات"},
    {"bn",      "আর্কাইভ করা হয়েছে",  "চ্যাট",          "কল",                "আপডেট|স্ট্যাটাস|চ্যানেল",          "কমিউনিটি"},
    {"ca",      "Arxivat",             "Xats",          "Trucades",          "Actualitzacions|Estat|Canals",     "Comunitats"},
    {"cs",      "Archivováno",         "Chaty",         "Hovory",            "Aktuality|Stav|Kanály",            "Komunity"},
    {"da",      "Arkiveret",           "Chats",         "Opkald",            "Opdateringer|Status|Kanaler",      "Fællesskaber"},
    {"de",      "Archiviert",          "Chats",         "Anrufe",            "Aktuelles|Status|Kanäle",          "Communitys"},
    {"el",      "Αρχειοθετημένο",      "Συνομιλίες",    "Κλήσεις",           "Ενημερώσεις|Κατάσταση|Κανάλια",    "Κοινότητες"},
    {"en",      "Archived",            "Chats",         "Calls",             "Updates|Status|Channels",          "Communities|Community"},
    {"es",      "Archivado",           "Chats",         "Llamadas",          "Novedades|Estado|Canales",         "Comunidades"},
    {"fa",      "بایگانی\u200cشده",   "گفتگوها",       "تماسها",            "بهروزرسانیها|وضعیت|کانالها",       "انجمنها"},
    {"fi",      "Arkistoitu",          "Keskustelut",   "Puhelut",           "Päivitykset|Tila|Kanavat",         "Yhteisöt"},
    {"fr",      "Archivées",           "Discussions",   "Appels",            "Actus|Statut|Chaînes",             "Communautés"},
    {"ga",      "Sa chartlann",        "Comhráite",     "Glaonna",           "Nuashonruithe|Stádas|Na cainéil",  "Pobail"},
    {"gu",      "આર્કાઇવ કરેલી",      "ચેટ",           "કૉલ",               "અપડેટ|સ્ટેટસ|ચેનલો",              "કોમ્યુનિટી"},
    {"he",      "בארכיון",             "צ'אטים",        "שיחות",             "עדכונים|סטטוס|ערוצים",             "קהילות"},
    {"hi",      "आर्काइव में भेजा गया","चैट",           "कॉल्स|कॉल",         "अपडेट्स|स्टेटस|चैनल",              "कम्युनिटी"},
    {"hr",      "Arhivirano",          "Razgovori",     "Pozivi",            "Ažuriranja|Status|Kanali",         "Zajednice"},
    {"hu",      "Archivált",           "Csevegések",    "Hívások",           "Frissítések|Állapot|Csatornák",    "Közösségek"},
    {"id",      "Diarsipkan",          "Obrolan",       "Panggilan",         "Pembaruan|Status|Saluran",         "Komunitas"},
    {"it",      "Archiviato",          "Chat",          "Chiamate",          "Aggiornamenti|Stato|Canali",       "Community"},
    {"ja",      "アーカイブ済み",      "チャット",      "通話|通話履歴",     "アップデート|ステータス|チャンネル","コミュニティ"},
    {"ko",      "보관됨",              "채팅|대화",     "통화",              "업데이트|상태|채널",               "커뮤니티"},
    {"mr",      "संग्रहित",            "चॅट्स|चॅट",     "कॉल",               "अपडेट|स्टेटस|चॅनल",                "कम्युनिटी"},
    {"ms",      "Diarkibkan",          "Sembang",       "Panggilan",         "Kemas kini|Status|Saluran",        "Komuniti"},
    {"nb",      "Arkivert",            "Chatter",       "Anrop",             "Oppdateringer|Status|Kanaler",     "Fellesskap"},
    {"nl",      "Gearchiveerd",        "Chats",         "Gesprekken",        "Updates|Status|Kanalen",           "Community's"},
    {"pl",      "Zarchiwizowany",      "Czaty",         "Połączenia|Rozmowy","Aktualizacje|Status|Kanały",       "Społeczności"},
    {"pt",      "Arquivado",           "Conversas",     "Ligações",          "Atualizações|Status|Canais",       "Comunidades"},
    {"pt-PT",   "Arquivado",           "Conversas",     "Chamadas",          "Atualizações|Estado|Canais",       "Comunidades"},
    {"ro",      "Arhivat",             "Conversații",   "Apeluri",           "Noutăți|Stare|Canale",             "Comunități"},
    {"ru",      "В архиве",            "Чаты",          "Звонки",            "Актуальное|Статус|Каналы",         "Сообщества"},
    {"sk",      "Archivované",         "Chaty",         "Hovory",            "Novinky|Status|Kanály",            "Komunity"},
    {"sv",      "Arkiverad",           "Chattar",       "Samtal",            "Uppdateringar|Status|Kanaler",     "Communities"},
    {"th",      "จัดเก็บแล้ว",         "แชท",           "การโทร",            "อัปเดต|สถานะ|ช่อง",                "ชุมชน"},
    {"tr",      "Arşivlenmiş",         "Sohbetler",     "Aramalar",          "Güncellemeler|Durum|Kanallar",     "Topluluklar"},
    {"uk",      "Заархівовано",        "Бесіди",        "Дзвінки",           "Оновлення|Статус|Канали",          "Спільноти"},
    {"ur",      "آرکائیو کردہ",        "چیٹس",          "کالز",              "اپ ڈیٹس|اسٹیٹس|چینلز",             "کمیونٹیز"},
    {"vi",      "Đã lưu trữ",          "Đoạn chat",     "Cuộc gọi",          "Cập nhật|Trạng thái|Kênh",         "Cộng đồng"},
    {"zh-HK",   "已封存",              "對話",          "通話",              "最新消息|動態|頻道",               "社群"},
    {"zh-Hans", "已归档",              "聊天",          "通话",              "更新|动态|频道",                   "社群"},
    {"zh-Hant", "已封存",              "對話",          "通話",              "最新動態|動態|頻道",               "社群"},
};

static NSString *waimmortal_normalizeTabTitle(NSString *rawTitle) {
    if (![rawTitle isKindOfClass:[NSString class]] || rawTitle.length == 0) return @"";
    NSString *norm = waimmortal_normalizeBannerText(rawTitle);
    return [[norm stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
}

static NSSet<NSString *> *waimmortal_buildTabTitleSet(size_t fieldOffset) {
    NSMutableSet<NSString *> *set = [NSMutableSet setWithCapacity:64];
    size_t count = sizeof(kWAI_AppLocales) / sizeof(kWAI_AppLocales[0]);
    for (size_t i = 0; i < count; i++) {
        const char *const *fieldPtr = (const char *const *)((const uint8_t *)&kWAI_AppLocales[i] + fieldOffset);
        if (!fieldPtr || !*fieldPtr) continue;
        NSString *entry = [NSString stringWithUTF8String:*fieldPtr];
        for (NSString *part in [entry componentsSeparatedByString:@"|"]) {
            NSString *norm = waimmortal_normalizeTabTitle(part);
            if (norm.length > 0) [set addObject:norm];
        }
    }
    return [set copy];
}

static BOOL waimmortal_titleMatchesCommunityTab(NSString *title) {
    static NSSet<NSString *> *titles = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ titles = waimmortal_buildTabTitleSet(offsetof(WAIAppLocaleEntry, communities)); });
    NSString *norm = waimmortal_normalizeTabTitle(title);
    return norm.length > 0 && [titles containsObject:norm];
}

static BOOL waimmortal_titleMatchesChannelsTab(NSString *title) {
    static NSSet<NSString *> *titles = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ titles = waimmortal_buildTabTitleSet(offsetof(WAIAppLocaleEntry, updates)); });
    NSString *norm = waimmortal_normalizeTabTitle(title);
    return norm.length > 0 && [titles containsObject:norm];
}

static BOOL waimmortal_titleMatchesCallsTab(NSString *title) {
    static NSSet<NSString *> *titles = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ titles = waimmortal_buildTabTitleSet(offsetof(WAIAppLocaleEntry, calls)); });
    NSString *norm = waimmortal_normalizeTabTitle(title);
    return norm.length > 0 && [titles containsObject:norm];
}

static BOOL waimmortal_titleMatchesChatsTab(NSString *title) {
    static NSSet<NSString *> *titles = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ titles = waimmortal_buildTabTitleSet(offsetof(WAIAppLocaleEntry, chats)); });
    NSString *norm = waimmortal_normalizeTabTitle(title);
    return norm.length > 0 && [titles containsObject:norm];
}

static NSString *waimmortal_archivedTitleLookup(NSString *rawLang) {
    if (![rawLang isKindOfClass:[NSString class]] || rawLang.length == 0) return nil;
    if ([rawLang caseInsensitiveCompare:@"Base"] == NSOrderedSame) return nil;
    NSString *code = waimmortal_canonicalLocaleCode(rawLang);
    size_t count = sizeof(kWAI_AppLocales) / sizeof(kWAI_AppLocales[0]);
    for (size_t i = 0; i < count; i++) {
        NSString *entryCode = [NSString stringWithUTF8String:kWAI_AppLocales[i].locale];
        if ([entryCode isEqualToString:code]) {
            return [NSString stringWithUTF8String:kWAI_AppLocales[i].archived];
        }
    }
    return nil;
}

static NSString *waimmortal_archivedTitleForLocale(NSString *rawLang) {
    return waimmortal_archivedTitleLookup(rawLang) ?: @"Archived";
}

static NSString *waimmortal_localizedArchivedTitle(void) {
    static NSString *cached = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        for (NSString *lang in [NSBundle mainBundle].preferredLocalizations) {
            NSString *found = waimmortal_archivedTitleLookup(lang);
            if (found.length > 0) { cached = found; return; }
        }
        for (NSString *lang in [NSLocale preferredLanguages]) {
            NSString *found = waimmortal_archivedTitleLookup(lang);
            if (found.length > 0) { cached = found; return; }
        }
        cached = @"Archived";
    });
    return cached ?: @"Archived";
}
