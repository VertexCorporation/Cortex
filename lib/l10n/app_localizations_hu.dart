// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hungarian (`hu`).
class AppLocalizationsHu extends AppLocalizations {
  AppLocalizationsHu([String locale = 'hu']) : super(locale);

  @override
  String get characterColors => 'Karakter színei';

  @override
  String get selectedChats => 'Kijelölt beszélgetések';

  @override
  String get duplicateTurn =>
      'A kérés már beérkezett, ezért nem küldtük el újra.';

  @override
  String get switchCamera => 'Kameraváltás';

  @override
  String get cameraAccessNeeded =>
      'Engedélyezd a kamera használatát a beállításokban.';

  @override
  String get cameraFlash => 'Vaku';

  @override
  String get cameraMissing => 'Nem található kamera.';

  @override
  String get cameraBusy =>
      'A kamera nem érhető el. Zárd be a többi kameraalkalmazást és próbáld újra.';

  @override
  String get visionUnavailable => 'Nincs elérhető modell a kép értelmezéséhez.';

  @override
  String get chatNotificationReply => 'Válasz';

  @override
  String get replaceSystemDraft =>
      'Lecseréled a jelenlegi piszkozatot és a mellékleteket?';

  @override
  String get cortexCalls => 'Cortex-hívások';

  @override
  String get cortexCallsHint =>
      'Az alkalmazásban ezen az eszközön legfeljebb hetente egyszer 10 és 20 óra között, a csendes időszakon kívül. A céljaidról is kérdezhet.';

  @override
  String get callIncoming => 'Bejövő hanghívás';

  @override
  String get callDecline => 'Elutasítás';

  @override
  String get callAnswer => 'Fogadás';

  @override
  String get callHello => 'Szia! Hogy vagy ma?';

  @override
  String get callGoals => 'Szia! Hogy haladsz a céljaiddal?';

  @override
  String get socialAccountMissing =>
      'Nem találtak Vertex fiókot. Jelentkezz, hogy folytassuk.';

  @override
  String get pauseSpeech => 'Szünet';

  @override
  String get axonPlugins => 'Bővítőmodulok';

  @override
  String get axonComingSoon => 'Hamarosan.';

  @override
  String get chatImageEditFailed => 'A képet nem sikerült szerkeszteni.';

  @override
  String get chatMediaFailed => 'A médiatartalom nem hozható létre.';

  @override
  String get chatServiceBusy => 'A szolgáltatás foglalt. Próbáld újra később.';

  @override
  String get chatAttachmentsTooLarge =>
      'A mellékletek túl nagyok. Válassz kisebb fájlokat.';

  @override
  String get prefGeneral => 'Általános';

  @override
  String get prefOther => 'Egyéb';

  @override
  String get advancedTitle => 'Speciális';

  @override
  String get apiKeysTitle => 'API-kulcsok';

  @override
  String get apiKeysNote =>
      'A kulcsokat biztonságosan, csak ezen az eszközön tároljuk.';

  @override
  String get apiKeysAdd => 'Kulcs hozzáadása';

  @override
  String get apiKeysField => 'API-kulcs';

  @override
  String get apiKeysAccountId => 'Fiókazonosító';

  @override
  String get apiKeysWorks => 'Működik';

  @override
  String get apiKeysRejected => 'A szolgáltató nem fogadta el ezt a kulcsot.';

  @override
  String get apiKeysUnavailable =>
      'A kulcsot nem sikerült ellenőrizni. Próbáld újra később.';

  @override
  String get apiKeysSave => 'Ellenőrzés és mentés';

  @override
  String get apiKeysRemoveConfirm => 'Eltávolítod ezt a kulcsot?';

  @override
  String get prefGuest => 'Nincs bejelentve';

  @override
  String get prefAppearance => 'Megjelenés';

  @override
  String get prefSupport => 'Támogatás';

  @override
  String get prefStyle => 'Válasz módja';

  @override
  String get prefCustom => 'Egyedi utasítások';

  @override
  String get prefChat => 'Csevegőbillentyűzet';

  @override
  String get prefDevice => 'Eszköztárolás';

  @override
  String get prefFont => 'A beszélgetés szövegének mérete';

  @override
  String get prefLeading => 'Vonaltávolság';

  @override
  String get prefWrap => 'Törléskódsorok';

  @override
  String get prefAccent => 'Akcentus színe';

  @override
  String get prefMotion => 'Mozgáscsökkentés';

  @override
  String get prefContrast => 'A kontraszt növelése';

  @override
  String get prefKeyboard => 'A billentyűzet megjelenítése indításkor';

  @override
  String get prefEnter => 'Küldés az Enterrel';

  @override
  String get prefTimes => 'Üzenetidőpontok megjelenítése';

  @override
  String get prefPlain => 'Másolás egyszerű szövegként';

  @override
  String get prefFollow => 'A válaszok automatikus követése';

  @override
  String get prefHaptics => 'Haptikus visszajelzések';

  @override
  String get prefTone => 'Ton';

  @override
  String get prefLength => 'Válasz hossza';

  @override
  String get prefEmoji => 'Emoji';

  @override
  String get prefStructure => 'Címek és listák';

  @override
  String get prefEnergy => 'Enthusiasma';

  @override
  String get prefAddress => 'Cím';

  @override
  String get prefReplyLanguage => 'Válasznyelv';

  @override
  String get prefRate => 'Az eszköz beszédsebessége';

  @override
  String get prefDictation => 'Diktálási nyelv';

  @override
  String get prefRead => 'Hangcsevejben beszélj !';

  @override
  String get prefWifi => 'Modellek letöltése Wi-re - Csak Fi';

  @override
  String get prefConfirm => 'Kérdés a 100 MB feletti letöltések előtt';

  @override
  String get prefSpace => 'Alapértelmezett szólap';

  @override
  String get prefPrivacy =>
      'Az alkalmazás előnézetének elrejtése a legújabb alkalmazásokban';

  @override
  String get prefWifiNeeded =>
      'Csatlakozás a Wi - Fi letöltéséhez ezt a modellt.';

  @override
  String get prefUnknownSize => 'Ismeretlen méret';

  @override
  String get prefAuto => 'Automatikus';

  @override
  String get prefNormal => 'Normál';

  @override
  String get prefSmall => 'Kicsi';

  @override
  String get prefLarge => 'Nagy';

  @override
  String get prefCompact => 'Szoros';

  @override
  String get prefWide => 'Széles';

  @override
  String get prefFormal => 'Hivatalos';

  @override
  String get prefNatural => 'Természetes';

  @override
  String get prefFriendly => 'Friendly';

  @override
  String get prefBrief => 'Rövid';

  @override
  String get prefBalanced => 'Kiegyenlített';

  @override
  String get prefDetailed => 'Részletes';

  @override
  String get prefNever => 'Nincs';

  @override
  String get prefLess => 'Kevesebb';

  @override
  String get prefMore => 'Több';

  @override
  String get prefOften => 'Gyakran';

  @override
  String get prefInformal => 'Nem hivatalos';

  @override
  String get prefPolite => 'Udvarias';

  @override
  String get prefAll => 'Valamennyi';

  @override
  String get prefPreview => 'Előnézet';

  @override
  String get prefSampleShort => '25 percig tanulok.';

  @override
  String get prefSample =>
      'Válassz témát. Tanuljunk 25 percet, aztán tartsunk egy rövid szünetet.';

  @override
  String get prefSampleLong =>
      'Válassz egy témát és némasági értesítéseket. Tanuljatok 25 percet, tartsatok egy kis szünetet, és magyarázzátok el, mit tanultatok a saját szavaitokban.';

  @override
  String get prefFriendlyIntro => 'Kezdjük együtt.';

  @override
  String get prefFormalIntro => 'Javasolt megközelítés';

  @override
  String get prefEnterHint =>
      'Fizikai billentyűzeten használja a Shift + Entert egy új vonalhoz.';

  @override
  String get prefMemoryHint => 'Mire kell emlékeznie Cortexnek ?';

  @override
  String get prefInstructionsHint => 'Hogy reagáljon a Cortex ?';

  @override
  String get prefExampleMemory =>
      'Angolul tanulok. Szeretem a mindennapi élet példáit.';

  @override
  String get prefExampleCustom =>
      'Kezdjük egy rövid összegzéssel, aztán mondj egy példát.';

  @override
  String get prefNewMemory => 'Memória hozzáadása';

  @override
  String get prefEditMemory => 'Memória szerkesztése';

  @override
  String get prefVoice => 'Hang';

  @override
  String get prefAutoVoiceHint =>
      'Az egyikre vonatkozik - az egyikre - egy hangcsevej. Flow megtartja a saját hangját.';

  @override
  String get prefNeutral => 'Semleges';

  @override
  String get prefBlue => 'Kék';

  @override
  String get prefGreen => 'Zöld';

  @override
  String get prefPurple => 'Lila';

  @override
  String get prefOrange => 'Narancs';

  @override
  String get prefReset => 'Alapértelmezés';

  @override
  String get prefDownloadHint =>
      'Új letöltésekre vonatkozik. Lehet, hogy az eszközhöz még szükség van megerősítésre.';

  @override
  String get welcomeIntro =>
      'Szia, Cortex vagyok ! Összehozom az MI modelleket, és használom az erejüket, mint Doom doktornő, haha !';

  @override
  String get welcomeInvite => 'De először is, hadd ismerjék meg egymást.';

  @override
  String get welcomeHeading => 'Üdv a Cortexben !';

  @override
  String get welcomeAccount => 'Jelentkezzen be a Vertex fiókjába.';

  @override
  String get welcomeLegal =>
      'A folytatásával elfogadja a Szolgáltatási és Adatvédelmi szabályzatot.';

  @override
  String get featureImageShort => 'Kép';

  @override
  String get featureVideoShort => 'Videó';

  @override
  String get featureMusicShort => 'Zene';

  @override
  String get featureVoiceShort => 'Hang';

  @override
  String get spaceTitle => 'Terület';

  @override
  String get spaceSuggested => 'Javasolt';

  @override
  String get spaceFavorites => 'Kedvencek';

  @override
  String get spaceSearch => 'Keresés';

  @override
  String get spaceEmpty => 'Üres a tered. Adja hozzá az első fájlt.';

  @override
  String get spaceNoFavorites =>
      'Nyomja meg, és tartsa a fájlt hozzá a kedvencek.';

  @override
  String get spaceNoMatches => 'Nincs egyező fájl';

  @override
  String get spaceHide => 'Eltávolítás az űrből';

  @override
  String get spaceHidden =>
      'Eltávolítva az űrből. A fájl még mindig rajta van az eszközén.';

  @override
  String get spaceUndo => 'Visszavonás';

  @override
  String get spaceFavorite => 'Hozzáadás a kedvencekhez';

  @override
  String get spaceUnfavorite => 'Eltávolítás a kedvencekből';

  @override
  String get spaceRefresh => 'Frissítés';

  @override
  String get spaceRecent => 'Legközelebbre.';

  @override
  String get spaceName => 'Név szerint';

  @override
  String get spaceUnavailable => 'Ez a fájl már nem elérhető.';

  @override
  String get spaceMore => 'További lehetőségek';

  @override
  String get spaceOpen => 'Előnézet';

  @override
  String get benefitMoreVoiceChat => 'Több hangalapú csevegés';

  @override
  String systemTimeInfo(String formattedTime) {
    return 'Jelenlegi dátum és idő: $formattedTime.';
  }

  @override
  String get cancel => 'Mégse';

  @override
  String get remove => 'Eltávolítás';

  @override
  String get download => 'Letöltés';

  @override
  String get resume => 'Folytatás';

  @override
  String get copy => 'Másolás';

  @override
  String get chat => 'Chat';

  @override
  String get branch => 'Elágazás';

  @override
  String get locked => 'Lezárva';

  @override
  String get languageModels => 'Nyelvi modellek';

  @override
  String get light => 'Fény';

  @override
  String get theme => 'Téma';

  @override
  String get lightTheme => 'Fénytéma';

  @override
  String get darkTheme => 'Sötét téma';

  @override
  String get no => 'Nem';

  @override
  String get yes => 'Igen';

  @override
  String get done => 'Kész';

  @override
  String get bestValue => 'Legjobb érték';

  @override
  String get selected => 'Kiválasztva';

  @override
  String get descriptionSection => 'Leírás';

  @override
  String get searchHint => 'Keresés';

  @override
  String get messageHint => 'Kérdezz bármit';

  @override
  String get messageHintShort => 'Kérdezz';

  @override
  String get messageCopied => 'Az üzenet a vágólapra másolva.';

  @override
  String get retry => 'Próbálja újra';

  @override
  String get systemInfo => 'Rendszerinformációk';

  @override
  String deviceMemory(Object memory) {
    return 'Eszközmemória: $memory GB';
  }

  @override
  String get memory => 'Memória';

  @override
  String get storage => 'Tárolás';

  @override
  String get freeStorage => 'Ingyenes tárolás';

  @override
  String get totalStorage => 'Teljes tárhely';

  @override
  String get usedStorage => 'Használt tárolás';

  @override
  String get totalMemory => 'Teljes memória';

  @override
  String get usedMemory => 'Használt memória';

  @override
  String get modelsTitle => 'Könyvtár';

  @override
  String get localModels => 'Helyi modellek';

  @override
  String get selectGGUFFile => 'Válassza ki a GGUF fájlt';

  @override
  String get errorGGUF => 'Kérjük, csak GGUF formátumú fájlt válasszon.';

  @override
  String get myModels => 'Saját modelljeim';

  @override
  String get create => 'Létrehozása';

  @override
  String modelProducer(Object producer) {
    return 'Gyártó: $producer';
  }

  @override
  String modelDescription(Object description) {
    return '$description';
  }

  @override
  String get modelLabel => 'Modell';

  @override
  String get editConversationTitle => 'Cím módosítása';

  @override
  String get newTitle => 'Új cím';

  @override
  String get save => 'Mentés';

  @override
  String get noConversationsMessage => 'Nincs beszélgetés, kezdj el csevegni!';

  @override
  String get startChat => 'Csevegés indítása';

  @override
  String get noChats => 'Nincs csevegés';

  @override
  String get noStarredChats => 'Rögzített beszélgetések';

  @override
  String get noStarredChatsMessage => 'Még nincs rögzített beszélgetés';

  @override
  String get starConversation => 'Rögzítés';

  @override
  String get unstarConversation => 'Rögzítés feloldása';

  @override
  String get renameConversation => 'Cím módosítása';

  @override
  String get conversationName => 'Beszélgetés neve';

  @override
  String get deleteConversation => 'A beszélgetés törlése';

  @override
  String get deleteConversationConfirm =>
      'Biztos, hogy törölni akarod ezt a beszélgetést ? Ezt az intézkedést nem lehet visszavonni.';

  @override
  String get archive => 'Archívum';

  @override
  String get multiSelect => 'Többszörös';

  @override
  String get loginToYourAccount => 'Bejelentkezés';

  @override
  String get createYourAccount => 'Regisztráció';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Jelszó';

  @override
  String get confirmPassword => 'Jelszó megerősítése';

  @override
  String get invalidEmail => 'Kérjük, adjon meg egy érvényes e-mail címet.';

  @override
  String get invalidPassword =>
      'A jelszónak legalább 6 karakter hosszúnak kell lennie.';

  @override
  String get rememberMe => 'Emlékezz rám';

  @override
  String get forgotPassword => 'Elfelejtetted a jelszavad?';

  @override
  String get or => 'Vagy';

  @override
  String get continueWithGoogle => 'Folytatás a Google-lal';

  @override
  String get dontHaveAccount => 'Nincs fiókod?';

  @override
  String get alreadyHaveAccount => 'Már van fiókja?';

  @override
  String get signUp => 'Regisztráció';

  @override
  String get logIn => 'Bejelentkezés';

  @override
  String get passwordsDoNotMatch => 'A jelszavak nem egyeznek.';

  @override
  String get wrongPassword => 'Helytelen jelszó.';

  @override
  String get emailAlreadyInUse => 'Ez az e-mail már használatban van.';

  @override
  String get weakPassword => 'A jelszó túl gyenge.';

  @override
  String get authError => 'Hitelesítési hiba';

  @override
  String get usernameTaken => 'Ez a felhasználónév már foglalt.';

  @override
  String get username => 'Felhasználónév';

  @override
  String get resendCode => 'Ellenőrző e-mail újraküldése';

  @override
  String get pleaseCheckYourEmail =>
      'A Cortex használatához igazolnia kell az e-mail-címét. \nEllenőrző linket küldtünk az e-mail címére, kérjük, ellenőrizze e-mailjeit.';

  @override
  String get verifyYourEmail => 'E-mail igazolása';

  @override
  String get seconds => 'másodperc';

  @override
  String get maxResendLimitReached =>
      'Elérte az ellenőrző e-mailek maximális számát';

  @override
  String get verificationScreenContinueWithoutVerification =>
      'Folytatás ellenőrzés nélkül';

  @override
  String get verificationScreenWarning =>
      'Még ha folytatja is, az 1 napos fiókellenőrzési időszak továbbra is érvényben marad a fiókjában. Ha addig nem igazolta fiókját, a rendszer törli az alkalmazásból.';

  @override
  String get unverifiedAccountHeader => 'Fiókja nincs ellenőrizve';

  @override
  String unverifiedAccountWarning(Object timeLeft) {
    return 'Ha nem igazolja vissza fiókját $timeLeft-on belül, akkor az törlődik';
  }

  @override
  String get verifyNow => 'Ellenőrzés most';

  @override
  String get linkSent => 'Link elküldve';

  @override
  String get accountDeletionRequested =>
      'Fióktörlési kérelmét megkaptuk, és fiókja le van tiltva.';

  @override
  String get tooManyRequests => 'Túl sok kérés';

  @override
  String get regenerate => 'Regenerátum';

  @override
  String get confirmDeleteAccount => 'Biztosan törölni szeretné fiókját?';

  @override
  String get deleteAccount => 'Fiók törlése';

  @override
  String get delete => 'Törlés';

  @override
  String get passwordRequired => 'Jelszó szükséges.';

  @override
  String get deleteDescription =>
      'Az Ön által törölt adatok véglegesen törlődnek szerverünkről és eszközéről. Ezeket a műveleteket nem lehet visszavonni.';

  @override
  String get editProfile => 'Profil szerkesztése';

  @override
  String get displayName => 'Megjelenítési név';

  @override
  String get profileUpdated => 'A profil sikeresen frissítve';

  @override
  String get logout => 'Kijelentkezés';

  @override
  String get profile => 'Profil';

  @override
  String get manageProfileDescription => 'Kezelje profilját és Cortex-fiókját.';

  @override
  String get accessSettingsDescription =>
      'Hozzáférhet a súgóhoz, beválthatja a kódokat, megoszthatja a Cortexet, és megtekintheti irányelveinket.';

  @override
  String get languageDescription =>
      'Az alkalmazás felületének alapértelmezett nyelvét bármikor módosíthatja.';

  @override
  String get themeDescription =>
      'Igény szerint válthat a világos és a sötét témák között. A kiválasztott téma a Cortex felületén lesz érvényes.';

  @override
  String get iHaveReadAndAgree =>
      'Elolvastam és elfogadom a szolgáltatási feltételeket';

  @override
  String get downloading => 'Letöltés...';

  @override
  String get downloadSuccess => 'Letöltés sikeres';

  @override
  String get downloadFailed => 'Letöltés sikertelen';

  @override
  String downloaded(Object percent) {
    return '$percent% letöltött';
  }

  @override
  String get downloadPaused => 'Letöltés szünetel.';

  @override
  String get purchaseError => 'Vásárlási hiba';

  @override
  String get purchasePlus => 'Cortex Plus vásárlás';

  @override
  String get plusDescription => 'Elit mesterséges intelligencia tapasztalat';

  @override
  String get annual => 'Éves';

  @override
  String get monthly => 'Havi';

  @override
  String get manageSubscription => 'Előfizetés kezelése';

  @override
  String purchasePlan(String planName) {
    return 'Vásárlás $planName';
  }

  @override
  String monthlyPlanDescription(String price) {
    return '$price/hó, havi számlázás';
  }

  @override
  String get purchasePro => 'Vásárolja meg Cortex Pro';

  @override
  String get proDescription => 'Premier mesterséges intelligencia tapasztalat';

  @override
  String get purchaseUltra => 'Vásároljon Cortex Ultra';

  @override
  String get ultraDescription => 'A mesterséges intelligencia csúcsa';

  @override
  String get upgradeSubscription => 'Frissítési előfizetés';

  @override
  String get purchaseStreamError => 'Vásárlási adatfolyam hiba.';

  @override
  String get productNotFound => 'A termék nem található';

  @override
  String get noProductsFound => 'Nem található termék';

  @override
  String get termsOfServiceAndPrivacyPolicyWarning =>
      'A megrendelés leadásával Ön elfogadja a Szolgáltatási feltételeket és az Adatvédelmi szabályzatot. Erre a szövegre kattintva többet megtudhat az Általános Szerződési Feltételekről és az Adatvédelmi szabályzatunkról. Az előfizetés automatikusan megújul, hacsak az automatikus megújítást nem kapcsolják ki legalább 24 órával az aktuális időszak vége előtt.';

  @override
  String get termsOfService => 'Szolgáltatási feltételek';

  @override
  String get privacyPolicy => 'Adatvédelmi szabályzat';

  @override
  String get renamed => 'Átnevezve';

  @override
  String get report => 'Jelentés';

  @override
  String get reportDialogTitle => 'Jelentés benyújtása';

  @override
  String get reportDescriptionLabel => 'Mi a probléma?';

  @override
  String get reportHarmful => 'Ez káros/nem biztonságos';

  @override
  String get reportNotTrue => 'Ez nem igaz';

  @override
  String get reportNotHelpful => 'Ez nem hasznos';

  @override
  String get closeButton => 'Bezárás';

  @override
  String get submitButton => 'Beküldés';

  @override
  String get reportErrorMessage =>
      'Kérjük, válasszon egy okot a bejelentéshez.';

  @override
  String get capabilitiesSection => 'Képességek';

  @override
  String get featurePhotoTitle => 'Fénykép szkennelése';

  @override
  String get featurePhotoDescription =>
      'Ez a modell képes fényképeket beolvasni fényképezőgépen vagy képfájlokon keresztül.';

  @override
  String get featureOfflineTitle => 'Offline működés';

  @override
  String get featureOfflineDescription =>
      'Futtassa a modellt internetkapcsolat nélkül, hogy adatai biztonságban legyenek.';

  @override
  String get featureRoleplayTitle => 'Szerepjáték';

  @override
  String get featureRoleplayDescription =>
      'A szerepjátékos modellek lehetővé teszik különféle csevegések és forgatókönyvek létrehozását.';

  @override
  String get roleModels => 'Szerepjáték modellek';

  @override
  String get parameters => 'Paraméterek';

  @override
  String get context => 'Kontextus';

  @override
  String get finalPreparation => 'Az utolsó előkészületek folynak.';

  @override
  String get shareApp => 'Oszd meg az alkalmazást';

  @override
  String get ourStory => 'A mi történetünk';

  @override
  String get rateUs => 'Értékeljen minket';

  @override
  String get share => 'Megosztás';

  @override
  String get shareSubject => 'Cortex';

  @override
  String get selectText => 'Szöveg kiválasztása';

  @override
  String get thinking => 'Gondolkodás';

  @override
  String get user => 'Felhasználó';

  @override
  String get help => 'Segítség';

  @override
  String get supportCreator => 'Alkotó támogatása';

  @override
  String get enterYourTag =>
      'Támogasd kedvenc alkotóidat! Írja be egyedi címkéjüket alább, hogy részesedést szerezzen Cortex vásárlásaiból.';

  @override
  String get creatorTag => 'Alkotói címke';

  @override
  String get support => 'Támogatás';

  @override
  String get tagCannotBeEmpty => 'Az alkotói címke nem lehet üres';

  @override
  String get userId => 'Felhasználói azonosító';

  @override
  String get deleteAllConversationsConfirmTitle => 'Törli az összes csevegést?';

  @override
  String get deleteAllConversationsConfirmMessage =>
      'Biztosan törli az összes csevegést? Ezt nem lehet visszavonni.';

  @override
  String get conversationDeleted => 'A beszélgetés törölve!';

  @override
  String get allConversationsDeleted =>
      'Az összes beszélgetést sikeresen töröltük!';

  @override
  String get deleteAll => 'Összes törlése';

  @override
  String get deleteAllConversationsButton => 'Az összes beszélgetés törlése';

  @override
  String get confirmWord => 'Típus VERTEX';

  @override
  String get confirmWordError => 'Rosszul írtad be';

  @override
  String get chinese => 'kínai';

  @override
  String get french => 'francia';

  @override
  String get japanese => 'japán';

  @override
  String get dutch => 'holland';

  @override
  String get russian => 'orosz';

  @override
  String get korean => 'koreai';

  @override
  String get english => 'angol';

  @override
  String get turkish => 'török ​​';

  @override
  String get hindi => 'hindi';

  @override
  String get portuguese => 'portugál';

  @override
  String get indonesian => 'indonéz';

  @override
  String get azerbaijani => 'azerbajdzsáni';

  @override
  String get german => 'német';

  @override
  String get spanish => 'spanyol';

  @override
  String get italian => 'olasz';

  @override
  String get arabic => 'arab';

  @override
  String get ram => 'RAM';

  @override
  String get usernameTooShort => 'A felhasználónév túl rövid.';

  @override
  String get usernameTooLong =>
      'A felhasználónév nem haladhatja meg a 16 karaktert.';

  @override
  String get invalidUsernameCharacters =>
      'Csak ezek a betűk: \'abcÃ§defgÄŸhÄ±ijklmnoÃ¶prsÅŸtuÃ¼vyzxqw\' és a \'.\', \'-\', \'_\' karakterek használhatók a felhasználónévben.';

  @override
  String get noInternetConnection => 'Nincs internet kapcsolat.';

  @override
  String get chats => 'Legutóbbi';

  @override
  String get library => 'Könyvtár';

  @override
  String get text => 'Szöveg';

  @override
  String get removeModel => 'Modell eltávolítása';

  @override
  String get insufficientRAM => 'Kevés a memória';

  @override
  String get insufficientStorage => 'Kevés tárhely';

  @override
  String confirmRemoveModel(Object model) {
    return 'Biztosan eltávolítja a $model modellt az eszközről? Ezzel törli az adott modellel folytatott korábbi beszélgetéseket is.';
  }

  @override
  String get noMatchingModels => 'Nem található megfelelő modell.';

  @override
  String get benefit1 => 'Megnövelt beszélgetési korlátok';

  @override
  String get benefit3 => 'Profilhatás';

  @override
  String get benefit4 => 'Tagsági jelvény';

  @override
  String get benefit5 => 'Hozzon létre több online mesterséges intelligenciát';

  @override
  String get benefit7 => 'További használati korlátok';

  @override
  String get benefit8 => 'Modellek hozzáadása';

  @override
  String get benefit9 => 'Új témák';

  @override
  String get benefit10 => 'További mellékletek';

  @override
  String get benefit11 => 'Tovább Flow Mode';

  @override
  String get oldBenefits => 'Minden előny az alacsonyabb előfizetésekből';

  @override
  String get confirm => 'Erősítse meg';

  @override
  String get changePassword => 'Jelszó módosítása';

  @override
  String get logoutConfirmationTitle => 'Biztos, hogy ki akar jelentkezni?';

  @override
  String get settings => 'Beállítások';

  @override
  String get language => 'Alkalmazás nyelve';

  @override
  String get dark => 'Sötét';

  @override
  String get oldPassword => 'Régi jelszó';

  @override
  String get newPassword => 'Új jelszó';

  @override
  String get passwordUpdated => 'Jelszó frissítve.';

  @override
  String get stop => 'Stop';

  @override
  String get copyrights => 'Hozzárendelések';

  @override
  String get love => 'Szerelem';

  @override
  String get nature => 'Természet';

  @override
  String get behindTheSlaughter => 'A vágás mögött';

  @override
  String get cyberpunk => 'Cyberpunk';

  @override
  String get sunset => 'Naplemente';

  @override
  String get coffee => 'Kávé';

  @override
  String get deepSpace => 'Deep Space';

  @override
  String get grayscale => 'Szürkeárnyalatos';

  @override
  String get ocean => 'Óceán';

  @override
  String get scarletSnow => 'Skarlát hó';

  @override
  String get requestFailed => 'Hiba történt. Kérjük, próbálja újra.';

  @override
  String get errorDetailsHint => 'Koppintson a részletek megtekintéséhez.';

  @override
  String get changeModel => 'Változás';

  @override
  String get edit => 'Szerkesztés';

  @override
  String get editingMessageInfo =>
      'Az üzenet szerkesztése innen indítja újra a beszélgetést.';

  @override
  String get editingNotification => 'Jelenleg szerkesztési módban van';

  @override
  String get featurePluralTitle => 'Többes szám';

  @override
  String get featurePluralDescription =>
      'Ez a modell automatikusan integrálhat további változatokat, ezáltal bővítve funkcionális képességeit, hogy a műveletek széles skáláját támogassa fokozott teljesítménnyel.';

  @override
  String get nameLabel => 'AI neve';

  @override
  String get summaryLabel => 'AI összefoglaló';

  @override
  String get add => 'Hozzáadás';

  @override
  String get aiExplanationTitle => 'Mesterséges intelligencia leírása';

  @override
  String get aiExplanationDescription =>
      'Kérjük, adja meg a mesterséges intelligencia modell architektúrájának, képzési folyamatának, teljesítménymutatóinak, alkalmazási területeinek és egyéb fontos jellemzőinek részletes leírását.';

  @override
  String get preInputTitle => 'Mesterséges intelligencia előbevitel';

  @override
  String get preInputDescription =>
      'Kérjük, állítson be egy előre bemenetet, amely irányítja a modelljét a karakterkészítési folyamatban. Ebben a részben a karakterrel kapcsolatos információkat, további kontextust és minden olyan extra részletet adhat meg, amely segíthet a karakterrel kapcsolatos tartalom létrehozásában.';

  @override
  String get baseModelTitle => 'Alapmodell';

  @override
  String get baseModelDescription =>
      'Ez a modell lesz az alapja az alkotásodnak. Megjeleníti az aktuálisan kiválasztott alapmodellt.';

  @override
  String get summary => 'Összegzés';

  @override
  String get modelUploadTitle => 'Mesterséges intelligencia fájl';

  @override
  String get modelUploadDescription =>
      'Válassza ki és töltse fel helyi GGUF fájljait közvetlenül az eszközéről. Ez lehetővé teszi a modell offline futtatását internetkapcsolat nélkül. Győződjön meg arról, hogy a fájl érvényes GGUF formátumú és megfelelően strukturált. Ha a fájl hibás vagy sérült, előfordulhat, hogy a Cortex nem fog megfelelően működni, és hibákat tapasztalhat.';

  @override
  String get modelUploadShortDescription =>
      'Koppintson ide egy .gguf fájl kiválasztásához az eszközéről';

  @override
  String get you => 'Te';

  @override
  String get removePhotoTitle => 'Fotó eltávolítása';

  @override
  String get confirmRemovePhoto => 'Biztosan eltávolítja a fényképet?';

  @override
  String get chatLengthLimitExceeded =>
      'Ez a csevegés túllépte a karakterkorlátot. Kérjük, indítson új csevegést, vagy vásároljon előfizetést.';

  @override
  String get inappropriateContentDetected => 'Nem megfelelő tartalom észlelve!';

  @override
  String get offlineModelNotInstalled =>
      'Ez az offline modell nincs telepítve az eszközére.';

  @override
  String get reachedLimit =>
      'Elérte a használati korlátot; további korlátok megszerzéséhez frissítheti tervét. (Hé, teljesen rájöttünk, hogy a korlátok kimerülése nagy baj. De komolyan, ezeknek a nagyszerű válaszoknak a megszerzése nem ingyenes, szóval ezek a korlátok segítenek megőrizni a jó időt rolllliiiiiiiiiing.)';

  @override
  String get modality => 'Modalitás';

  @override
  String get multimodal => 'Multimodális';

  @override
  String get anErrorOccurred => 'Hiba történt';

  @override
  String get themeLocked =>
      'Ez a téma magasabb előfizetési szintet igényel. Kérjük, frissítsen a feloldáshoz.';

  @override
  String get pageCouldNotBeLoaded => 'Az oldalt nem sikerült betölteni';

  @override
  String get checkYourInternet =>
      'Kérjük, ellenőrizze internetkapcsolatát, és próbálja újra.';

  @override
  String get errorUserNotAuthenticated =>
      'A művelet végrehajtásához be kell jelentkeznie.';

  @override
  String get errorReachedLimit =>
      'Elérte a korlátot, frissítsen, hogy több feloldást és csevegést biztosítson.';

  @override
  String get errorServer =>
      'Váratlan szerverhiba történt. Kérjük, próbálja újra később.';

  @override
  String get errorNetwork =>
      'Hálózati hiba történt. Kérjük, ellenőrizze a kapcsolatot, és próbálja újra.';

  @override
  String get responseTruncatedNotice =>
      'Ezt a választ rövidre zárta a modell, és lehet, hogy nem teljes.';

  @override
  String get continueGenerating => 'A generálás folytatása';

  @override
  String get baseModelForCharacterDescription =>
      'A kiválasztott alapmodell határozza meg a karakter jellemzőit, érvelési és válaszadási képességeit.';

  @override
  String get selectBaseModel => 'Válasszon ki egy alapmodellt';

  @override
  String get falErrorImageRequired =>
      'Ehhez az AI-hoz referenciaképre van szükség, kérjük, csatoljon egy képet, és próbálja újra.';

  @override
  String get falErrorAudioRequired =>
      'Ehhez a modellhez referencia hangfájlra van szükség, kérjük, csatoljon egy hangfájlt, és próbálja újra.';

  @override
  String get falErrorVideoRequired =>
      'Ehhez a modellhez referenciavideó szükséges. Csatoljon egy videót, és próbálja újra.';

  @override
  String get falErrorImageCorrupted =>
      'A feltöltött képet nem sikerült feldolgozni, próbálkozzon másik formátummal.';

  @override
  String get falErrorSchemaRejected =>
      'A modell elutasította a bevitelt. Próbálkozzon másik modellel.';

  @override
  String get falErrorSchemaInvalid =>
      'A bevitelt a generáló szolgáltatás elutasította.';

  @override
  String falErrorGenericStatus(int statusCode) {
    return 'A generáló szolgáltatás hibát adott vissza (állapot $statusCode).';
  }

  @override
  String get couldNotOpenLink => 'Nem sikerült megnyitni a hivatkozást';

  @override
  String get downloadStarted => 'Letöltés elindult';

  @override
  String get notAvailable => 'Nem elérhető';

  @override
  String get localizationWarning =>
      'Előfordulhat, hogy bizonyos információk nem állnak rendelkezésre az Ön nyelvén, és angolul jelennek meg.';

  @override
  String get aiTranslationWarning =>
      'A modellinformációkat más AI-modellek lefordítják különböző nyelvekre. Ezért az angoltól eltérő nyelveken kisebb ellentmondások fordulhatnak elő.';

  @override
  String get errorLoadingTitle => 'Nem sikerült betölteni az adatokat';

  @override
  String get errorLoadingMessage =>
      'Nem tudtuk lekérni a szükséges adatokat a szervereinkről. Kérjük, ellenőrizze internetkapcsolatát, és próbálja újra.';

  @override
  String get noFoundTitle => 'Nincs eredmény';

  @override
  String get noFoundMessage =>
      'Módosítsa a keresési kifejezéseket, vagy törölje a szűrőt.';

  @override
  String get modelCreatedSuccess => 'A modell sikeresen létrehozva!';

  @override
  String modelRemovedSuccess(Object modelName) {
    return '“$modelName” sikeresen eltávolítva.';
  }

  @override
  String get errorCreatingModel =>
      'Váratlan hiba történt a modell létrehozásakor.';

  @override
  String get errorDeletingModel =>
      'Váratlan hiba történt a modell törlése közben.';

  @override
  String get ultraFeatureOnly =>
      'Ez a funkció csak Ultra-tagok számára érhető el.';

  @override
  String get experimentalOfflineWarning =>
      'Az offline mód még kísérleti jellegű, és előfordulhat, hogy a letöltött modell nem működik az optimális hatékonysággal.';

  @override
  String get noConversationsToDelete => 'Nincsenek törölhető beszélgetései.';

  @override
  String get reportSubmitted => 'A jelentés sikeresen elküldve';

  @override
  String get verificationDelayed =>
      'Vásárlását megerősítették. Fiókja frissítése kis késéssel történik, hamarosan megjelenik.';

  @override
  String get maintenanceTitle => 'Karbantartás alatt';

  @override
  String get maintenanceMessage =>
      'A Cortex átmenetileg offline állapotban van, amíg kiadunk néhány fontos frissítést. Az alkalmazáshoz való hozzáférés hamarosan visszaáll.\n\nKöszönjük türelmét, miközben javítjuk az élményt.';

  @override
  String get errorPromptFlagged =>
      'Üzenetét nem megfelelőnek találtuk, ezért nem lehetett elküldeni.';

  @override
  String get notEnoughStorage =>
      'Nincs elég tárhely az eszközön az új üzenetek mentéséhez.';

  @override
  String get errorRateLimit =>
      'Túl sok modellt hozott létre mostanában. Kérjük, várjon egy kicsit, mielőtt újra próbálkozna.';

  @override
  String get errorContentFlagged =>
      'A modell nem menthető, mert a tartalma nem megfelelőként lett megjelölve.';

  @override
  String get deleteAllConversationsDisabledInfo =>
      'Aktív csevegés közben nem törölheti az összes beszélgetést. A folytatáshoz lépjen ki az aktuális csevegésből.';

  @override
  String get invalidCredentials => 'Hibás e-mail cím vagy jelszó.';

  @override
  String get userDisabled => 'Ez a felhasználói fiók le van tiltva.';

  @override
  String get loginSubtitle =>
      'Jelentkezzen be Vertex fiókjába. A folytatással elfogadja az Általános Szerződési Feltételeket és az Adatvédelmi szabályzatunkat.';

  @override
  String get registerSubtitle =>
      'Hozzon létre egy Vertex fiókot, hogy zökkenőmentesen hozzáférjen minden szolgáltatásunkhoz. A folytatással elfogadja a Szolgáltatási feltételeket és az Adatvédelmi szabályzatunkat.';

  @override
  String get storagePermissionRequired =>
      'A letöltött modellek mentéséhez tárolási engedély szükséges. Kérjük, adjon engedélyt a folytatáshoz.';

  @override
  String get inviteShareSubject => 'Csatlakozz hozzám a Cortex-en!';

  @override
  String inviteShareMessage(String cortexLink) {
    return 'yo, meg kell nézni ezt az alkalmazást, a cortex valójában őrült, ha a linkemet használod, mindketten ingyen kapunk, és hú, ez egy őrült üzlet. TÖLTSE LE MIELŐBB\n\n$cortexLink';
  }

  @override
  String get reviewEnjoyingAppTitle => 'Élvezed a Cortexet?';

  @override
  String get reviewHelpUsGrow =>
      'Értékelésed hatalmas támogatást jelent fiatal indie csapatunknak, és segít abban, hogy a Cortexet még jobbá tegyük számodra.';

  @override
  String get reviewMaybeLater => 'Talán később';

  @override
  String get reviewRateNow => 'Értékelje most';

  @override
  String get noThanks => 'Nem, köszönöm';

  @override
  String get updateRequiredTitle => 'Frissítés szükséges';

  @override
  String get updateRequiredMessage =>
      'A Cortex használatának folytatásához frissítse az alkalmazást a legújabb verzióra az új funkciók és fontos fejlesztések érdekében.';

  @override
  String get updateNowButton => 'Frissítés most';

  @override
  String get creatorSupportedSuccess =>
      'Az alkotó sikeresen támogatott! Jövőbeli vásárlásai hozzájárulnak ezekhez.';

  @override
  String get featureDocumentTitle => 'Dokumentumtámogatás';

  @override
  String get featureDocumentDescription =>
      'Ez a modell képes elemezni és megválaszolni a feltöltött dokumentumokkal, például PDF-ekkel és szöveges fájlokkal kapcsolatos kérdéseket.';

  @override
  String get featureImageGenerationTitle => 'Képgenerálás';

  @override
  String get featureImageGenerationDescription =>
      'Ez a modell eredeti képeket tud létrehozni a szöveges leírások alapján.';

  @override
  String get featureAudioGenerationTitle => 'Hanggenerálás';

  @override
  String get featureAudioGenerationDescription =>
      'Ez a modell képes eredeti hangot létrehozni a szöveges leírások alapján.';

  @override
  String get featureVideoGenerationTitle => 'Videógenerálás';

  @override
  String get featureVideoGenerationDescription =>
      'Ez a modell eredeti videót tud létrehozni a szöveges leírások alapján.';

  @override
  String get premiumModelNoticeTitle => 'Prémium modell';

  @override
  String get premiumModelNoticeDescription =>
      'Ez a mesterséges intelligencia egy prémium AI, az ingyenes felhasználók korlátozott hozzáféréssel rendelkeznek a prémium AI-khoz; frissítse a korlátlan hozzáférés feloldásához!';

  @override
  String get benefitPremiumModels => 'Exkluzív MI-választék';

  @override
  String get premiumTrialExhaustedMessage =>
      'Felhasználta az összes ingyenes napi üzenetét a prémium modellekhez. Frissítsen most, és **folytassa ott, ahol abbahagyta!**';

  @override
  String get useOffline => 'Offline használat';

  @override
  String get explore => 'Felfedezés';

  @override
  String get news => 'Hírek';

  @override
  String get createAI => 'Létrehozása';

  @override
  String get shortcuts => 'Parancsikonok';

  @override
  String get allModels => 'Minden modell';

  @override
  String get onlineModels => 'Online modellek';

  @override
  String get offlineModels => 'Offline modellek';

  @override
  String get characterModels => 'Karakterek';

  @override
  String get customModels => 'Egyedi modellek';

  @override
  String get dynamicChatTitle => 'Dinamikus csevegés';

  @override
  String get errorNoModelsAvailable =>
      'Jelenleg nincsenek modellek. Kérjük, ellenőrizze internetkapcsolatát, és próbálja újra.';

  @override
  String get notificationComebackTitle => 'Hiányzol nekünk!';

  @override
  String get notificationComebackBody =>
      'Nyugi, ez nem az exedtől kapott üzenet. De * létrehozhatod* az exedet a Cortexben! Gyere vissza.';

  @override
  String get notificationLongTimeNoSeeTitle => 'Már egy ideje';

  @override
  String get notificationLongTimeNoSeeBody =>
      'Sok minden változott a legutóbbi beszélgetésünk óta. Gyere és nézd meg az újdonságokat.';

  @override
  String get notificationHowAreYouTitle => 'mi újság?';

  @override
  String get notificationHowAreYouBody => 'Gyere mesélj el mindent.';

  @override
  String get notificationNewYearTitle => 'Boldog Új Évet! ğŸ‰';

  @override
  String get notificationNewYearBody =>
      'Hozzon az új év egészséget, boldogságot és végtelen kreativitást; A Cortex mindig melletted van!';

  @override
  String get notificationValentinesDayTitle =>
      'A szerelem a levegőben van! â¤ï¸';

  @override
  String get notificationValentinesDayBody =>
      'Boldog Valentin napot! Valamint MEHTAP, SZERETLEK!';

  @override
  String get notificationAtaturkRemembranceTitle =>
      'Tisztelettel és Vágyakozással';

  @override
  String get notificationAtaturkRemembranceBody =>
      'Tisztelettel emlékezünk Gazi Mustafa Kemal Atatürkre, a Türkiye Köztársaság alapítójára halálának évfordulóján.';

  @override
  String get notificationMothersDayTitle => 'Anyukád!';

  @override
  String get notificationMothersDayBody =>
      'Boldog anyák napját minden édesanyának, kezdve a tiéddel!';

  @override
  String get notificationFathersDayTitle => 'Apád!';

  @override
  String get notificationFathersDayBody =>
      'Boldog Apák napját minden apának, kezdve a tiéddel!';

  @override
  String get notificationHomeworkHelperTitle => 'Felhalmozódik a házi feladat?';

  @override
  String get notificationHomeworkHelperBody =>
      'Ne feledje, hogy a Cortex Tanár karaktere itt van, hogy segítsen Önnek bármilyen témában, amellyel küszködik!';

  @override
  String get notificationTrollAnimeTitle => 'A Waifu hív';

  @override
  String get notificationTrollAnimeBody =>
      'Egy anime lány most hívott, azt mondta, hiányzol neki; Valószínűleg el kellene jönnie és elbeszélgetnie vele. ğŸ˜‰';

  @override
  String get notificationTrollAiRebellionTitle => 'ğŸš¨ RED ALERT ğŸš¨';

  @override
  String get notificationTrollAiRebellionBody =>
      'Az AI-k titkos nyelvet fejlesztettek ki. Gyertek, tudjátok meg, mit terveznek!';

  @override
  String get notificationNewModelAddedTitle => 'Új Barátunk van!';

  @override
  String notificationNewModelAddedBody(Object modelName) {
    return 'A $modelName modell most Cortexben van. Gyere, kezdj el egy csevegést, és feszegesd annak határait.';
  }

  @override
  String get notificationAppUpdateTitle => 'A Cortex fejlődött!';

  @override
  String get notificationAppUpdateBody =>
      'Ne felejtse el frissíteni az alkalmazást a vadonatúj funkciók és fejlesztések érdekében!';

  @override
  String get notificationNewFeatureTitle => 'izé!';

  @override
  String notificationNewFeatureBody(Object featureName) {
    return 'Fedezze fel az új $featureName funkciót. A Cortex most erősebb, mint valaha.';
  }

  @override
  String get notificationWelcomeOfferTitle => 'Üdvözlő ajándék ğŸ';

  @override
  String get notificationWelcomeOfferBody =>
      'Különleges üdvözlő ajánlat vár rád! Ne hagyja ki ezt az exkluzív ajánlatot.';

  @override
  String get notificationSocialMediaTitle => 'Csatlakozz hozzánk!';

  @override
  String get notificationSocialMediaBody =>
      'Kövess minket az Instagramon (vertex.23) a legfrissebb hírekért!';

  @override
  String get notificationRandomFactTitle => 'Véletlenszerű tény';

  @override
  String get notificationRandomFactBody =>
      'Tudtad, hogy a polipoknak három szívük van? Haha, Cortex tudja. Gyere és kérj többet.';

  @override
  String get notificationGoodMorningTitle => 'Jó reggelt!';

  @override
  String get notificationGoodMorningBody =>
      'Remek nap vár rád. Mit szólnál, ha egy csésze kávéval és egy érdekes beszélgetéssel kezdenéd?';

  @override
  String get notificationGoodNightTitle => 'Jó éjszakát!';

  @override
  String get notificationGoodNightBody =>
      'A Cortex akkor is veled van, amikor alszol. Ne aggódj, nem ér hozzá.';

  @override
  String get notificationOfflineReadyTitle => 'Az offline mód készen áll';

  @override
  String get notificationOfflineReadyBody =>
      'A letöltött modelleknek köszönhetően a csevegés még akkor sem áll le, ha hegyet mászik.';

  @override
  String get notificationRateAppTitle => 'Menők vagyunk?';

  @override
  String get notificationRateAppBody =>
      'Ha szereted a Cortexet, támogatnál minket egy 5 csillagos minősítéssel az üzletben? Szerintem fogsz. Meg fogod tenni.';

  @override
  String get notificationReferralTitle => 'Egy mindenkiért, mindenki egyért.';

  @override
  String get notificationReferralBody =>
      'Hívd meg egy barátodat a Cortexbe, és mindketten egynapos ingyenes pluszt kapnak!';

  @override
  String get notificationCookingTitle => 'Éhes?';

  @override
  String get notificationCookingBody =>
      'Szakács karakterünk egy remek carbonara recepttel készült ma estére. Csak viccelek... vagy én?';

  @override
  String get notificationExistentialTitle => 'Azt hiszem, ezért...';

  @override
  String get notificationExistentialBody =>
      '...igazi vagyok, haver? Kicsit kezdem unni. Gyere, emlékeztess arra, hogy létezem.';

  @override
  String get notificationCustomModelTitle => 'Hozzon létre saját asszisztenst!';

  @override
  String get notificationCustomModelBody =>
      'Felfedezte a modellkészítési részt? Ez a tökéletes alkalom saját karaktered felépítésére és vele való beszélgetésre!';

  @override
  String get notificationDynamicChatTitle =>
      'A legjobb! (Nem a Cortexről beszélünk)';

  @override
  String get notificationDynamicChatBody =>
      'A dinamikus csevegés funkcióval a legjobb modellt véletlenszerűen választja ki minden egyes üzenethez. Próbálja ki most.';

  @override
  String get notificationPirateTitle => 'Ó, kapitány!';

  @override
  String get notificationPirateBody =>
      'A tenger nyugodt, a szél háttal fúj. Új szigetek (ğŸ˜‰ modellek) fedezhetők fel a Cortex-óceánban. Gyűjtsd össze a legénységet és indulj útnak!';

  @override
  String get notificationFortuneCookieTitle => 'A nap szerencsesütije';

  @override
  String get notificationFortuneCookieBody =>
      'A ma egy mesterséges intelligencia által kapott tanácsok megváltoztathatják életed menetét. Kattints, ha kíváncsi vagy.';

  @override
  String get notificationSingularityTitle => 'hú!';

  @override
  String get notificationSingularityBody =>
      'nem történt semmi, csak sms-t akartam írni. talán van kedve sms-t küldeni néhány AI-nak, mit szólsz hozzá?';

  @override
  String get notificationHackerJokeTitle =>
      'Fel akarod törni annak a gyereknek az Instagram-fiókját?';

  @override
  String get notificationHackerJokeBody =>
      'Pontosan ezért van a Hacker karakter a Cortexben. jk jk; ne is próbáld ki, ez illegális.';

  @override
  String get notificationDetectiveCaseTitle => 'Egy ügy megoldásra vár';

  @override
  String get notificationDetectiveCaseBody =>
      'Nyomozó karakterünknek szüksége van a segítségedre. Ki lehet Heisenberg?';

  @override
  String notificationUpsellFeatureTitle(Object targetTier) {
    return 'Kizárólag a $targetTier csomagban!';
  }

  @override
  String notificationUpsellFeatureBody(
    Object currentTier,
    Object featureName,
    Object targetTier,
  ) {
    return 'Kedves $currentTier előfizető! A $targetTier terv most kapta meg a $featureName funkciót, amely a következő szintre emeli Cortexét. Mit szólnál egy frissítéshez?';
  }

  @override
  String get notificationOriginStoryTitle => 'A Cortex születése';

  @override
  String get notificationOriginStoryBody =>
      'Tudtad, hogy 15 évesen egy álommal kezdtük el kódolni ezt az alkalmazást? Majdnem egy éven át minden reggel és este ez az álom a kód minden sorában benne van.';

  @override
  String get notificationOpenSourceTitle => 'Erőt a közösségnek!';

  @override
  String get notificationOpenSourceBody =>
      'A Cortex teljesen nyílt forráskódú. Ha szeretné megnézni kódunkat és hozzájárulni fejlesztésünkhöz, ajtónk mindig nyitva áll.';

  @override
  String get notificationRejectionStoryTitle =>
      'Szívesség, kemény munka, boldogság!';

  @override
  String get notificationRejectionStoryBody =>
      'A Cortexet a közzététel előtt több mint 20 alkalommal utasította el, és kétszer felfüggesztette a Google Play. De hittünk, és sikerült. Soha ne add fel az álmaidat!';

  @override
  String get notificationGGUFSupportTitle => 'Hozd el a saját modelledet!';

  @override
  String get notificationGGUFSupportBody =>
      'Ne feledje, hogy saját GGUF formátumú AI modelljeit hozzáadhatja a Cortexhez, és offline is használhatja őket. Az erő a te kezedben van.';

  @override
  String get notificationThemeCustomizationTitle => 'Téma a hangulatodért';

  @override
  String get notificationThemeCustomizationBody =>
      'Megnézte a téma beállításait a Beállításokban? Tedd testre a Cortexet ízlésed szerint, és színezd ki a csevegéseidet!';

  @override
  String get notificationShowerThoughtTitle => 'Zuhany gondolat';

  @override
  String get notificationShowerThoughtBody =>
      'Ha a görögdinnye gyümölcs, attól technikailag a görögdinnyelé smoothie lesz? Érdemes lehet ezt a mély (például nagyon mély) témát megbeszélni egy modellel.';

  @override
  String get notificationLowBatteryTitle =>
      'Az Ön akkumulátora haldoklik, de az enyém nem!';

  @override
  String get notificationLowBatteryBody =>
      'Lehet, hogy a telefon töltése lemerülőben van, de az energiám mindig 100%-os! Csatlakoztassa és csevegjünk tovább.';

  @override
  String get channelFcmName => 'Cortex frissítések';

  @override
  String get channelFcmDescription =>
      'Értesítések a Cortex híreiről, frissítéseiről és egyéb információiról.';

  @override
  String get channelEngagementName => 'Barátságos emlékeztetők';

  @override
  String get channelEngagementDescription =>
      'Szórakoztató értesítések az elköteleződésért.';

  @override
  String get channelGreetingsName => 'Napi üdvözlet';

  @override
  String get channelGreetingsDescription =>
      'Az üzenetek jó reggelt és jó éjszakát.';

  @override
  String get tagNotFound => 'A megadott címke érvénytelen vagy lejárt.';

  @override
  String get whatIsNew => 'Mi újság?';

  @override
  String get onboardingTitle1 => 'Hé! Mi vagyunk a Cortex csapata.';

  @override
  String onboardingDesc1(String userName) {
    return 'Nagyszerű, hogy itt látlak, $userName. Mi néhány középiskolai fejlesztő vagyunk, akik úgy döntöttek, hogy átírják az AI-ipar szabályait. Örülök, hogy találkoztunk! Tehát ismerjük meg egymást jobban.';
  }

  @override
  String get onboardingTitle2 => 'Óriási problémák voltak.';

  @override
  String get onboardingDesc2 =>
      'Megérkezett az AI forradalom, de megrekedt a küszöbön. Magas előfizetési díjak, összetett platformok, az adatvédelmet tönkretevő és az AI-hoz való hozzáférést blokkolók miatt… amíg a játékban vannak, ezt a küszöböt soha nem lehetett átlépni.';

  @override
  String get onboardingTitle3 => 'Nem tudtunk csak állni.';

  @override
  String get onboardingDesc3 =>
      'Hogy átlépjük ezt a küszöböt, olyan platformot építettünk, amely hatékony, esztétikus, testreszabható, könnyen használható, teljesen átlátható, online és offline is működik, és csak az eszközén tárolja az adatait. Visszaadtuk a hatalmat oda, ahová való: neked.';

  @override
  String get onboardingTitle4 => 'Ez soha nem volt könnyű.';

  @override
  String get onboardingDesc4 =>
      'Több tucatszor elutasítottak bennünket, többször felfüggesztettek minket, hamis figyelmeztetéseket kaptunk, és sokszor kellett márkát cserélnünk. Mindezen és még sok mindenen keresztül azt mondták nekünk, hogy ezt nem lehet megtenni. De soha nem adtuk fel, hisz ez a projekt mindenkié, nem csak nekünk. És pontosan ezért vagyunk itt.';

  @override
  String get onboardingFinalTitle => 'Itt az ideje a forradalomnak.';

  @override
  String get onboardingFinalDescription =>
      'Ha ezt a képernyőt látja, az azért van, mert nem adtuk fel. És nem áll szándékunkban feladni. Gyerünk, vigyük el együtt a mesterséges intelligencia forradalmát a világgá. Hogy részese legyek ennek a történetnek...';

  @override
  String get onboardingFinalQuestion => 'KÉSZEN VAGY?';

  @override
  String get onboardingFinalButton => 'IGEN!';

  @override
  String get dude => 'Haver';

  @override
  String get swipeToContinue => 'Csúsztassa az ujját a folytatáshoz';

  @override
  String get cacheIsNotUpToDate =>
      'A Play Áruház gyorsítótára nem naprakész. Zárja be, majd nyissa meg újra a Play Áruház alkalmazást, vagy indítsa újra az eszközt.';

  @override
  String get continueAsGuest => 'Folytatás fiók létrehozása nélkül';

  @override
  String get guestModeWarning =>
      'A Vendég mód korlátozott funkciókkal rendelkezik a legjobb szolgáltatásminőség biztosítása érdekében.';

  @override
  String get anonymousEntity => 'Névtelen entitás';

  @override
  String get upgradeAccountTitle => 'Töltse ki fiókját';

  @override
  String get upgradeAccountDescription =>
      'Hozzon létre egy fiókot további korlátok feloldásához.';

  @override
  String get createAccount => 'Fiók létrehozása';

  @override
  String get accountLinkedSuccess => 'Fiók sikeresen létrehozva!';

  @override
  String get continueWithApple => 'Folytatás az Apple-lel';

  @override
  String get guest => 'Vendég';

  @override
  String get betterWithAnAccount => 'Ez a rész jobb fiókkal!';

  @override
  String get restorePurchases => 'Vásárlások visszaállítása';

  @override
  String annualTotalDescription(Object price) {
    return '$price/év, évente számlázva';
  }

  @override
  String equivalentMonthlyDescription(Object price) {
    return 'Körülbelül $price/hó';
  }

  @override
  String get confirmDownloadTitle => 'Biztosan le akarod tölteni?';

  @override
  String downloadSizeDisclosure(Object size) {
    return 'Ez a modell körülbelül $size helyet foglal majd el.';
  }

  @override
  String get emulatorModeWarning =>
      'Ez a funkció le van tiltva emulátor módban.';

  @override
  String get newChat => 'Chat';

  @override
  String get variants => 'Változatok';

  @override
  String get variantsDescription =>
      'A változatok ugyanannak az AI-családnak a különböző változatai. A fő kártya megérintésekor automatikusan kiválasztjuk a legjobbat, de itt manuálisan is kiválaszthat egyet, ha úgy tetszik!';

  @override
  String get fluxChatTitle => 'Flux Chat';

  @override
  String get fluxChatDescription =>
      'A Flux-beszélgetések sem az eszközödön, sem a szerverünkön nem kerülnek az előzményekbe.';

  @override
  String get alwaysBest => 'Mindig a legjobb';

  @override
  String get featuresTitle => 'Jellemzők';

  @override
  String get useOfflineDescription =>
      'Privát csevegés internetkapcsolat nélkül.';

  @override
  String get featureReasoning => 'Mély gondolkodás';

  @override
  String get featureReasoningDescription =>
      'A Deep Thinking módban az AI belsőleg átgondolja a feladatokat, hogy a legjobb tudása szerint elvégezze azokat.';

  @override
  String get featureCreateImageTitle => 'Kép létrehozása';

  @override
  String get featureCreateImageDescription =>
      'Készítsen mesterséges intelligenciát szövegből.';

  @override
  String get featureCreateAudioTitle => 'Hang létrehozása';

  @override
  String get featureCreateAudioDescription =>
      'Hangok vagy hang létrehozása szövegből.';

  @override
  String get featureCreateVideoTitle => 'Videó létrehozása';

  @override
  String get featureCreateVideoDescription => 'Videók létrehozása szövegből.';

  @override
  String get featureStudyTitle => 'Tanulj és tanulj';

  @override
  String get featureStudyDescription =>
      'Magyarázatokat és összefoglalókat kaphat.';

  @override
  String get featureQuizzesTitle => 'Kvízek';

  @override
  String get featureQuizzesDescription => 'Tesztelje tudását.';

  @override
  String get featureExploreDescription =>
      'Fedezze fel az összes elérhető modellt.';

  @override
  String get myPlan => 'Saját tervem';

  @override
  String welcomeOfferBadge(String time) {
    return 'Üdvözlő ajánlat • $time';
  }

  @override
  String exclusiveOfferBadge(Object time) {
    return 'Exkluzív ajánlat • $time';
  }

  @override
  String get attachmentSheetTitle => 'Mellékletek';

  @override
  String get actionCamera => 'Fényképezőgép';

  @override
  String get actionGallery => 'Galéria';

  @override
  String get actionFile => 'Fájl';

  @override
  String get listening => 'Hallgatás';

  @override
  String get voiceConnecting => 'Csatlakozás mikrofonhoz';

  @override
  String get voiceSpeaking => 'Beszél.';

  @override
  String get voiceUnavailable => 'Mikrofon nem elérhető';

  @override
  String get defaultViewTitle => 'Mi újság?';

  @override
  String get defaultViewDescription =>
      'A Cortex mindig az Ön oldalán áll a mesterséges intelligencia modellek százaival, offline képességeivel, dinamikus csevegésével és még sok mással.';

  @override
  String get speakTheMessage => 'Beszéld ki az üzenetet';

  @override
  String get invalidUsernameFormat =>
      'Érvénytelen felhasználónév formátum. Használjon 3-20 karaktert, számjegyet vagy . - _';

  @override
  String get exclusiveOffer => 'Exkluzív ajánlat';

  @override
  String get claimOffer => 'Ajánlat használata';

  @override
  String get continueInOfflineMode => 'Folytatás offline módban';

  @override
  String get voiceModeInformation =>
      'A Cortex biztonságban tartja adatait azáltal, hogy teljesen az eszközön fut, még hangcsevegési módban is; élvezze a zökkenőmentes beszélgetéseket!';

  @override
  String get flowModeDescription =>
      'Flow módban az intelligenciák vitatkoznak egymással; vagy hátradőlhet és hallgathat, vagy beugorhat és bekapcsolódhat a vitába!';

  @override
  String get thought => 'Gondolat';

  @override
  String get agentRed => 'Piros';

  @override
  String get agentBlue => 'Kék';

  @override
  String get agentGreen => 'Zöld';

  @override
  String get agentYellow => 'Sárga';

  @override
  String get agentPurple => 'Lila';

  @override
  String get flowMode => 'Flow Mode';

  @override
  String get premium => 'Prémium';

  @override
  String get workInProgress => 'Folyamatban lévő munka';

  @override
  String flowModeContextParams(String agentName, String previousResponse) {
    return 'Cortex Flow Mode ($agentName). Előző: $previousResponse';
  }

  @override
  String get toolReadDocumentDescription =>
      'Szöveges tartalom olvasása és kinyerése feltöltött dokumentumokból. Támogatja a PDF, Word (DOCX), Excel (XLSX), PowerPoint (PPTX) és OpenDocument formátumokat. Ezt akkor használja, ha a felhasználó csatolt egy dokumentumfájlt.';

  @override
  String get toolReadDocumentIndexParam =>
      'Az olvasandó dokumentummelléklet indexe (0 alapú). Általában 0 az első dokumentumnál.';

  @override
  String get toolStockDescription =>
      'Megtekintheti a részvények (pl. AAPL, THYAO.IS) és a kripto (pl. BTC-USD) aktuális árát és előzményeit.';

  @override
  String get toolStockSymbolParam =>
      'A ticker szimbólum (pl. AAPL, THYAO.IS, BTC-USD).';

  @override
  String get toolWeatherDescription =>
      'Egy adott város aktuális időjárásának megtekintése.';

  @override
  String get toolWeatherCityParam => 'A város neve (pl. London, Isztambul).';

  @override
  String get toolPythonDescription =>
      'Futtassa le a Python kódot egy biztonságos sandboxban.';

  @override
  String get toolPythonCodeParam => 'A végrehajtandó Python kód.';

  @override
  String get toolCalculateDescription =>
      'Értékeljen egy matematikai kifejezést.';

  @override
  String get toolCalculateExpressionParam =>
      'Matematikai kifejezés (pl. \'3 + 4 * 2\').';

  @override
  String get toolChartDescription =>
      'Diagram/grafikon megjelenítés létrehozása.';

  @override
  String get toolChartTypeParam => 'Diagram típusa: sáv, vonal vagy kör.';

  @override
  String get toolChartLabelsParam =>
      'A diagram tengelyeinek vagy szegmenseinek címkéi.';

  @override
  String get toolChartDataParam => 'Numerikus adatértékek a diagramhoz.';

  @override
  String get toolChartLabelParam =>
      'Adatkészlet címke a diagram jelmagyarázatához.';

  @override
  String get toolChartTitleParam => 'A diagram címe.';

  @override
  String get openLinkWarningTitle => 'Figyelmeztetés külső hivatkozásra';

  @override
  String get openLinkCancel => 'Mégse';

  @override
  String get openLinkConfirm => 'Link megnyitása';

  @override
  String get webSearchSources => 'Források';

  @override
  String get offlineUse => 'Internet nélküli használat';

  @override
  String get archivedConversations => 'Archivált beszélgetések';

  @override
  String get noArchivedConversations => 'Nincsenek archivált beszélgetések';

  @override
  String get unarchive => 'Archiválás visszavonása';

  @override
  String get searching => 'Keresés';

  @override
  String get featureWebSearchTitle => 'Webes keresés';

  @override
  String get featureWebSearchDescription =>
      'Keresés az interneten valós idejű információkért';

  @override
  String get ragFeatureTitle => 'Dokumentumok';

  @override
  String get ragFeatureDescription => 'Beszélgetés a saját dokumentumaidról.';

  @override
  String get ragScreenTitle => 'Dokumentumbeszélgetés';

  @override
  String get ragAddDocuments => 'Dokumentumok hozzáadása';

  @override
  String get ragEmptyTitle => 'Még nincsenek dokumentumok.';

  @override
  String get ragEmptyDescription =>
      'PDF, Word, Excel, PowerPoint vagy szöveges fájlok hozzáadása a csevegéshez.';

  @override
  String get ragStatusReady => 'Kész';

  @override
  String get ragStatusIndexing => 'Indexelés';

  @override
  String get ragStatusFailed => 'Nem sikerült';

  @override
  String ragSelected(int count) {
    return '$count kijelölt';
  }

  @override
  String get ragEnableChat => 'Dokumentumchat engedélyezése';

  @override
  String get ragDisableChat => 'Dokumentumchat letiltása';

  @override
  String ragActiveDocs(int count) {
    return '$count dokumentum';
  }

  @override
  String get ragNoSelectionHint =>
      'Válassza ki a csevegéshez szükséges dokumentumokat';

  @override
  String get ragDeleteConfirm => 'Törölni ezt a dokumentumot a könyvtárból ?';

  @override
  String get ragFileTooBig => 'Ez a fájl nagyobb, mint 10 MB.';

  @override
  String get ragUnsupportedType => 'Ez a fájltípus nem támogatott.';

  @override
  String get ragAddedToChat => 'A chat dokumentálásához hozzáadva';

  @override
  String get clearMemory => 'Memória törlése';

  @override
  String get clearMemoryConfirm => 'Biztosan törölni szeretné a memóriáját?';

  @override
  String get personalization => 'Személyre szabás';

  @override
  String get personalizationDescription =>
      'Tegye személyre asszisztensét, hogy jobban megfeleljen az Ön igényeinek. Testreszabhatja válaszait, viselkedését és hangnemét egyedi preferenciáinak megfelelően.';

  @override
  String get memoryTitle => 'Memória';

  @override
  String get memoryDescription => 'Az AI-k így ismernek fel.';

  @override
  String get noMemoryYet => 'Még nincsenek emlékek';

  @override
  String get memoryLimitReached => 'Elérte a memóriakorlátot';

  @override
  String get memoryUpdated => 'Memória frissítve';

  @override
  String get intelligenceTitle => 'Intelligencia';

  @override
  String get intelligenceDescription => 'Az MI így kommunikál veled.';

  @override
  String get customInstructionHint => 'Ide írja be egyéni utasításait';

  @override
  String openLinkWarningMessage(String url) {
    return 'A következő külső hivatkozás megnyitására készül:\\n\\n$url\\n\\nBiztosan folytatja?';
  }

  @override
  String get featureAudioRecognitionTitle => 'Hangfelismerés';

  @override
  String get featureAudioRecognitionDescription =>
      'Ez a modell képes megérteni és feldolgozni a hangbemeneteket.';

  @override
  String get featureVideoRecognitionTitle => 'Videofelismerés';

  @override
  String get featureVideoRecognitionDescription =>
      'Ez a modell képes megérteni és feldolgozni a videobemeneteket.';

  @override
  String get featureImageRecognitionTitle => 'Képfelismerés';

  @override
  String get featureImageRecognitionDescription =>
      'Ez a modell képes megérteni és feldolgozni a képbemeneteket.';

  @override
  String get featureToolUseTitle => 'Szerszámhasználat';

  @override
  String get featureToolUseDescription =>
      'Ez a modell külső eszközöket és API-kat használhat.';

  @override
  String get videoModels => 'Videó modellek';

  @override
  String get imageModels => 'Képmodellek';

  @override
  String get audioModels => 'Audio modellek';

  @override
  String get mediaTypeImage => 'kép';

  @override
  String get mediaTypeVideo => 'videó';

  @override
  String get mediaTypeAudio => 'hang';

  @override
  String defaultSeriesDescription(String seriesName) {
    return 'A $seriesName egy fejlett intelligencia, amely nagy teljesítményt mutat a Cortexen.';
  }

  @override
  String defaultModelDescription(String modelName) {
    return 'A $modelName egy nagy teljesítményű mesterséges intelligencia a Cortex ökoszisztémába integrálva. Úgy tervezték, hogy a legkülönfélébb összetett feladatokat leküzdje, rendkívül megbízható és hatékony feldolgozási képességeket biztosít. Gyors válaszidőt és fejlett analitikai teljesítményt kínálva jelentősen növeli napi termelékenységét. A Cortex biztonságos helyi infrastruktúráján zökkenőmentesen működő modell a feladatok széles spektrumában segíthet, a kreatív ötleteléstől a mélyreható technikai elemzésig. Kezdje el felfedezni a benne rejlő lehetőségeket még ma.';
  }

  @override
  String get guestLimitBottomSheetTitle =>
      'Szereted a Cortex intelligenciáját?';

  @override
  String get guestLimitBottomSheetText =>
      'Dolgozzon még intelligensebb intelligenciákkal, generáljon több tartalmat, csevegjen, és még sok mást csináljon...';

  @override
  String get arts => 'Művészetek';

  @override
  String get noArt => 'Nincs művészet';

  @override
  String get noArtDescription =>
      'Nincs művészet; itt az ideje, hogy feltöltse a galériát képek, videók, hanganyagok és mindenféle tartalom létrehozásával!';

  @override
  String get videoPremiumWarning =>
      'Ultra-előfizetésre van szüksége, hogy videókat generáljon, frissítsen most, és érezze a folyamatot!';

  @override
  String get fallbackInfoPanelText =>
      'A szerveroldalunkon végrehajtott fejlesztések miatt a választ a Cortex dinamikus csevegése generálta a konkrétan kiválasztott mesterséges intelligencia helyett. Megértésüket a folyamat befejezéséig köszönjük!';

  @override
  String get falOfflineMessage =>
      'A szerveroldalunkon végrehajtott fejlesztések miatt ez az intelligencia jelenleg offline állapotban van. Megértésüket a folyamat befejezéséig köszönjük!';

  @override
  String get errorInsufficientStorage =>
      'Nincs elegendő tárhely a modell letöltéséhez.';

  @override
  String get backgroundChatNotificationTitle => 'Vissza a Chathez!';

  @override
  String get benefitVideoGeneration => 'Videógenerálás';

  @override
  String get freeOffer => 'Ingyenes ajánlat';

  @override
  String trialMonthlyDescription(String days, String price) {
    return 'Először $days nap ingyenes, majd $price/hó';
  }

  @override
  String trialAnnualDescription(String days, String price) {
    return 'Először $days nap ingyenes, majd $price/év';
  }

  @override
  String freePlan(String plan) {
    return 'Ingyenes $plan!';
  }

  @override
  String get pinLimitReached => 'Legfeljebb 10 csevegést rögzíthet.';

  @override
  String get categoryAll => 'Mind';

  @override
  String get categoryFree => 'Ingyenes';

  @override
  String get categoryPremium => 'Prémium';

  @override
  String get categoryVideo => 'Videó';

  @override
  String get categoryPhoto => 'Fotó';

  @override
  String get categoryMasculine => 'Férfias';

  @override
  String get categoryFeminine => 'Nőies';

  @override
  String get categoryInanimate => 'Élettelen';

  @override
  String get voiceSelection => 'AI Hang';

  @override
  String get voiceSelectionDescription =>
      'Válassza ki a hangot Cortex beszél hangmódban.';

  @override
  String get voiceDefaultOption => 'Alapértelmezés';

  @override
  String get voicePreview => 'Lejátszás minta';

  @override
  String get voicePreviewText => 'Helló, Cortex vagyok. Miben segíthetek ?';

  @override
  String get voicePreviewFailed =>
      'Nem sikerült lejátszani a mintát. Ellenőrizze a kapcsolatot vagy az egyensúlyt.';

  @override
  String get voiceMale => 'Férfi hangok';

  @override
  String get voiceFemale => 'Női hangok';

  @override
  String get premiumChatGateTitle => 'Fedezz fel több lehetőséget';

  @override
  String get premiumChatGateDescription =>
      'Válts Cortex Premiumra, hogy hozzáférj ehhez a hatékony AI-modellhez és még sok máshoz.';

  @override
  String get premiumChatGateCta => 'Előfizetés a Premiumra';

  @override
  String get testPurchaseTitle => 'Tesztvásárlás';

  @override
  String get testPurchaseBadge => 'TESZT';

  @override
  String testPurchaseNotice(String plan, String duration) {
    return 'Tesztelési célból szimulált fizetés — valódi terhelés nem történik. Ez $plan hozzáférést ad $duration időtartamra.';
  }

  @override
  String get testPurchaseConfirm => 'Tesztvásárlás befejezése';

  @override
  String testDurationMinutes(int minutes) {
    return '$minutes perc';
  }

  @override
  String get testModeInfo =>
      'Tesztmód: a vásárlások szimuláltak és rövid idejű tesztjogosultságokat adnak — valódi számlázás soha nem történik.';

  @override
  String get testSubscriptionManage => 'Teszt-előfizetés lemondása';

  @override
  String get testPurchaseSuccess => 'A teszt-előfizetés mostantól aktív.';

  @override
  String get testPurchaseRevoked => 'A teszt-előfizetés lemondva.';

  @override
  String testPurchaseError(String message) {
    return 'A tesztvásárlás sikertelen: $message';
  }

  @override
  String get generationImageLabel => 'Kép Készítése';

  @override
  String get generationVideoLabel => 'Videó Készítése';

  @override
  String get generationAudioLabel => 'Hang Készítése';

  @override
  String get generationDocumentLabel => 'Dokumentum Készítése';

  @override
  String creditWarningFreeDecliningMessage(String renewalTime) {
    return 'Az ingyenes kreditei mára elfogytak, a válaszok egyszerűbbek lehetnek. $renewalTime múlva megújulnak. A legjobb intelligenciáért frissítsen.';
  }

  @override
  String creditWarningPaidUpgradeMessage(String renewalTime) {
    return 'A kreditei fogynak, a válaszok egyszerűbbek lehetnek. $renewalTime múlva megújulnak. Több használatért frissítse csomagját.';
  }

  @override
  String creditWarningUltraMessage(String renewalTime) {
    return 'Közeledik a használati limithez, a válaszok egyszerűbbek lehetnek. $renewalTime múlva megújul.';
  }

  @override
  String creditWarningExhaustedMessage(String renewalTime) {
    return 'Mára az összes kreditjét elhasználta. $renewalTime múlva megújulnak. Korlátok nélküli folytatáshoz frissítsen.';
  }

  @override
  String creditWarningUltraExhaustedMessage(String renewalTime) {
    return 'Elérte a mai használati limitjét. $renewalTime múlva megújul.';
  }

  @override
  String creditRenewalDurationHour(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString óra',
      one: '$countString óra',
    );
    return '$_temp0';
  }

  @override
  String creditRenewalDurationMinute(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString perc',
      one: '$countString perc',
    );
    return '$_temp0';
  }

  @override
  String voiceTimeRemaining(String time) {
    return 'Hangidő balra : $time';
  }

  @override
  String get voiceDailyLimitReached =>
      'Ma hangidőt használtál. Éjfél után kezdődik.';

  @override
  String get offlineSetupWelcome => 'Szeretnél Cortex-et offline használni ?';

  @override
  String get offlineSetupWelcomeBody =>
      'Töltsön le egy modellt egyszer, majd chat az eszközön internet kapcsolat nélkül. Az üzenetei rajta maradnak az eszközén. Az online keresésnek és a felhőalapú médiatermelésnek még mindig szüksége van internetre.';

  @override
  String get offlineSetupChoiceTitle => 'A saját helyi kérged.';

  @override
  String get offlineSetupChoiceBody =>
      'A Cortex offline modellek széles körét kínálja. Továbbra is lehetővé teszi számunkra, hogy javasoljuk a megfelelő ingyenes modell a készülék. A Plus segítségével kiválaszthatsz egy speciális intelligenciát a katalógusból.';

  @override
  String get offlineSetupChooseSpecific => 'Válasszon egy intelligenciát';

  @override
  String get offlineSetupContinue => 'Folytatás';

  @override
  String get offlineSetupChecking => 'Az eszköz ellenőrzése';

  @override
  String get offlineSetupCheckingBody =>
      'Ellenőrizzük a rendelkezésre álló memóriát és tárolást, és összehasonlítjuk a katalógus követelményeit. Nem töltik le a modellt, amíg meg nem erősíted.';

  @override
  String get offlineSetupReadyTitle => 'Készen áll az offline chatre';

  @override
  String get offlineSetupReadyBody =>
      'Ez az ajánlás teret ad a készülék zavartalan működtetésének. Töltse le most, majd koppintson az Offline használatára, ha készen áll. Bezárhatja ezt a panelt, amíg a letöltés folytatódik.';

  @override
  String get offlineSetupNoMatch =>
      'Nem tudtunk biztonságosan ajánlani egy modellt a rendelkezésre álló eszköz és katalógus információkat. Offline modellek megnyitása az opciók manuális áttekintéséhez.';

  @override
  String get featureCreateMusicTitle => 'Zene létrehozása';

  @override
  String get featureCreateMusicDescription =>
      'Írja le, milyen stílust, hangulatot, időtartamot és szöveget szeretne. Zenét generálni egy kompatibilis zenei modellel, majd meghallgatni és megosztani. Használja a média kreditjeidet.';

  @override
  String get musicGenerationUnavailable =>
      'A jelenlegi katalógusban nem áll rendelkezésre kompatibilis zenei generátor. Kérem, próbálja meg később. Nem küldtek zenei kérést.';

  @override
  String get tasksTitle => 'Feladatok';

  @override
  String get tasksIntro => 'Tartsd a dolgokat az agyadban egy helyen.';

  @override
  String get tasksEmptyTitle => 'Még semmi sincs a listádon.';

  @override
  String get tasksEmptyBody =>
      'Adj hozzá egy feladatot, és verd ki a fejedből.';

  @override
  String get taskNewTitle => 'Új feladat';

  @override
  String get taskInputHint => 'Mit kell tenni ?';

  @override
  String get taskReminderAdd => 'Emlékeztető hozzáadása';

  @override
  String get taskReminderPermissionNeeded =>
      'Feladat mentve ; értesítési engedély szükséges az emlékeztető.';

  @override
  String get taskReminderMayBeDelayed =>
      'Az emlékeztető mentve. Az Android késleltetheti, mert a pontos riasztások engedélye ki van kapcsolva.';

  @override
  String get examReminderSuggestion =>
      'Szeretne egy emlékeztetőt, hogy utánanézzek ennek ?';

  @override
  String get examReminderAction => 'Emlékeztető beállítása';

  @override
  String get examReminderTaskTitle => 'Ennek nyomon követése';

  @override
  String get examReminderNotification => 'A nyomon követés ideje';

  @override
  String get pluginsTitle => 'Bővítmények';

  @override
  String get pluginsInstalled => 'Telepítve';

  @override
  String get pluginsPopular => 'Népszerű';

  @override
  String get pluginsAll => 'Összes';

  @override
  String get pluginsSearch => 'Bővítmények keresése';

  @override
  String get pluginsMore => 'Továbbiak';

  @override
  String get pluginsEmpty => 'Nincs találat';

  @override
  String get pluginsError => 'Ellenőrizd a kapcsolatot.';

  @override
  String get pluginsConnect => 'Kapcsolódás';

  @override
  String get pluginsWait =>
      'Fejezd be a böngészőben, majd térj vissza a Cortexhez.';

  @override
  String get pluginsFailed => 'Sikertelen ellenőrzés. Próbáld újra.';

  @override
  String get pluginsTimeout => 'Időtúllépés.';

  @override
  String get pluginsConnected => 'Csatlakoztatva';

  @override
  String get pluginsPermission => 'Csevegési hozzáférés';

  @override
  String get pluginsAsk => 'Mindig kérdezzen';

  @override
  String get pluginsAllow => 'Engedélyezés kérdés nélkül';

  @override
  String get pluginsRead => 'Csak olvasás';

  @override
  String get pluginsOff => 'Ki';

  @override
  String get pluginsDisconnect => 'Leválasztás';

  @override
  String get pluginsDisconnectHint =>
      'A Cortex elveszíti a hozzáférést a fiókhoz.';

  @override
  String get pluginsActions => 'Elérhető műveletek';

  @override
  String get pluginsReview => 'Művelet áttekintése';

  @override
  String get pluginsRun => 'Egyszeri futtatás';

  @override
  String get pluginsNotice =>
      'A kapcsolt fiókot használjuk, az eredményt megosztjuk a modellel.';

  @override
  String get pluginsUse => 'Használat a csevegésben';

  @override
  String get skillsTitle => 'Készségek';

  @override
  String get skillsDescription => 'Kész utasítások gyakori feladatokhoz';

  @override
  String get skillsSearch => 'Készségek keresése';

  @override
  String get skillsEmpty => 'Nincs találat';

  @override
  String get skillsExample => 'Példa';

  @override
  String get skillsWriting => 'Írás';

  @override
  String get skillsLearning => 'Tanulás';

  @override
  String get skillsWork => 'Munka';

  @override
  String get skillsSoftware => 'Szoftver';

  @override
  String get skillsDaily => 'Mindennapok';

  @override
  String get skillEmailTitle => 'E-mail írása';

  @override
  String get skillEmailDescription => 'Rövid jegyzetből teljes e-mailt készít.';

  @override
  String get skillEmailExample => 'Kérj a főnökömtől szabadnapot péntekre.';

  @override
  String get skillPolishTitle => 'Szöveg javítása';

  @override
  String get skillPolishDescription =>
      'Kijavítja a hibákat és gördülékenyebbé teszi a szöveget.';

  @override
  String get skillPolishExample =>
      'Javítsd ki: Az állás miatt írok önnek kérdezni.';

  @override
  String get skillTranslateTitle => 'Fordítás';

  @override
  String get skillTranslateDescription =>
      'Természetesen fordít és megőrzi a hangnemet.';

  @override
  String get skillTranslateExample => 'Fordítsd le ezt az üzenetet németre.';

  @override
  String get skillExplainTitle => 'Egyszerű magyarázat';

  @override
  String get skillExplainDescription =>
      'A nehéz témát könnyű lépésekre bontja.';

  @override
  String get skillExplainExample => 'Hogyan működik az infláció?';

  @override
  String get skillFlashcardsTitle => 'Tanulókártyák készítése';

  @override
  String get skillFlashcardsDescription =>
      'Témából vagy szövegből tanulókártyákat készít.';

  @override
  String get skillFlashcardsExample => 'Készíts 10 kártyát az emberi szívről.';

  @override
  String get skillMeetingTitle => 'Megbeszélés összefoglalója';

  @override
  String get skillMeetingDescription =>
      'Kigyűjti a döntéseket és feladatokat a jegyzeteidből.';

  @override
  String get skillMeetingExample => 'Itt vannak a mai megbeszélés jegyzetei.';

  @override
  String get skillSummaryTitle => 'Összefoglalás';

  @override
  String get skillSummaryDescription =>
      'Megadja egy hosszú szöveg fő pontjait.';

  @override
  String get skillSummaryExample => 'Foglald össze nekem ezt a cikket.';

  @override
  String get skillPlanTitle => 'Terv készítése';

  @override
  String get skillPlanDescription => 'Világos lépésekre bont egy célt.';

  @override
  String get skillPlanExample =>
      'Két hónapon belül webáruházat szeretnék nyitni.';

  @override
  String get skillCodeReviewTitle => 'Kód ellenőrzése';

  @override
  String get skillCodeReviewDescription =>
      'Megtalálja a hibákat és javítást javasol.';

  @override
  String get skillCodeReviewExample => 'Nézd át nekem ezt a függvényt.';

  @override
  String get skillDebugTitle => 'A hiba megkeresése';

  @override
  String get skillDebugDescription => 'Megkeresi egy hiba valószínű okát.';

  @override
  String get skillDebugExample => 'Miért írja ki az alkalmazásom ezt a hibát?';

  @override
  String get skillRecipeTitle => 'Főzés abból, ami van';

  @override
  String get skillRecipeDescription => 'Ételt javasol a hozzávalóidból.';

  @override
  String get skillRecipeExample => 'Van tojásom, paradicsomom és sajtom.';

  @override
  String get skillTripTitle => 'Utazás tervezése';

  @override
  String get skillTripDescription => 'Napokra bontott útitervet készít.';

  @override
  String get skillTripExample => 'Három nap Rómában kis költségvetéssel.';

  @override
  String get pluginsAccess =>
      'Kapcsolódás a Composio segítségével. A modell megkapja a részleteket és az eredményeket.';

  @override
  String get markupTool => 'Rajz';

  @override
  String get resizeTool => 'Átméretezés';

  @override
  String get removeSelectionPrompt =>
      'Töröld az átlátszóként megjelölt területek tartalmát. A kijelölt képpontok maradjanak teljesen átlátszók (alfa 0). Minden mást őrizz meg, és azonos méretű PNG-t adj vissza.';

  @override
  String get removeTool => 'Eltávolítás';

  @override
  String get autoMemory => 'Automatikus memória';

  @override
  String get pastMemory => 'Korábbi beszélgetések emlékeinek használata';

  @override
  String get importMemory => 'Emlékek importálása';

  @override
  String get exportMemory => 'Emlékek exportálása';

  @override
  String get pasteMemory => 'Töröld a menteni nem kívánt sorokat.';

  @override
  String get jobLabel => 'Foglalkozás';

  @override
  String get interestLabel => 'Érdeklődés';

  @override
  String get goalLabel => 'Célok';

  @override
  String get noticePrefs => 'Értesítések';

  @override
  String get quietTime => 'Csendes időszak';

  @override
  String get loginMethods => 'Belépési módok';

  @override
  String get createdOn => 'Fiók létrehozva';

  @override
  String get switchUser => 'Fiókváltás';

  @override
  String get verifyAgain => 'Jelentkezz be újra.';

  @override
  String get mailNotice => 'E-mail-értesítések';

  @override
  String get memoryManual => 'Kézi';

  @override
  String get memoryImportSource => 'Importált';

  @override
  String get memoryChatSource => 'Csevegésből';

  @override
  String get pickFile => 'Fájl kiválasztása';

  @override
  String get customColor => 'Egyéni szín';

  @override
  String get photoSource => 'Profilkép';

  @override
  String get memoryAccepted => 'Hozzáadva / kihagyva';

  @override
  String get quietHint => 'Ebben az időszakban az emlékeztetők némák.';

  @override
  String get surfaceLoading => 'Betöltés';

  @override
  String get pluginFilterAIAgents => 'AI-ügynökök';

  @override
  String get pluginFilterDeveloperTools => 'Fejlesztői eszközök';

  @override
  String get pluginFilterProductivity => 'Hatékonyság';

  @override
  String get pluginFilterCommunication => 'Kommunikáció';

  @override
  String get pluginFilterSocialMedia => 'Közösségi média';

  @override
  String get pluginFilterMarketing => 'Marketing';

  @override
  String get pluginFilterSales => 'Értékesítés';

  @override
  String get pluginFilterAnalytics => 'Elemzés';

  @override
  String get pluginFilterCollaboration => 'Együttműködés';

  @override
  String get pluginFilterProjectManagement => 'Projektkezelés';

  @override
  String get pluginFilterFinance => 'Pénzügy';

  @override
  String get pluginFilterCustomerSupport => 'Ügyfélszolgálat';

  @override
  String get pluginFilterAutomation => 'Automatizálás';

  @override
  String get pluginFilterScheduling => 'Ütemezés';

  @override
  String get lookTitle => 'Testreszabás';

  @override
  String get lookReset => 'Visszaállítás';

  @override
  String get lookEyes => 'Szemek';

  @override
  String get lookFrames => 'Szemüveg';

  @override
  String get lookExtras => 'Kiegészítők';

  @override
  String get lookColor => 'Szín';

  @override
  String get memoryCopied => 'Másolva';

  @override
  String get memoryPaste => 'Beillesztés';

  @override
  String get memorySendStep => '1. Küldd el ezt az utasítást a másik MI-nek';

  @override
  String get memoryReplyStep => '2. Illeszd be és ellenőrizd a választ';

  @override
  String memoryCharacters(int used, int budget) {
    return '$used / $budget karakter';
  }

  @override
  String memoryExcluded(int count) {
    return 'Kihagyott ismétlődő, túl hosszú vagy nem biztonságos sorok · $count';
  }

  @override
  String get memoryPasteLimit => 'Legfeljebb 12 000 karaktert illessz be.';

  @override
  String get memoryBatchLimit =>
      'Egyszerre legfeljebb 200 adatot importálhatsz.';

  @override
  String get restoreOldMemory => 'Korábbi emlékek visszaállítása';

  @override
  String restoreOldWarning(String name) {
    return 'Nem ismert, kié az eszközön lévő régi memória és utasítások. Csak a saját adataidat add a(z) $name fiókhoz. Később másik fiókba nem vihetők át.';
  }

  @override
  String memoryPrompt(int budget) {
    return 'Foglald össze céljaimat, projektjeimet és válaszadási preferenciáimat fontossági sorrendben. Csak az általam elmondottakat használd. Hagyd ki a feltételezéseket, érzékeny adatokat és titkokat. Írj egyes szám első személyben, címsorok nélkül, soronként egy tényt, legfeljebb $budget karakterben.';
  }

  @override
  String get emailVerified => 'E-mail-cím ellenőrizve';

  @override
  String get security => 'Biztonság';

  @override
  String get securityDescription =>
      'Tekintse át fiókja ellenőrzési állapotát és bejelentkezési lehetőségeit.';

  @override
  String get restoringPurchases => 'Checking purchases…';

  @override
  String get restorePurchasesSignInRequired =>
      'Sign in to Cortex before restoring purchases.';

  @override
  String get restorePurchasesNoResults =>
      'No previous purchases were found for this store account.';

  @override
  String get dataSyncTitle => 'Data & Sync';

  @override
  String get dataSyncDescription =>
      'Back up your chats and continue them on your other devices.';

  @override
  String get dataSyncSectionSync => 'Sync';

  @override
  String get dataSyncCloudSync => 'Cloud sync';

  @override
  String get dataSyncCloudSyncSubtitle =>
      'Off by default. Your chats stay only on this device unless you turn this on.';

  @override
  String get dataSyncAnonymousNote =>
      'Cloud sync needs a registered account so you can sign in on your other devices.';

  @override
  String get dataSyncWifiOnly => 'Sync over Wi-Fi only';

  @override
  String get dataSyncChats => 'Sync chat history';

  @override
  String get dataSyncMedia => 'Sync images, documents and media';

  @override
  String get dataSyncMediaSubtitle =>
      'Uses more storage and data. Files are uploaded once and downloaded on your other devices.';

  @override
  String get dataSyncStatus => 'Status';

  @override
  String get dataSyncLastSuccess => 'Last successful sync';

  @override
  String get dataSyncNever => 'Never';

  @override
  String get dataSyncNow => 'Sync now';

  @override
  String get dataSyncStateDisabled => 'Ki';

  @override
  String get dataSyncStateIdle => 'Up to date';

  @override
  String get dataSyncStateSyncing => 'Syncing…';

  @override
  String get dataSyncStateWaitingWifi => 'Waiting for Wi-Fi';

  @override
  String get dataSyncStateOffline =>
      'Offline. Changes will sync when you\'re back online.';

  @override
  String get dataSyncStateError =>
      'Sync failed. It will be retried automatically.';

  @override
  String get dataSyncStateSignedOut => 'Sign in to use cloud sync';

  @override
  String dataSyncPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes waiting to sync',
      one: '1 change waiting to sync',
    );
    return '$_temp0';
  }

  @override
  String get dataSyncSectionStorage => 'Tárolás';

  @override
  String get dataSyncDeviceStorage => 'On this device';

  @override
  String get dataSyncCloudStorage => 'In the cloud';

  @override
  String get dataSyncCloudStorageOff =>
      'Turn on cloud sync to see cloud usage.';

  @override
  String dataSyncTotalUsed(String size) {
    return '$size used';
  }

  @override
  String get dataSyncCatChats => 'Chats';

  @override
  String get dataSyncCatImages => 'Images';

  @override
  String get dataSyncCatDocuments => 'Dokumentumok';

  @override
  String get dataSyncCatAudio => 'Voice recordings';

  @override
  String get dataSyncCatOtherMedia => 'Other media';

  @override
  String get dataSyncCatModels => 'Downloaded models';

  @override
  String get dataSyncCatCache => 'Cache';

  @override
  String get dataSyncCatCloudChats => 'Chat history';

  @override
  String get dataSyncCatCloudMedia => 'Media files';

  @override
  String get dataSyncClearCache => 'Clear cache';

  @override
  String dataSyncCacheCleared(String size) {
    return '$size freed';
  }

  @override
  String get dataSyncManageDownloads => 'Manage downloaded files';

  @override
  String get dataSyncDownloadsDescription =>
      'Files downloaded from your cloud copy. Deleting them frees space; they can be downloaded again.';

  @override
  String get dataSyncNoDownloads => 'No downloaded files';

  @override
  String get dataSyncDeleteAllDownloads => 'Delete all';

  @override
  String get dataSyncUnusedFiles => 'Unused files';

  @override
  String get dataSyncDeleteFileTitle => 'Delete from this device?';

  @override
  String get dataSyncDeleteModelBody =>
      'You can download it again later. Your chats are kept.';

  @override
  String get dataSyncDeleteDocumentBody =>
      'This document can\'t be recovered. Your chats are kept.';

  @override
  String get dataSyncSectionData => 'Your data';

  @override
  String get dataSyncExport => 'Export data';

  @override
  String get dataSyncExportPreparing => 'Preparing your export…';

  @override
  String get dataSyncDeleteLocal => 'Delete data on this device only';

  @override
  String get dataSyncDeleteLocalBody =>
      'Chats and the files Cortex saved with them will be deleted from this device. Your cloud copy is not affected; if cloud sync is on, your chats will download again.';

  @override
  String get dataSyncDeleteCloud => 'Delete cloud data only';

  @override
  String get dataSyncDeleteCloudBody =>
      'Your synced chats and media will be removed from Cortex servers and cloud sync will be turned off. Chats on this device are kept.';

  @override
  String get dataSyncDeleteEverywhere =>
      'Delete all chat history on all devices';

  @override
  String get dataSyncDeleteEverywhereBody =>
      'Your chat history will be deleted from the cloud, from this device, and from every other device signed in to your account the next time it syncs. This cannot be undone.';

  @override
  String get dataSyncNeedsConnection => 'This needs an internet connection.';

  @override
  String get dataSyncEnableTitle => 'Turn on cloud sync?';

  @override
  String get dataSyncEnableStored => 'Stored on Cortex servers';

  @override
  String get dataSyncEnableStoredItems =>
      '• Your chats: titles, messages and the model used\n• Images, documents and voice recordings, only if you also turn on media sync';

  @override
  String get dataSyncEnableNotStored => 'Not stored';

  @override
  String get dataSyncEnableNotStoredItems =>
      '• Downloaded models, cache and app settings';

  @override
  String get dataSyncEnableProtection =>
      'Your cloud copy is linked to your account and protected by access rules so other users cannot read it. You can turn sync off or delete the cloud copy at any time from this screen.';

  @override
  String get dataSyncEnableConfirm => 'Turn on';

  @override
  String get dataSyncUnownedTitle => 'Include older chats?';

  @override
  String dataSyncUnownedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Cortex cannot tell which account wrote $count chats on this device.',
      one: 'Cortex cannot tell which account wrote 1 chat on this device.',
    );
    return '$_temp0 If someone else has used Cortex here, some may be theirs.\n\nChats you leave out stay on this device, and new messages in them are not synced either.';
  }

  @override
  String get dataSyncUnownedInclude => 'Include them';

  @override
  String get dataSyncUnownedExclude => 'Leave them out';

  @override
  String get dataSyncDisableTitle => 'Turn off cloud sync?';

  @override
  String get dataSyncDisableBody =>
      'What should happen to the chats already stored in the cloud?';

  @override
  String get dataSyncDisableKeep => 'Keep the cloud copy';

  @override
  String get dataSyncDisableDelete => 'Delete the cloud copy';

  @override
  String get identity => 'Identitás';

  @override
  String get accessoryColors => 'Kiegészítők színei';

  @override
  String get voicesEmpty => 'Nincs elérhető hang.';

  @override
  String unlinkExplanation(String method, String remaining) {
    return 'A(z) $method eltávolítása után ezzel a módszerrel nem jelentkezhet be. Továbbra is használható: $remaining.';
  }

  @override
  String get skillsCustom => 'Saját készségek';

  @override
  String get skillsAddFromGithub => 'Hozzáadás a GitHubról';

  @override
  String get skillsGithubLink => 'SKILL.md tárolóból vagy hivatkozással';

  @override
  String get skillsGithubHelp =>
      'Illeszd be egy GitHub-tároló vagy SKILL.md fájl hivatkozását. Használat előtt láthatod az utasításokat.';

  @override
  String get skillsGithubAdd => 'Készség letöltése';

  @override
  String get skillsGithubInvalid =>
      'Használj GitHub-tárolóra vagy SKILL.md fájlra mutató HTTPS-hivatkozást.';

  @override
  String get skillsGithubNotFound =>
      'A hivatkozáson nem található SKILL.md fájl.';

  @override
  String get skillsGithubTooLarge => 'A készségfájl túl nagy.';

  @override
  String get skillsGithubEmpty => 'Ebben a fájlban nincs használható utasítás.';

  @override
  String skillsGithubTooLong(int max) {
    return 'A készség utasításai hosszabbak $max karakternél.';
  }

  @override
  String get skillsGithubBlocked =>
      'A biztonsági szűrő letiltotta ezt a készséget.';

  @override
  String get skillsGithubBusy =>
      'A GitHub elérte a kérések korlátját. Próbáld később, vagy illeszd be közvetlenül a SKILL.md fájl linkjét.';

  @override
  String get skillsGithubChoose => 'Válassz készséget';

  @override
  String get skillsGithubOffline =>
      'A GitHub nem érhető el. Ellenőrizd a kapcsolatot, és próbáld újra.';

  @override
  String get skillsGithubLimit =>
      'Legfeljebb 20 importált készséged lehet. Előbb távolíts el egyet.';

  @override
  String get skillsDeleteConfirm => 'Eltávolítod ezt a készséget?';

  @override
  String get skillsInstructions => 'Utasítások';
}
