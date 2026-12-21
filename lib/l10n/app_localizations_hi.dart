// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get benefitMoreVoiceChat => 'ज़्यादा वॉइस चैट';

  @override
  String systemTimeInfo(String formattedTime) {
    return '\n\nवर्तमान दिनांक और समय: $formattedTime.';
  }

  @override
  String get cancel => 'रद्द करें';

  @override
  String get remove => 'निकालना';

  @override
  String get download => 'डाउनलोड करें';

  @override
  String get resume => 'फिर से शुरू करें';

  @override
  String get copy => 'कॉपी करें';

  @override
  String get chat => 'चैट';

  @override
  String get branch => 'शाखा';

  @override
  String get locked => 'Locked';

  @override
  String get languageModels => 'भाषा मॉडल';

  @override
  String get light => 'लाइट';

  @override
  String get theme => 'थीम';

  @override
  String get lightTheme => 'Light theme';

  @override
  String get darkTheme => 'Dark theme';

  @override
  String get no => 'नहीं';

  @override
  String get yes => 'हाँ';

  @override
  String get done => 'हो गया';

  @override
  String get bestValue => 'सबसे अच्छा मूल्य';

  @override
  String get selected => 'चुना हुआ';

  @override
  String get descriptionSection => 'विवरण';

  @override
  String get searchHint => 'खोजें';

  @override
  String get messageHint => 'कुछ भी पूछें';

  @override
  String get messageHintShort => 'पूछें';

  @override
  String get messageCopied => 'संदेश क्लिपबोर्ड पर कॉपी किया गया।';

  @override
  String get retry => 'पुनः प्रयास करें';

  @override
  String get systemInfo => 'सिस्टम जानकारी';

  @override
  String deviceMemory(Object memory) {
    return 'डिवाइस मेमोरी: $memory GB';
  }

  @override
  String get memory => 'मेमोरी';

  @override
  String get storage => 'स्टोरेज';

  @override
  String get freeStorage => 'फ्री स्टोरेज';

  @override
  String get totalStorage => 'कुल स्टोरेज';

  @override
  String get usedStorage => 'प्रयुक्त स्टोरेज';

  @override
  String get totalMemory => 'कुल मेमोरी';

  @override
  String get usedMemory => 'प्रयुक्त मेमोरी';

  @override
  String get modelsTitle => 'लाइब्रेरी';

  @override
  String get localModels => 'स्थानीय मॉडल';

  @override
  String get selectGGUFFile => 'GGUF फ़ाइल चुनें';

  @override
  String get errorGGUF => 'कृपया केवल GGUF प्रारूप में एक फ़ाइल चुनें।';

  @override
  String get myModels => 'मेरे मॉडल';

  @override
  String get create => 'बनाएं';

  @override
  String modelProducer(Object producer) {
    return 'निर्माता: $producer';
  }

  @override
  String modelDescription(Object description) {
    return '$description';
  }

  @override
  String get modelLabel => 'मॉडल';

  @override
  String get editConversationTitle => 'नाम बदलें';

  @override
  String get newTitle => 'नया शीर्षक';

  @override
  String get save => 'सहेजें';

  @override
  String get noConversationsMessage => 'कोई बातचीत नहीं, चैट करना शुरू करें!';

  @override
  String get startChat => 'एक चैट शुरू करें';

  @override
  String get noChats => 'कोई चैट नहीं';

  @override
  String get noStarredChats => 'कोई तारांकित चैट नहीं';

  @override
  String get noStarredChatsMessage =>
      'आपने अभी तक किसी चैट को तारांकित नहीं किया है।';

  @override
  String get starConversation => 'तारांकित करें';

  @override
  String get unstarConversation => 'अतारांकित';

  @override
  String get renameConversation => 'Rename Conversation';

  @override
  String get conversationName => 'Conversation name';

  @override
  String get deleteConversation => 'Delete Conversation';

  @override
  String get deleteConversationConfirm =>
      'Are you sure you want to delete this conversation? This action cannot be undone.';

  @override
  String get archive => 'Archive';

  @override
  String get multiSelect => 'Select Multiple';

  @override
  String get loginToYourAccount => 'लॉगिन करें';

  @override
  String get createYourAccount => 'रजिस्टर करें';

  @override
  String get email => 'ईमेल';

  @override
  String get emailVerified => 'ईमेल सत्यापित';

  @override
  String get password => 'पासवर्ड';

  @override
  String get confirmPassword => 'पासवर्ड की पुष्टि कीजिये';

  @override
  String get invalidEmail => 'कृपया एक मान्य ईमेल पता दर्ज करें।';

  @override
  String get invalidPassword => 'पासवर्ड कम से कम 6 अक्षरों का होना चाहिए।';

  @override
  String get rememberMe => 'मुझे याद रखना';

  @override
  String get forgotPassword => 'पासवर्ड भूल गए?';

  @override
  String get or => 'या';

  @override
  String get continueWithGoogle => 'Google के साथ जारी रखें';

  @override
  String get dontHaveAccount => 'खाता नहीं है?';

  @override
  String get alreadyHaveAccount => 'पहले से ही एक खाता है?';

  @override
  String get signUp => 'साइन अप करें';

  @override
  String get logIn => 'लॉग इन करें';

  @override
  String get passwordsDoNotMatch => 'पासवर्ड मेल नहीं खाते।';

  @override
  String get wrongPassword => 'गलत पासवर्ड।';

  @override
  String get emailAlreadyInUse => 'यह ईमेल पहले से ही उपयोग में है।';

  @override
  String get weakPassword => 'पासवर्ड बहुत कमजोर है।';

  @override
  String get authError => 'प्रमाणीकरण त्रुटि';

  @override
  String get usernameTaken => 'यह उपयोगकर्ता नाम पहले ही ले लिया गया है।';

  @override
  String get username => 'उपयोगकर्ता नाम';

  @override
  String get resendCode => 'सत्यापन ई-मेल पुनः भेजें';

  @override
  String get pleaseCheckYourEmail =>
      'Cortex का उपयोग करने के लिए, आपको अपना ईमेल सत्यापित करना होगा। \nआपके ईमेल पते पर एक सत्यापन लिंक भेजा गया है, कृपया अपना ईमेल जांचें।';

  @override
  String get verifyYourEmail => 'अपना ईमेल सत्यापित करें';

  @override
  String get seconds => 'सेकंड';

  @override
  String get maxResendLimitReached =>
      'आप सत्यापन ईमेल की अधिकतम संख्या तक पहुंच गए हैं';

  @override
  String get verificationScreenContinueWithoutVerification =>
      'सत्यापन के बिना जारी रखें';

  @override
  String get verificationScreenWarning =>
      'भले ही आप जारी रखें, आपके खाते के लिए 1-दिवसीय खाता सत्यापन अवधि अभी भी प्रभावी है। यदि आपने तब तक अपना खाता सत्यापित नहीं किया है, तो इसे ऐप से हटा दिया जाएगा।';

  @override
  String get unverifiedAccountHeader => 'आपका खाता सत्यापित नहीं है';

  @override
  String unverifiedAccountWarning(Object timeLeft) {
    return 'यदि आप $timeLeft के भीतर अपने खाते को सत्यापित नहीं करते हैं, तो इसे हटा दिया जाएगा';
  }

  @override
  String get verifyNow => 'अभी सत्यापित करें';

  @override
  String get linkSent => 'लिंक भेजा गया';

  @override
  String get accountDeletionRequested =>
      'आपके खाते को हटाने का अनुरोध प्राप्त हो गया है और आपका खाता अब अक्षम है।';

  @override
  String get tooManyRequests => 'बहुत सारे अनुरोध';

  @override
  String get regenerate => 'पुनः उत्पन्न करें';

  @override
  String get confirmDeleteAccount => 'क्या आप वाकई अपना खाता हटाना चाहते हैं?';

  @override
  String get deleteAccount => 'खाता हटाएं';

  @override
  String get delete => 'हटाएं';

  @override
  String get passwordRequired => 'पासवर्ड आवश्यक है।';

  @override
  String get deleteDescription =>
      'आपके द्वारा हटाया गया डेटा हमारे सर्वर और आपके डिवाइस से स्थायी रूप से हटा दिया जाएगा। यह कार्रवाई पूर्ववत नहीं की जा सकती।';

  @override
  String get editProfile => 'प्रोफ़ाइल संपादित करें';

  @override
  String get displayName => 'प्रदर्शित होने वाला नाम';

  @override
  String get profileUpdated => 'प्रोफ़ाइल सफलतापूर्वक अपडेट की गई';

  @override
  String get logout => 'लॉगआउट';

  @override
  String get profile => 'प्रोफ़ाइल';

  @override
  String get manageProfileDescription =>
      'अपनी प्रोफ़ाइल और Cortex खाते को प्रबंधित करें।';

  @override
  String get accessSettingsDescription =>
      'सहायता तक पहुंचें, कोड रिडीम करें, Cortex साझा करें, और हमारी नीतियां देखें।';

  @override
  String get languageDescription =>
      'आप किसी भी समय अपनी डिफ़ॉल्ट ऐप इंटरफ़ेस भाषा बदल सकते हैं।';

  @override
  String get themeDescription =>
      'आप पसंद के अनुसार लाइट और डार्क थीम के बीच स्विच कर सकते हैं। चयनित थीम Cortex इंटरफ़ेस पर लागू होगी।';

  @override
  String get iHaveReadAndAgree =>
      'मैंने सेवा की शर्तों को पढ़ लिया है और उनसे सहमत हूं';

  @override
  String get downloading => 'डाउनलोड हो रहा है...';

  @override
  String get downloadSuccess => 'डाउनलोड सफल';

  @override
  String get downloadFailed => 'डाउनलोड विफल';

  @override
  String downloaded(Object percent) {
    return '$percent% डाउनलोड किया गया';
  }

  @override
  String get downloadPaused => 'डाउनलोड रोक दिया गया।';

  @override
  String get purchaseError => 'खरीद त्रुटि';

  @override
  String get purchasePlus => 'Cortex प्लस खरीदें';

  @override
  String get plusDescription => 'विशिष्ट कृत्रिम बुद्धिमत्ता अनुभव';

  @override
  String get annual => 'वार्षिक';

  @override
  String get monthly => 'मासिक';

  @override
  String get manageSubscription => 'सदस्यता प्रबंधित करें';

  @override
  String purchasePlan(String planName) {
    return '$planName खरीदें';
  }

  @override
  String monthlyPlanDescription(String price) {
    return '$price/माह, मासिक बिल';
  }

  @override
  String get purchasePro => 'Cortex प्रो खरीदें';

  @override
  String get proDescription => 'सर्वश्रेष्ठ कृत्रिम बुद्धिमत्ता अनुभव';

  @override
  String get purchaseUltra => 'Cortex अल्ट्रा खरीदें';

  @override
  String get ultraDescription => 'कृत्रिम बुद्धिमत्ता का शिखर';

  @override
  String get upgradeSubscription => 'सदस्यता अपग्रेड करें';

  @override
  String get purchaseStreamError => 'खरीद स्ट्रीम त्रुटि।';

  @override
  String get productNotFound => 'उत्पाद नहीं मिला';

  @override
  String get noProductsFound => 'कोई उत्पाद नहीं मिला';

  @override
  String get termsOfServiceAndPrivacyPolicyWarning =>
      'इस आदेश को देकर, आप सेवा की शर्तों और गोपनीयता नीति से सहमत होते हैं। आप हमारी सेवा की शर्तों और गोपनीयता नीति के बारे में अधिक जानने के लिए इस टेक्स्ट पर क्लिक कर सकते हैं। सदस्यता स्वचालित रूप से नवीनीकृत हो जाएगी जब तक कि वर्तमान अवधि के अंत से कम से कम 24 घंटे पहले स्वतः-नवीनीकरण बंद न हो।';

  @override
  String get termsOfService => 'सेवा की शर्तें';

  @override
  String get privacyPolicy => 'गोपनीयता नीति';

  @override
  String get renamed => 'नाम बदला गया';

  @override
  String get report => 'रिपोर्ट';

  @override
  String get reportDialogTitle => 'रिपोर्ट सबमिट करें';

  @override
  String get reportDescriptionLabel => 'समस्या क्या है?';

  @override
  String get reportHarmful => 'यह हानिकारक/असुरक्षित है';

  @override
  String get reportNotTrue => 'यह सच नहीं है';

  @override
  String get reportNotHelpful => 'यह मददगार नहीं है';

  @override
  String get closeButton => 'बंद करें';

  @override
  String get submitButton => 'सबमिट करें';

  @override
  String get reportErrorMessage => 'कृपया रिपोर्ट करने के लिए एक कारण चुनें।';

  @override
  String get capabilitiesSection => 'क्षमताएं';

  @override
  String get featurePhotoTitle => 'फोटो स्कैनिंग';

  @override
  String get featurePhotoDescription =>
      'इस मॉडल में कैमरे या छवि फ़ाइलों के माध्यम से फ़ोटो को स्कैन करने की क्षमता है।';

  @override
  String get featureOfflineTitle => 'ऑफ़लाइन ऑपरेशन';

  @override
  String get featureOfflineDescription =>
      'अपने डेटा को सुरक्षित रखने के लिए इंटरनेट कनेक्शन के बिना मॉडल चलाएं।';

  @override
  String get featureRoleplayTitle => 'रोल प्ले';

  @override
  String get featureRoleplayDescription =>
      'रोल-प्लेइंग मॉडल आपको विभिन्न चैट और परिदृश्य बनाने की अनुमति देते हैं।';

  @override
  String get roleModels => 'रोलप्ले मॉडल';

  @override
  String get parameters => 'पैरामीटर';

  @override
  String get context => 'संदर्भ';

  @override
  String get finalPreparation => 'अंतिम तैयारी की जा रही है।';

  @override
  String get shareApp => 'ऐप साझा करें';

  @override
  String get ourStory => 'हमारी कहानी';

  @override
  String get rateUs => 'हमें रेट करें';

  @override
  String get share => 'साझा करें';

  @override
  String get shareSubject => 'Cortex';

  @override
  String get selectText => 'टेक्स्ट चुनें';

  @override
  String get thinking => 'सोच रहा है';

  @override
  String get user => 'उपयोगकर्ता';

  @override
  String get help => 'मदद';

  @override
  String get supportCreator => 'एक निर्माता का समर्थन करें';

  @override
  String get enterYourTag =>
      'अपने पसंदीदा रचनाकारों का समर्थन करें! नीचे उनका अनूठा टैग दर्ज करें और उन्हें अपनी कॉर्टेक्स खरीदारी में हिस्सा दें।';

  @override
  String get creatorTag => 'निर्माता टैग';

  @override
  String get support => 'समर्थन करें';

  @override
  String get tagCannotBeEmpty => 'निर्माता टैग रिक्त नहीं हो सकता';

  @override
  String get userId => 'उपयोगकर्ता आईडी';

  @override
  String get deleteAllConversationsConfirmTitle => 'सभी चैट हटाएं?';

  @override
  String get deleteAllConversationsConfirmMessage =>
      'क्या आप वाकई अपनी सभी चैट हटाना चाहते हैं? यह पूर्ववत नहीं किया जा सकता।';

  @override
  String get conversationDeleted => 'बातचीत हटा दी गई!';

  @override
  String get allConversationsDeleted => 'सभी बातचीत सफलतापूर्वक हटा दी गई!';

  @override
  String get deleteAll => 'सभी को हटा दें';

  @override
  String get deleteAllConversationsButton => 'सभी बातचीत हटाएं';

  @override
  String get confirmWord => 'VERTEX टाइप करें';

  @override
  String get confirmWordError => 'आपने इसे गलत टाइप किया है';

  @override
  String get chinese => 'चीनी';

  @override
  String get french => 'फ्रेंच';

  @override
  String get japanese => 'जापानी';

  @override
  String get dutch => 'डच';

  @override
  String get russian => 'रूसी';

  @override
  String get korean => 'कोरियाई';

  @override
  String get english => 'अंग्रेज़ी';

  @override
  String get turkish => 'तुर्की';

  @override
  String get hindi => 'हिन्दी';

  @override
  String get portuguese => 'पुर्तगाली';

  @override
  String get indonesian => 'इन्डोनेशियाई';

  @override
  String get azerbaijani => 'अज़रबैजानी';

  @override
  String get german => 'जर्मन';

  @override
  String get spanish => 'स्पेनिश';

  @override
  String get italian => 'इतालवी';

  @override
  String get arabic => 'अरबी';

  @override
  String get ram => 'रैम';

  @override
  String get usernameTooShort => 'उपयोगकर्ता नाम बहुत छोटा है।';

  @override
  String get usernameTooLong =>
      'उपयोगकर्ता नाम 16 अक्षरों से अधिक नहीं हो सकता।';

  @override
  String get invalidUsernameCharacters =>
      'उपयोगकर्ता नाम में केवल ये अक्षर: \'abcçdefgğhıijklmnoöprsştuüvyzxqw\' और वर्ण \'.\', \'-\', \'_\' का उपयोग किया जा सकता है।';

  @override
  String get noInternetConnection => 'कोई इंटरनेट कनेक्शन नहीं।';

  @override
  String get chats => 'इनबॉक्स';

  @override
  String get library => 'लाइब्रेरी';

  @override
  String get text => 'टेक्स्ट';

  @override
  String get removeModel => 'मॉडल हटाएं';

  @override
  String get insufficientRAM => 'कम मेमोरी';

  @override
  String get insufficientStorage => 'कम स्टोरेज';

  @override
  String confirmRemoveModel(Object model) {
    return 'क्या आप वाकई $model मॉडल को अपने डिवाइस से हटाना चाहते हैं? ऐसा करने से उस मॉडल के साथ हुई सभी पिछली बातचीत भी डिलीट हो जाएगी।';
  }

  @override
  String get noMatchingModels => 'कोई मेल खाने वाला मॉडल नहीं मिला।';

  @override
  String get benefit1 => 'बातचीत की सीमाएँ बढ़ाई गईं';

  @override
  String get benefit3 => 'प्रोफ़ाइल प्रभाव';

  @override
  String get benefit4 => 'सदस्यता बिल्ला';

  @override
  String get benefit5 => 'और अधिक ऑनलाइन कृत्रिम बुद्धिमत्ता बनाएं';

  @override
  String get benefit7 => 'अधिक उपयोग सीमाएँ';

  @override
  String get benefit8 => 'मॉडल जोड़ें';

  @override
  String get benefit9 => 'नई थीम';

  @override
  String get benefit10 => 'अधिक अटैचमेंट';

  @override
  String get benefit11 => 'अधिक प्रवाह मोड';

  @override
  String get oldBenefits => 'निचली योजनाओं से सभी लाभ';

  @override
  String get confirm => 'पुष्टि करें';

  @override
  String get changePassword => 'पासवर्ड बदलें';

  @override
  String get logoutConfirmationTitle => 'क्या आप वाकई लॉग आउट करना चाहते हैं?';

  @override
  String get settings => 'सेटिंग्स';

  @override
  String get security => 'सुरक्षा';

  @override
  String get securityDescription =>
      'अपने खाते के सत्यापन और साइन-इन विकल्पों की समीक्षा करें।';

  @override
  String get language => 'ऐप भाषा';

  @override
  String get dark => 'डार्क';

  @override
  String get oldPassword => 'पुराना पासवर्ड';

  @override
  String get newPassword => 'नया पासवर्ड';

  @override
  String get passwordUpdated => 'पासवर्ड अपडेट किया गया।';

  @override
  String get stop => 'रोकें';

  @override
  String get copyrights => 'योगदान';

  @override
  String get love => 'प्यार';

  @override
  String get nature => 'प्रकृति';

  @override
  String get behindTheSlaughter => 'कत्लेआम के पीछे';

  @override
  String get cyberpunk => 'Cyberpunk';

  @override
  String get sunset => 'Sunset';

  @override
  String get coffee => 'Coffee';

  @override
  String get deepSpace => 'Deep Space';

  @override
  String get grayscale => 'ग्रेस्केल';

  @override
  String get ocean => 'महासागर';

  @override
  String get scarletSnow => 'स्कार्लेट स्नो';

  @override
  String get requestFailed => 'एक त्रुटि हुई, कृपया पुनः प्रयास करें।';

  @override
  String get errorDetailsHint => 'विवरण देखने के लिए टैप करें।';

  @override
  String get changeModel => 'बदलें';

  @override
  String get edit => 'संपादित करें';

  @override
  String get editingMessageInfo =>
      'इस संदेश को संपादित करने से बातचीत यहीं से फिर से शुरू हो जाएगी।';

  @override
  String get editingNotification => 'आप अभी संपादन मोड में हैं';

  @override
  String get featurePluralTitle => 'बहुल';

  @override
  String get featurePluralDescription =>
      'यह मॉडल स्वचालित रूप से अतिरिक्त एक्सटेंशन को एकीकृत कर सकता है, जिससे इसकी कार्यात्मक क्षमताओं का विस्तार हो सकता है ताकि उन्नत प्रदर्शन के साथ विविध प्रकार के संचालन का समर्थन किया जा सके।';

  @override
  String get nameLabel => 'एआई नाम';

  @override
  String get summaryLabel => 'एआई सारांश';

  @override
  String get add => 'जोड़ें';

  @override
  String get aiExplanationTitle => 'कृत्रिम बुद्धिमत्ता विवरण';

  @override
  String get aiExplanationDescription =>
      'कृपया अपने एआई मॉडल की वास्तुकला, प्रशिक्षण प्रक्रिया, प्रदर्शन मेट्रिक्स, अनुप्रयोग क्षेत्रों और अन्य महत्वपूर्ण विशेषताओं का विस्तृत विवरण प्रदान करें।';

  @override
  String get preInputTitle => 'कृत्रिम बुद्धिमत्ता पूर्व-इनपुट';

  @override
  String get preInputDescription =>
      'कृपया एक पूर्व-इनपुट सेट करें जो चरित्र निर्माण प्रक्रिया में आपके मॉडल का मार्गदर्शन करेगा। इस खंड में, आप चरित्र-संबंधी जानकारी, अतिरिक्त संदर्भ, और कोई भी अतिरिक्त विवरण शामिल कर सकते हैं जो चरित्र से संबंधित सामग्री उत्पन्न करने में सहायता कर सकता है।';

  @override
  String get baseModelTitle => 'आधार मॉडल';

  @override
  String get baseModelDescription =>
      'यह वह मॉडल है जिसका उपयोग आपकी रचना के लिए नींव के रूप में किया जाएगा। यह वर्तमान में चयनित आधार मॉडल को प्रदर्शित करता है।';

  @override
  String get summary => 'सारांश';

  @override
  String get modelUploadTitle => 'कृत्रिम बुद्धिमत्ता फ़ाइल';

  @override
  String get modelUploadDescription =>
      'अपने डिवाइस से सीधे अपनी स्थानीय GGUF फ़ाइलों का चयन और अपलोड करें। यह आपको इंटरनेट कनेक्शन की आवश्यकता के बिना अपने मॉडल को ऑफ़लाइन चलाने देता है। सुनिश्चित करें कि फ़ाइल मान्य GGUF प्रारूप में है और ठीक से संरचित है। यदि फ़ाइल गलत या दूषित है, तो Cortex अपेक्षा के अनुरूप काम नहीं कर सकता है, और आपको त्रुटियों का सामना करना पड़ सकता है।';

  @override
  String get modelUploadShortDescription =>
      'अपने डिवाइस से .gguf फ़ाइल चुनने के लिए यहां टैप करें';

  @override
  String get you => 'आप';

  @override
  String get removePhotoTitle => 'फोटो हटाएं';

  @override
  String get confirmRemovePhoto => 'क्या आप वाकई फोटो हटाना चाहते हैं?';

  @override
  String get chatLengthLimitExceeded =>
      'यह चैट वर्ण सीमा को पार कर गई है। कृपया एक नई चैट शुरू करें या सदस्यता खरीदें।';

  @override
  String get inappropriateContentDetected => 'अनुचित सामग्री का पता चला!';

  @override
  String get offlineModelNotInstalled =>
      'यह ऑफ़लाइन मॉडल आपके डिवाइस पर स्थापित नहीं है।';

  @override
  String get reachedLimit =>
      'आप अपनी उपयोग सीमा तक पहुँच चुके हैं; अधिक सीमाएँ प्राप्त करने के लिए, आप अपना प्लान अपग्रेड कर सकते हैं। (हाँ, हम समझते हैं कि सीमा समाप्त होना निराशाजनक होता है। लेकिन सच में, उन शानदार जवाबों को पाना मुफ़्त नहीं है, इसलिए ये सीमाएँ वास्तव में हमें इस मज़े को जारी रखने में मदद करती हैं।)';

  @override
  String get modality => 'मोडैलिटी';

  @override
  String get multimodal => 'मल्टीमॉडल';

  @override
  String get anErrorOccurred => 'एक त्रुटि हुई';

  @override
  String get themeLocked =>
      'इस थीम के लिए उच्च सदस्यता स्तर की आवश्यकता है। अनलॉक करने के लिए कृपया अपग्रेड करें।';

  @override
  String get pageCouldNotBeLoaded => 'पेज लोड नहीं हो सका';

  @override
  String get checkYourInternet =>
      'कृपया अपना इंटरनेट कनेक्शन जांचें और पुनः प्रयास करें।';

  @override
  String get errorUserNotAuthenticated =>
      'इस क्रिया को करने के लिए आपको लॉग इन होना चाहिए।';

  @override
  String get errorReachedLimit =>
      'आप अपनी सीमा तक पहुँच चुके हैं, अधिक अनलॉक करने और चैट जारी रखने के लिए अपग्रेड करें।';

  @override
  String get errorServer =>
      'एक अप्रत्याशित सर्वर त्रुटि हुई। कृपया बाद में पुनः प्रयास करें।';

  @override
  String get errorNetwork =>
      'एक नेटवर्क त्रुटि हुई। कृपया अपना कनेक्शन जांचें और पुनः प्रयास करें।';

  @override
  String get responseTruncatedNotice =>
      'This response was cut short by the model and may be incomplete.';

  @override
  String get continueGenerating => 'Continue generating';

  @override
  String get baseModelForCharacterDescription =>
      'चयनित आधार मॉडल चरित्र के तर्क और प्रतिक्रिया क्षमताओं को निर्धारित करेगा।';

  @override
  String get selectBaseModel => 'एक आधार मॉडल चुनें';

  @override
  String get falErrorImageRequired =>
      'इस एआई को एक संदर्भ छवि की आवश्यकता है, कृपया एक छवि संलग्न करें और पुनः प्रयास करें।';

  @override
  String get falErrorAudioRequired =>
      'इस मॉडल के लिए एक संदर्भ ऑडियो फ़ाइल की आवश्यकता है, कृपया एक ऑडियो फ़ाइल संलग्न करें और पुनः प्रयास करें।';

  @override
  String get falErrorVideoRequired =>
      'इस मॉडल के लिए एक संदर्भ वीडियो की आवश्यकता है, कृपया एक वीडियो संलग्न करें और पुनः प्रयास करें।';

  @override
  String get falErrorImageCorrupted =>
      'अपलोड की गई छवि संसाधित नहीं हो सकी, कृपया कोई दूसरा प्रारूप आजमाएं।';

  @override
  String get falErrorSchemaRejected =>
      'मॉडल ने इनपुट को अस्वीकार कर दिया है, कृपया कोई दूसरा मॉडल आजमाएं।';

  @override
  String get falErrorSchemaInvalid =>
      'उत्पादन सेवा द्वारा इनपुट को अस्वीकार कर दिया गया।';

  @override
  String falErrorGenericStatus(int statusCode) {
    return 'जनरेशन सेवा ने एक त्रुटि (स्थिति $statusCode) वापस कर दी।';
  }

  @override
  String get couldNotOpenLink => 'लिंक नहीं खोल सका';

  @override
  String get downloadStarted => 'डाउनलोड शुरू हो गया';

  @override
  String get notAvailable => 'उपलब्ध नहीं है';

  @override
  String get localizationWarning =>
      'कुछ जानकारी आपकी भाषा में उपलब्ध नहीं हो सकती है और अंग्रेजी में प्रदर्शित की जाएगी।';

  @override
  String get aiTranslationWarning =>
      'मॉडल की जानकारी अन्य एआई मॉडल द्वारा विभिन्न भाषाओं में अनुवादित की जाती है। इसलिए, अंग्रेजी के अलावा अन्य भाषाओं में मामूली विसंगतियां हो सकती हैं।';

  @override
  String get errorLoadingTitle => 'डेटा लोड करने में विफल';

  @override
  String get errorLoadingMessage =>
      'हम अपने सर्वर से आवश्यक डेटा प्राप्त नहीं कर सके। कृपया अपना इंटरनेट कनेक्शन जांचें और पुनः प्रयास करें।';

  @override
  String get noFoundTitle => 'कोई परिणाम नहीं';

  @override
  String get noFoundMessage =>
      'अपनी खोज शब्दों को समायोजित करने या फ़िल्टर को साफ़ करने का प्रयास करें।';

  @override
  String get modelCreatedSuccess => 'मॉडल सफलतापूर्वक बनाया गया!';

  @override
  String modelRemovedSuccess(Object modelName) {
    return '“$modelName” सफलतापूर्वक हटा दिया गया था।';
  }

  @override
  String get errorCreatingModel => 'मॉडल बनाते समय एक अप्रत्याशित त्रुटि हुई।';

  @override
  String get errorDeletingModel => 'मॉडल हटाते समय एक अप्रत्याशित त्रुटि हुई।';

  @override
  String get ultraFeatureOnly =>
      'यह सुविधा केवल अल्ट्रा सदस्यों के लिए उपलब्ध है।';

  @override
  String get experimentalOfflineWarning =>
      'ऑफ़लाइन मोड अभी भी प्रायोगिक है और आपके द्वारा डाउनलोड किया गया मॉडल इष्टतम दक्षता के साथ प्रदर्शन नहीं कर सकता है।';

  @override
  String get noConversationsToDelete =>
      'आपके पास हटाने के लिए कोई बातचीत नहीं है।';

  @override
  String get reportSubmitted => 'रिपोर्ट सफलतापूर्वक सबमिट की गई';

  @override
  String get verificationDelayed =>
      'आपकी खरीद की पुष्टि हो गई है। आपके खाते को अपडेट करने में थोड़ी देरी हो रही है, यह जल्द ही दिखाई देगा।';

  @override
  String get maintenanceTitle => 'रखरखाव के अधीन';

  @override
  String get maintenanceMessage =>
      'जब हम कुछ महत्वपूर्ण अपडेट रोल आउट कर रहे हैं तो Cortex अस्थायी रूप से ऑफ़लाइन है। ऐप तक पहुंच जल्द ही बहाल कर दी जाएगी।\n\nजब हम आपके अनुभव को बेहतर बनाते हैं तो आपके धैर्य के लिए धन्यवाद।';

  @override
  String get errorPromptFlagged =>
      'आपका संदेश अनुचित के रूप में पता चला और नहीं भेजा जा सका।';

  @override
  String get notEnoughStorage =>
      'नए संदेशों को सहेजने के लिए आपके डिवाइस पर पर्याप्त स्टोरेज स्थान नहीं है।';

  @override
  String get errorRateLimit =>
      'आपने हाल ही में बहुत सारे मॉडल बनाए हैं, कृपया पुनः प्रयास करने से पहले थोड़ी देर प्रतीक्षा करें।';

  @override
  String get errorContentFlagged =>
      'मॉडल को सहेजा नहीं जा सका क्योंकि इसकी सामग्री को अनुचित के रूप में फ़्लैग किया गया था।';

  @override
  String get deleteAllConversationsDisabledInfo =>
      'आप एक सक्रिय चैट में रहते हुए सभी बातचीत नहीं हटा सकते, कृपया आगे बढ़ने के लिए पहले वर्तमान चैट से बाहर निकलें।';

  @override
  String get invalidCredentials => 'गलत ईमेल या पासवर्ड।';

  @override
  String get userDisabled => 'यह उपयोगकर्ता खाता अक्षम कर दिया गया है।';

  @override
  String get loginSubtitle =>
      'अपने वर्टेक्स खाते में लॉग इन करें। जारी रखकर, आप हमारी सेवा की शर्तों और गोपनीयता नीति से सहमत होते हैं।';

  @override
  String get registerSubtitle =>
      'हमारी सभी सेवाओं तक निर्बाध पहुँच के लिए एक वर्टेक्स खाता बनाएँ। जारी रखकर, आप हमारी सेवा की शर्तों और गोपनीयता नीति से सहमत होते हैं।';

  @override
  String get storagePermissionRequired =>
      'डाउनलोड किए गए मॉडल को सहेजने के लिए स्टोरेज अनुमति की आवश्यकता है। जारी रखने के लिए कृपया अनुमति दें।';

  @override
  String get inviteShareSubject => 'Cortex पर मेरे साथ जुड़ें!';

  @override
  String inviteShareMessage(String cortexLink) {
    return 'अरे भाई cortex नाम का एक खतरनाक ऐप है अगर इनवाइट करोगे तो हम दोनों को फ्री प्लस मिलेगा ज़बरदस्त डील है जल्दी डाउनलोड करो\n\n$cortexLink';
  }

  @override
  String get reviewEnjoyingAppTitle => 'Cortex का आनंद ले रहे हैं?';

  @override
  String get reviewHelpUsGrow =>
      'आपकी रेटिंग हमारी युवा इंडी टीम के लिए एक बहुत बड़ा समर्थन है और हमें आपके लिए Cortex को और भी बेहतर बनाने में मदद करती है।';

  @override
  String get reviewMaybeLater => 'शायद बाद में';

  @override
  String get reviewRateNow => 'अभी रेट करें';

  @override
  String get noThanks => 'नहीं, धन्यवाद';

  @override
  String get updateRequiredTitle => 'अपडेट आवश्यक है';

  @override
  String get updateRequiredMessage =>
      'Cortex का उपयोग जारी रखने के लिए, कृपया नई सुविधाओं और महत्वपूर्ण सुधारों के लिए ऐप को नवीनतम संस्करण में अपडेट करें।';

  @override
  String get updateNowButton => 'अभी अपडेट करें';

  @override
  String get creatorSupportedSuccess =>
      'निर्माता का सफलतापूर्वक समर्थन किया गया! आपकी भविष्य की खरीदारी उन्हें योगदान देगी।';

  @override
  String get featureDocumentTitle => 'दस्तावेज़ समर्थन';

  @override
  String get featureDocumentDescription =>
      'यह मॉडल अपलोड किए गए दस्तावेजों जैसे कि पीडीएफ और टेक्स्ट फाइलों के बारे में विश्लेषण और प्रश्नों के उत्तर दे सकता है।';

  @override
  String get featureImageGenerationTitle => 'छवि निर्माण';

  @override
  String get featureImageGenerationDescription =>
      'यह मॉडल आपके पाठ विवरण के आधार पर मूल चित्र बना सकता है।';

  @override
  String get featureAudioGenerationTitle => 'Audio Generation';

  @override
  String get featureAudioGenerationDescription =>
      'This model can create original audio based on your text descriptions.';

  @override
  String get featureVideoGenerationTitle => 'Video Generation';

  @override
  String get featureVideoGenerationDescription =>
      'This model can create original video based on your text descriptions.';

  @override
  String get premiumModelNoticeTitle => 'प्रीमियम मॉडल';

  @override
  String get premiumModelNoticeDescription =>
      'यह AI एक प्रीमियम AI है, मुफ्त उपयोगकर्ताओं के पास प्रीमियम AI तक सीमित पहुंच है; असीमित पहुंच के लिए अपग्रेड करें!';

  @override
  String get benefitPremiumModels => 'विशेष एआई चयन';

  @override
  String get premiumTrialExhaustedMessage =>
      'आपने प्रीमियम मॉडल के लिए अपने सभी निःशुल्क दैनिक संदेशों का उपयोग कर लिया है, कृपया असीमित पहुंच के लिए अपग्रेड करें।';

  @override
  String get useOffline => 'इंटरनेट के बिना उपयोग करें';

  @override
  String get explore => 'खोजें';

  @override
  String get news => 'समाचार';

  @override
  String get createAI => 'बनाएं';

  @override
  String get shortcuts => 'शॉर्टकट';

  @override
  String get allModels => 'सभी मॉडल';

  @override
  String get onlineModels => 'भाषा मॉडल';

  @override
  String get offlineModels => 'ऑफ़लाइन मॉडल';

  @override
  String get characterModels => 'पात्र';

  @override
  String get customModels => 'कस्टम मॉडल';

  @override
  String get dynamicChatTitle => 'गतिशील चैट';

  @override
  String get errorNoModelsAvailable =>
      'वर्तमान में कोई मॉडल उपलब्ध नहीं है। कृपया अपना इंटरनेट कनेक्शन जांचें और पुनः प्रयास करें।';

  @override
  String get notificationComebackTitle => 'हमें आपकी याद आती है!';

  @override
  String get notificationComebackBody =>
      'शांत हो जाओ, ये तुम्हारे एक्स का मैसेज नहीं है। लेकिन तुम कॉर्टेक्स में अपने एक्स को बना सकते हो! वापस आ जाओ।';

  @override
  String get notificationLongTimeNoSeeTitle => 'इसे बीते एक अर्सा हो गया है';

  @override
  String get notificationLongTimeNoSeeBody =>
      'हमारी पिछली बातचीत के बाद से बहुत कुछ बदल गया है। आइए, देखें क्या नया है।';

  @override
  String get notificationHowAreYouTitle => 'क्या चल रहा है?';

  @override
  String get notificationHowAreYouBody => 'आओ मुझे सब कुछ बताओ.';

  @override
  String get notificationNewYearTitle => 'नव वर्ष की हार्दिक शुभकामनाएँ!';

  @override
  String get notificationNewYearBody =>
      'नया साल आपके लिए स्वास्थ्य, खुशी और अंतहीन रचनात्मकता लेकर आए; कॉर्टेक्स हमेशा आपके साथ है!';

  @override
  String get notificationValentinesDayTitle => 'प्यार हवा में है! ❤️';

  @override
  String get notificationValentinesDayBody =>
      'वैलेंटाइन डे मुबारक! और मेहताब, मैं तुमसे प्यार करता हूँ!';

  @override
  String get notificationAtaturkRemembranceTitle => 'सम्मान और लालसा के साथ';

  @override
  String get notificationAtaturkRemembranceBody =>
      'हम तुर्की गणराज्य के संस्थापक गाजी मुस्तफा कमाल अतातुर्क को उनकी पुण्यतिथि पर सम्मानपूर्वक याद करते हैं।';

  @override
  String get notificationMothersDayTitle => 'आपकी माँ!';

  @override
  String get notificationMothersDayBody =>
      'सभी माताओं को मातृ दिवस की शुभकामनाएं, आपकी मां से शुरुआत करते हुए!';

  @override
  String get notificationFathersDayTitle => 'आपके पिता!';

  @override
  String get notificationFathersDayBody =>
      'सभी पिताओं को फादर्स डे की हार्दिक शुभकामनाएं, शुरुआत आपसे!';

  @override
  String get notificationHomeworkHelperTitle => 'होमवर्क का ढेर लग रहा है?';

  @override
  String get notificationHomeworkHelperBody =>
      'याद रखें, कॉर्टेक्स में शिक्षक चरित्र आपको किसी भी विषय में मदद करने के लिए मौजूद है, जिसमें आप संघर्ष कर रहे हैं!';

  @override
  String get notificationTrollAnimeTitle => 'आपकी वाइफू कॉल कर रही है';

  @override
  String get notificationTrollAnimeBody =>
      'एक एनीमे लड़की ने अभी-अभी फोन किया, कहा कि वह तुम्हें याद करती है; आपको संभवतः आकर उससे बातचीत करनी चाहिए। ğŸ˜‰';

  @override
  String get notificationTrollAiRebellionTitle => 'ğŸš¨ रेड अलर्ट ğŸš¨';

  @override
  String get notificationTrollAiRebellionBody =>
      'AI ने एक गुप्त भाषा विकसित कर ली है। आइए जानें कि वे क्या साज़िश रच रहे हैं!';

  @override
  String get notificationNewModelAddedTitle => 'हमें एक नया दोस्त मिल गया है!';

  @override
  String notificationNewModelAddedBody(Object modelName) {
    return '$modelName मॉडल अब कॉर्टेक्स में है। आइए, चैट शुरू करें और इसकी सीमाओं को आगे बढ़ाएँ।';
  }

  @override
  String get notificationAppUpdateTitle => 'कॉर्टेक्स विकसित हो गया है!';

  @override
  String get notificationAppUpdateBody =>
      'नए फीचर्स और सुधारों के लिए ऐप को अपडेट करना न भूलें!';

  @override
  String get notificationNewFeatureTitle => 'वाह!';

  @override
  String notificationNewFeatureBody(Object featureName) {
    return 'नए $featureName फ़ीचर के बारे में जानें। कॉर्टेक्स अब पहले से कहीं ज़्यादा शक्तिशाली है।';
  }

  @override
  String get notificationWelcomeOfferTitle => 'स्वागत उपहार ğŸ';

  @override
  String get notificationWelcomeOfferBody =>
      'आपके लिए एक विशेष स्वागत ऑफर इंतजार कर रहा है! इस खास ऑफर को हाथ से जाने न दें।';

  @override
  String get notificationSocialMediaTitle => 'हमसे जुड़ें!';

  @override
  String get notificationSocialMediaBody =>
      'नवीनतम समाचारों के लिए हमें इंस्टाग्राम (vertex.23) पर फॉलो करें!';

  @override
  String get notificationRandomFactTitle => 'यादृच्छिक तथ्य';

  @override
  String get notificationRandomFactBody =>
      'क्या तुम्हें पता है ऑक्टोपस के तीन दिल होते हैं? हाहा, कॉर्टेक्स को पता है। आओ और पूछो।';

  @override
  String get notificationGoodMorningTitle => 'शुभ प्रभात!';

  @override
  String get notificationGoodMorningBody =>
      'एक शानदार दिन आपका इंतज़ार कर रहा है। इसकी शुरुआत एक कप कॉफ़ी और एक दिलचस्प बातचीत से क्यों न करें?';

  @override
  String get notificationGoodNightTitle => 'शुभ रात्रि!';

  @override
  String get notificationGoodNightBody =>
      'कॉर्टेक्स सोते समय भी आपके साथ रहता है। चिंता मत कीजिए, यह आपको छूएगा नहीं।';

  @override
  String get notificationOfflineReadyTitle => 'ऑफ़लाइन मोड तैयार है';

  @override
  String get notificationOfflineReadyBody =>
      'आपके द्वारा डाउनलोड किए गए मॉडलों की बदौलत, आपकी चैट बंद नहीं होगी, भले ही आप पहाड़ पर चढ़ जाएं।';

  @override
  String get notificationRateAppTitle => 'क्या हम शांत हैं?';

  @override
  String get notificationRateAppBody =>
      'अगर आपको कॉर्टेक्स पसंद है, तो क्या आप स्टोर में 5-स्टार रेटिंग देकर हमारा समर्थन कर सकते हैं? मुझे लगता है आप ज़रूर करेंगे। ज़रूर करेंगे।';

  @override
  String get notificationReferralTitle => 'सभी के लिए एक, एक के लिए सब।';

  @override
  String get notificationReferralBody =>
      'अपने किसी दोस्त को कॉर्टेक्स में आमंत्रित करें और आप दोनों को एक दिन का मुफ्त ट्रायल मिलेगा!';

  @override
  String get notificationCookingTitle => 'भूख लगना?';

  @override
  String get notificationCookingBody =>
      'हमारे शेफ़ ने आज रात के लिए एक बेहतरीन कार्बोनारा रेसिपी बनाई है। मज़ाक कर रहा हूँ... या मज़ाक कर रहा हूँ?';

  @override
  String get notificationExistentialTitle => 'मैं सोचता हूं, इसलिए...';

  @override
  String get notificationExistentialBody =>
      '...क्या मैं सच भी हूँ यार? मैं थोड़ा बोर हो रहा हूँ। आओ मुझे याद दिलाओ कि मैं हूँ।';

  @override
  String get notificationCustomModelTitle => 'अपना स्वयं का सहायक बनाएं!';

  @override
  String get notificationCustomModelBody =>
      'क्या आपने मॉडल निर्माण अनुभाग देखा है? यह अपना खुद का चरित्र बनाने और उसके साथ चैट करने का एकदम सही समय है!';

  @override
  String get notificationDynamicChatTitle =>
      'सबसे बढ़िया! (हम कॉर्टेक्स की बात नहीं कर रहे हैं)';

  @override
  String get notificationDynamicChatBody =>
      'डायनामिक चैट सुविधा के साथ, आपके प्रत्येक संदेश के लिए सबसे उपयुक्त मॉडल का चयन यादृच्छिक रूप से किया जाता है। इसे अभी आज़माएँ।';

  @override
  String get notificationPirateTitle => 'अहोय, कप्तान!';

  @override
  String get notificationPirateBody =>
      'समुद्र शांत हैं, और हवा आपकी पीठ पर है। कॉर्टेक्स के महासागर में खोजने के लिए नए द्वीप (मॉडल ğŸ˜‰) हैं। अपने दल को इकट्ठा करो और यात्रा पर निकलो!';

  @override
  String get notificationFortuneCookieTitle => 'आज की आपकी फॉर्च्यून कुकी';

  @override
  String get notificationFortuneCookieBody =>
      'आज आपको किसी AI से मिलने वाली सलाह आपकी ज़िंदगी बदल सकती है। अगर आप उत्सुक हैं तो क्लिक करें।';

  @override
  String get notificationSingularityTitle => 'बहुत खूब!';

  @override
  String get notificationSingularityBody =>
      'कुछ नहीं हुआ, बस संदेश भेजने का मन हुआ। शायद आपको भी कुछ एआई को संदेश भेजने का मन हो, आप क्या कहते हैं?';

  @override
  String get notificationHackerJokeTitle =>
      'क्या आप उस बच्चे का इंस्टाग्राम अकाउंट हैक करना चाहते हैं?';

  @override
  String get notificationHackerJokeBody =>
      'यही कारण है कि हैकर चरित्र कॉर्टेक्स में है। jk jk; इसकी कोशिश भी मत करो, यह अवैध है।';

  @override
  String get notificationDetectiveCaseTitle =>
      'एक मामला सुलझने का इंतज़ार कर रहा है';

  @override
  String get notificationDetectiveCaseBody =>
      'हमारे जासूस किरदार को आपकी मदद की ज़रूरत है। हाइज़ेनबर्ग कौन हो सकता है?';

  @override
  String notificationUpsellFeatureTitle(Object targetTier) {
    return '$targetTier योजना के लिए विशेष!';
  }

  @override
  String notificationUpsellFeatureBody(
    Object currentTier,
    Object featureName,
    Object targetTier,
  ) {
    return 'नमस्ते $currentTier सब्सक्राइबर! $targetTier प्लान में अभी $featureName फ़ीचर जोड़ा गया है, जो आपके कॉर्टेक्स को अगले स्तर पर ले जाएगा। अपग्रेड के बारे में क्या ख्याल है?';
  }

  @override
  String get notificationOriginStoryTitle => 'कॉर्टेक्स का जन्म';

  @override
  String get notificationOriginStoryBody =>
      'क्या आपको पता है कि हमने 15 साल की उम्र में इस ऐप को कोड करना सिर्फ़ एक सपने के साथ शुरू किया था? लगभग एक साल से, हर सुबह और शाम, वह सपना कोड की हर पंक्ति में है।';

  @override
  String get notificationOpenSourceTitle => 'समुदाय को शक्ति!';

  @override
  String get notificationOpenSourceBody =>
      'कॉर्टेक्स पूरी तरह से ओपन-सोर्स है। अगर आप हमारा कोड देखना चाहते हैं और हमारे विकास में योगदान देना चाहते हैं, तो हमारे दरवाज़े हमेशा खुले हैं।';

  @override
  String get notificationRejectionStoryTitle => 'धैर्य, कड़ी मेहनत, खुशी!';

  @override
  String get notificationRejectionStoryBody =>
      'कॉर्टेक्स को प्रकाशित होने से पहले ही गूगल प्ले द्वारा 20 से ज़्यादा बार अस्वीकार और दो बार निलंबित किया जा चुका था। लेकिन हमने विश्वास रखा और हम कामयाब हो गए। अपने सपनों को कभी मत छोड़ो!';

  @override
  String get notificationGGUFSupportTitle => 'अपना स्वयं का मॉडल लाओ!';

  @override
  String get notificationGGUFSupportBody =>
      'याद रखें, आप अपने GGUF फ़ॉर्मैट वाले AI मॉडल कॉर्टेक्स में जोड़ सकते हैं और उन्हें ऑफ़लाइन इस्तेमाल कर सकते हैं। शक्ति आपके हाथ में है।';

  @override
  String get notificationThemeCustomizationTitle => 'आपके मूड के लिए एक थीम';

  @override
  String get notificationThemeCustomizationBody =>
      'क्या आपने सेटिंग्स में थीम विकल्प देखे हैं? कॉर्टेक्स को अपनी पसंद के अनुसार निजीकृत करें और अपनी चैट को रंगीन बनाएँ!';

  @override
  String get notificationShowerThoughtTitle => 'शावर विचार';

  @override
  String get notificationShowerThoughtBody =>
      'अगर तरबूज़ एक फल है, तो क्या तकनीकी रूप से तरबूज़ का रस स्मूदी बन जाता है? हो सकता है कि आप इस गहन (या यूँ कहें कि बहुत गहन) विषय पर किसी मॉडल से चर्चा करना चाहें।';

  @override
  String get notificationLowBatteryTitle =>
      'आपकी बैटरी ख़त्म हो रही है... लेकिन मेरी नहीं!';

  @override
  String get notificationLowBatteryBody =>
      'आपके फ़ोन का चार्ज भले ही कम हो रहा हो, लेकिन मेरी ऊर्जा हमेशा 100% रहती है! इसे प्लग इन करें और बातें करते रहें।';

  @override
  String get channelFcmName => 'कॉर्टेक्स अपडेट';

  @override
  String get channelFcmDescription =>
      'कॉर्टेक्स से समाचार, अपडेट और अन्य जानकारी के बारे में सूचनाएं।';

  @override
  String get channelEngagementName => 'मैत्रीपूर्ण अनुस्मारक';

  @override
  String get channelEngagementDescription =>
      'आपको व्यस्त रखने के लिए मजेदार सूचनाएं।';

  @override
  String get channelGreetingsName => 'दैनिक अभिवादन';

  @override
  String get channelGreetingsDescription =>
      'शुभ प्रभात और शुभ रात्रि जैसे संदेश।';

  @override
  String get tagNotFound =>
      'आपके द्वारा दर्ज किया गया टैग अमान्य है या उसकी समय सीमा समाप्त हो चुकी है।';

  @override
  String get whatIsNew => 'नया क्या है?';

  @override
  String get onboardingTitle1 => 'अरे! हम कॉर्टेक्स टीम हैं।';

  @override
  String onboardingDesc1(String userName) {
    return '$userName, आपको यहाँ देखकर बहुत अच्छा लगा। हम कुछ हाई स्कूल के डेवलपर हैं जिन्होंने AI उद्योग के नियमों को नए सिरे से लिखने का फैसला किया है। आपसे मिलकर बहुत अच्छा लगा! तो चलिए एक-दूसरे को बेहतर तरीके से जानते हैं।';
  }

  @override
  String get onboardingTitle2 => 'समस्याएँ बहुत बड़ी थीं।';

  @override
  String get onboardingDesc2 =>
      'एआई क्रांति आई, लेकिन वह दहलीज पर ही अटक गई। ऊँची सदस्यता शुल्क, जटिल प्लेटफ़ॉर्म, निजता का हनन करने वाले और एआई तक पहुँच को अवरुद्ध करने वाले... जब तक वे खेल में थे, यह दहलीज कभी पार नहीं की जा सकी।';

  @override
  String get onboardingTitle3 => 'हम यूं ही खड़े नहीं रह सकते थे।';

  @override
  String get onboardingDesc3 =>
      'उस सीमा को पार करने के लिए, हमने एक ऐसा प्लेटफ़ॉर्म बनाया है जो शक्तिशाली, सुंदर, अनुकूलन योग्य, उपयोग में आसान, पूरी तरह से पारदर्शी है, ऑनलाइन और ऑफलाइन दोनों तरह से काम करता है, और आपका डेटा सिर्फ़ आपके डिवाइस पर ही रखता है। हमने यह शक्ति वापस उसी को दी है जहाँ इसकी ज़िम्मेदारी है: आपको।';

  @override
  String get onboardingTitle4 => 'यह कभी आसान नहीं था.';

  @override
  String get onboardingDesc4 =>
      'हमें दर्जनों बार अस्वीकार किया गया, कई बार निलंबित किया गया, झूठी चेतावनियाँ मिलीं, और दर्जनों बार अपना ब्रांड बदलना पड़ा। इन सबके बावजूद, हमें बताया गया कि यह संभव नहीं है। लेकिन हमने कभी हार नहीं मानी, यह मानते हुए कि यह परियोजना सिर्फ़ हमारी नहीं, बल्कि सभी की है। और इसीलिए हम यहाँ हैं।';

  @override
  String get onboardingFinalTitle => 'यह क्रांति का समय है.';

  @override
  String get onboardingFinalDescription =>
      'अगर आप यह स्क्रीन देख रहे हैं, तो इसकी वजह यह है कि हमने हार नहीं मानी। और हमारा हार मानने का कोई इरादा नहीं है। आइए, हम सब मिलकर AI क्रांति को दुनिया तक पहुँचाएँ। इस कहानी का हिस्सा बनने के लिए...';

  @override
  String get onboardingFinalQuestion => 'क्या आप तैयार हैं?';

  @override
  String get onboardingFinalButton => 'हाँ!';

  @override
  String get dude => 'दोस्त';

  @override
  String get swipeToContinue => 'जारी रखने के लिए स्वाइप करें';

  @override
  String get cacheIsNotUpToDate =>
      'आपका Play Store कैश अपडेट नहीं है। कृपया Play Store ऐप बंद करके दोबारा खोलें, या अपना डिवाइस रीस्टार्ट करें।';

  @override
  String get continueAsGuest => 'खाता बनाए बिना जारी रखें';

  @override
  String get guestModeWarning =>
      'सर्वोत्तम सेवा गुणवत्ता सुनिश्चित करने के लिए अतिथि मोड में सीमित सुविधाएँ हैं।';

  @override
  String get anonymousEntity => 'अनाम संस्था';

  @override
  String get upgradeAccountTitle => 'अपना खाता पूरा करें';

  @override
  String get upgradeAccountDescription =>
      'अधिक सीमाओं को अनलॉक करने के लिए एक खाता बनाएं।';

  @override
  String get createAccount => 'खाता बनाएं';

  @override
  String get accountLinkedSuccess => 'खाता सफलतापूर्वक बनाया गया!';

  @override
  String get continueWithApple => 'Apple के साथ जारी रखें';

  @override
  String get guest => 'अतिथि';

  @override
  String get betterWithAnAccount => 'यह अनुभाग एक खाते के साथ बेहतर है!';

  @override
  String get restorePurchases => 'खरीदारी वापस लौटाएं';

  @override
  String get restoringPurchases => 'Checking purchases…';

  @override
  String get restorePurchasesSignInRequired =>
      'Sign in to Cortex before restoring purchases.';

  @override
  String get restorePurchasesNoResults =>
      'No previous purchases were found for this store account.';

  @override
  String annualTotalDescription(Object price) {
    return '$price/वर्ष, वार्षिक बिल';
  }

  @override
  String equivalentMonthlyDescription(Object price) {
    return 'लगभग $price/माह';
  }

  @override
  String get confirmDownloadTitle => 'क्या आप वाकई डाउनलोड करना चाहते हैं?';

  @override
  String downloadSizeDisclosure(Object size) {
    return 'यह मॉडल लगभग $size स्थान घेरेगा।';
  }

  @override
  String get emulatorModeWarning => 'एमुलेटर मोड में यह सुविधा निष्क्रिय है।';

  @override
  String get newChat => 'नई चैट';

  @override
  String get variants => 'वेरिएंट';

  @override
  String get variantsDescription =>
      'वेरिएंट एक ही एआई परिवार के अलग-अलग संस्करण हैं। मुख्य कार्ड पर टैप करने पर हम स्वचालित रूप से सबसे अच्छा विकल्प चुन लेते हैं, लेकिन यदि आप चाहें तो यहां से मैन्युअल रूप से एक विशिष्ट विकल्प भी चुन सकते हैं!';

  @override
  String get fluxChatTitle => 'फ्लक्स चैट';

  @override
  String get fluxChatDescription =>
      'फ्लक्स चैट अस्थायी चैट होती हैं और आपके डिवाइस पर सेव नहीं होती हैं।';

  @override
  String get alwaysBest => 'हमेशा सर्वश्रेष्ठ';

  @override
  String get featuresTitle => 'विशेषताएँ';

  @override
  String get useOfflineDescription => 'इंटरनेट कनेक्शन के बिना निजी चैट करें।';

  @override
  String get featureReasoning => 'गहरी सोच';

  @override
  String get featureReasoningDescription =>
      'डीप थिंकिंग मोड में, एआई कार्यों को अपनी सर्वोत्तम क्षमता के अनुसार पूरा करने के लिए आंतरिक रूप से उन पर विचार करता है।';

  @override
  String get featureCreateImageTitle => 'चित्र बनाएं';

  @override
  String get featureCreateImageDescription => 'टेक्स्ट से एआई आर्ट बनाएं।';

  @override
  String get featureCreateAudioTitle => 'Create Audio';

  @override
  String get featureCreateAudioDescription =>
      'Generate sounds or voice from text.';

  @override
  String get featureCreateVideoTitle => 'वीडियो बनाएं';

  @override
  String get featureCreateVideoDescription => 'टेक्स्ट से वीडियो बनाएं।';

  @override
  String get featureStudyTitle => 'अध्ययन और सीखना';

  @override
  String get featureStudyDescription => 'स्पष्टीकरण और सारांश प्राप्त करें।';

  @override
  String get featureQuizzesTitle => 'प्रश्नोत्तरी';

  @override
  String get featureQuizzesDescription => 'अपने ज्ञान का परीक्षण करें।';

  @override
  String get featureExploreDescription => 'सभी उपलब्ध मॉडलों को देखें।';

  @override
  String get myPlan => 'मेरी योजना';

  @override
  String welcomeOfferBadge(String time) {
    return 'स्वागत प्रस्ताव • $time';
  }

  @override
  String exclusiveOfferBadge(Object time) {
    return 'विशेष ऑफर • $time';
  }

  @override
  String get attachmentSheetTitle => 'संलग्नक';

  @override
  String get actionCamera => 'कैमरा';

  @override
  String get actionGallery => 'गैलरी';

  @override
  String get actionFile => 'फ़ाइल';

  @override
  String get listening => 'सुन रहा है';

  @override
  String get voiceConnecting => 'Connecting to microphone';

  @override
  String get voiceSpeaking => 'Speaking';

  @override
  String get voiceUnavailable => 'Microphone unavailable';

  @override
  String get defaultViewTitle => 'क्या चल रहा है?';

  @override
  String get defaultViewDescription =>
      'कॉर्टेक्स सैकड़ों एआई मॉडल, ऑफलाइन क्षमताओं, डायनामिक चैट और बहुत कुछ के साथ हमेशा आपके साथ है।';

  @override
  String get speakTheMessage => 'Speak The Message';

  @override
  String get invalidUsernameFormat =>
      'उपयोगकर्ता नाम का प्रारूप अमान्य है। 3-20 अक्षर, अंक या . - _ का उपयोग करें।';

  @override
  String get exclusiveOffer => 'विशेष ऑफर';

  @override
  String get claimOffer => 'ऑफर का उपयोग करें';

  @override
  String get continueInOfflineMode => 'ऑफ़लाइन मोड में जारी रखें';

  @override
  String get voiceModeInformation =>
      'कॉर्टेक्स आपके डेटा को पूरी तरह से डिवाइस पर ही सुरक्षित रखता है, यहां तक कि वॉइस चैट मोड में भी; निर्बाध बातचीत का आनंद लें!';

  @override
  String get flowModeDescription =>
      'फ्लो मोड में, बुद्धिमत्ताएँ आपस में बहस करती हैं; आप या तो आराम से बैठकर सुन सकते हैं या फिर चर्चा में शामिल हो सकते हैं!';

  @override
  String get thought => 'सोचा';

  @override
  String get agentRed => 'Red';

  @override
  String get agentBlue => 'Blue';

  @override
  String get agentGreen => 'Green';

  @override
  String get agentYellow => 'Yellow';

  @override
  String get agentPurple => 'Purple';

  @override
  String get flowMode => 'प्रवाह मोड';

  @override
  String get premium => 'अधिमूल्य';

  @override
  String get workInProgress => 'काम जारी है';

  @override
  String flowModeContextParams(String agentName, String previousResponse) {
    return 'कॉर्टेक्स फ्लो मोड ($agentName). पिछला: $previousResponse';
  }

  @override
  String get toolReadDocumentDescription =>
      'अपलोड किए गए दस्तावेज़ों से पाठ सामग्री पढ़ें और निकालें। PDF, Word (DOCX), Excel (XLSX), PowerPoint (PPTX) और OpenDocument प्रारूपों का समर्थन करता है। इसका उपयोग तब करें जब उपयोगकर्ता ने कोई दस्तावेज़ फ़ाइल संलग्न की हो।';

  @override
  String get toolReadDocumentIndexParam =>
      'पढ़ने के लिए संलग्न दस्तावेज़ का सूचकांक (0-आधारित)। आमतौर पर पहले दस्तावेज़ के लिए 0।';

  @override
  String get toolStockDescription =>
      'शेयरों (जैसे AAPL, THYAO.IS) और क्रिप्टोकरेंसी (जैसे BTC-USD) के लिए वर्तमान मूल्य और इतिहास प्राप्त करें।';

  @override
  String get toolStockSymbolParam =>
      'टिकर प्रतीक (उदाहरण के लिए AAPL, THYAO.IS, BTC-USD)।';

  @override
  String get toolWeatherDescription =>
      'किसी विशिष्ट शहर का वर्तमान मौसम जानें।';

  @override
  String get toolWeatherCityParam =>
      'शहर का नाम (उदाहरण के लिए लंदन, इस्तांबुल)।';

  @override
  String get toolPythonDescription =>
      'पाइथन कोड को एक सुरक्षित सैंडबॉक्स में निष्पादित करें।';

  @override
  String get toolPythonCodeParam => 'निष्पादित किया जाने वाला पायथन कोड।';

  @override
  String get toolCalculateDescription => 'एक गणितीय व्यंजक का मूल्यांकन कीजिए।';

  @override
  String get toolCalculateExpressionParam =>
      'गणितीय व्यंजक (उदाहरण के लिए \'3 + 4 * 2\')।';

  @override
  String get toolChartDescription =>
      'एक चार्ट/ग्राफ विज़ुअलाइज़ेशन तैयार करें।';

  @override
  String get toolChartTypeParam =>
      'चार्ट का प्रकार: बार चार्ट, लाइन चार्ट या पाई चार्ट।';

  @override
  String get toolChartLabelsParam => 'चार्ट अक्षों या खंडों के लिए लेबल।';

  @override
  String get toolChartDataParam => 'चार्ट के लिए संख्यात्मक डेटा मान।';

  @override
  String get toolChartLabelParam => 'चार्ट लेजेंड के लिए डेटासेट लेबल।';

  @override
  String get toolChartTitleParam => 'चार्ट का शीर्षक।';

  @override
  String get openLinkWarningTitle => 'बाह्य लिंक चेतावनी';

  @override
  String get openLinkCancel => 'Cancel';

  @override
  String get openLinkConfirm => 'खुला लिंक';

  @override
  String get webSearchSources => 'सूत्रों का कहना है';

  @override
  String get offlineUse => 'बिना इंटरनेट के उपयोग करें';

  @override
  String get archivedConversations => 'संग्रहित वार्ताएँ';

  @override
  String get noArchivedConversations => 'कोई संग्रहित वार्ता नहीं';

  @override
  String get unarchive => 'संग्रह से हटाएं';

  @override
  String get searching => 'खोज';

  @override
  String get featureWebSearchTitle => 'वेब खोज';

  @override
  String get featureWebSearchDescription => 'वेब पर रीयल-टाइम जानकारी खोजें';

  @override
  String get ragFeatureTitle => 'Documents';

  @override
  String get ragFeatureDescription => 'Chat about your own documents privately';

  @override
  String get ragScreenTitle => 'Document Chat';

  @override
  String get ragAddDocuments => 'Add documents';

  @override
  String get ragEmptyTitle => 'No documents yet';

  @override
  String get ragEmptyDescription =>
      'Add PDF, Word, Excel, PowerPoint or text files to chat about them.';

  @override
  String get ragStatusReady => 'Ready';

  @override
  String get ragStatusIndexing => 'Indexing…';

  @override
  String get ragStatusFailed => 'Failed';

  @override
  String ragSelected(int count) {
    return '$count selected';
  }

  @override
  String get ragEnableChat => 'Enable document chat';

  @override
  String get ragDisableChat => 'Disable document chat';

  @override
  String ragActiveDocs(int count) {
    return '$count documents';
  }

  @override
  String get ragNoSelectionHint => 'Select documents to chat about';

  @override
  String get ragDeleteConfirm => 'Delete this document from the library?';

  @override
  String get ragFileTooBig => 'This file is larger than 10 MB.';

  @override
  String get ragUnsupportedType => 'This file type is not supported.';

  @override
  String get ragAddedToChat => 'Added to document chat';

  @override
  String get clearMemory => 'मेमोरी साफ़ करें';

  @override
  String get clearMemoryConfirm =>
      'क्या आप वाकई अपनी याददाश्त मिटाना चाहते हैं?';

  @override
  String get personalization => 'वैयक्तिकरण';

  @override
  String get personalizationDescription =>
      'अपने असिस्टेंट को अपनी ज़रूरतों के हिसाब से कस्टमाइज़ करें। इसकी प्रतिक्रियाओं, व्यवहार और लहजे को अपनी पसंद के अनुसार ढालें।';

  @override
  String get memoryTitle => 'याद';

  @override
  String get memoryDescription => 'एआई आपको इस तरह पहचानता है।';

  @override
  String get noMemoryYet => 'अभी तक कोई यादें स्थापित नहीं हुई हैं';

  @override
  String get memoryLimitReached => 'मेमोरी सीमा तक पहुँच गया';

  @override
  String get memoryUpdated => 'Memory updated';

  @override
  String get intelligenceTitle => 'बुद्धिमत्ता';

  @override
  String get intelligenceDescription => 'एआई आपसे इस तरह संवाद करते हैं।';

  @override
  String get customInstructionHint => 'अपने निर्देश यहां दर्ज करें';

  @override
  String openLinkWarningMessage(String url) {
    return 'आप निम्नलिखित बाहरी लिंक खोलने वाले हैं:\\n\\n$url\\n\\nक्या आप आगे बढ़ना चाहते हैं?';
  }

  @override
  String get featureAudioRecognitionTitle => 'ऑडियो पहचान';

  @override
  String get featureAudioRecognitionDescription =>
      'यह मॉडल ऑडियो या भाषण को समझ और संसाधित कर सकता है।';

  @override
  String get featureVideoRecognitionTitle => 'वीडियो पहचान';

  @override
  String get featureVideoRecognitionDescription =>
      'यह मॉडल आपकी फाइलों या कैमरे से प्राप्त वीडियो का विश्लेषण और समझ सकता है।';

  @override
  String get featureImageRecognitionTitle => 'छवि पहचान';

  @override
  String get featureImageRecognitionDescription =>
      'यह मॉडल तस्वीरों या छवियों का विश्लेषण और उन्हें समझ सकता है।';

  @override
  String get featureToolUseTitle => 'उपकरण का उपयोग';

  @override
  String get featureToolUseDescription =>
      'यह मॉडल कार्यों को पूरा करने के लिए बाहरी उपकरणों का बुद्धिमानी से उपयोग कर सकता है।';

  @override
  String get videoModels => 'Video Models';

  @override
  String get imageModels => 'Image Models';

  @override
  String get audioModels => 'Audio Models';

  @override
  String get mediaTypeImage => 'छवि';

  @override
  String get mediaTypeVideo => 'वीडियो';

  @override
  String get mediaTypeAudio => 'ऑडियो फ़ाइल';

  @override
  String defaultSeriesDescription(String seriesName) {
    return '$seriesName एक उन्नत बुद्धिमत्ता है जो Cortex पर उच्च प्रदर्शन दिखाती है।';
  }

  @override
  String defaultModelDescription(String modelName) {
    return '$modelName Cortex पारिस्थितिकी तंत्र में एकीकृत एक उच्च-प्रदर्शन कृत्रिम बुद्धिमत्ता है। जटिल कार्यों की एक विस्तृत विविधता को जीतने के लिए डिज़ाइन किया गया, यह अत्यधिक विश्वसनीय और कुशल प्रसंस्करण क्षमता प्रदान करता है। त्वरित प्रतिक्रिया समय और उन्नत विश्लेषणात्मक शक्ति प्रदान करके, यह आपकी दैनिक उत्पादकता को काफी बढ़ाता है। Cortex के सुरक्षित स्थानीय बुनियादी ढांचे पर निर्बाध रूप से काम करते हुए, यह मॉडल रचनात्मक बुद्धिशीलता से लेकर गहरे तकनीकी विश्लेषण तक, कई कार्यों में आपकी सहायता कर सकता है। आज ही इसकी पूरी क्षमता की खोज शुरू करें।';
  }

  @override
  String get guestLimitBottomSheetTitle =>
      'क्या आप कॉर्टेक्स की बुद्धिमत्ता से प्रभावित हैं?';

  @override
  String get guestLimitBottomSheetText =>
      'और भी अधिक बुद्धिमान लोगों के साथ काम करें, अधिक सामग्री तैयार करें, अधिक चैट करें और बहुत कुछ करें...';

  @override
  String get arts => 'कला';

  @override
  String get noArt => 'कोई कला नहीं';

  @override
  String get noArtDescription =>
      'कोई कलाकृति नहीं है; अब चित्र, वीडियो, ऑडियो और सभी प्रकार की सामग्री बनाकर गैlery को भरने का समय है!';

  @override
  String get videoPremiumWarning =>
      'वीडियो बनाने के लिए आपको अल्ट्रा सब्सक्रिप्शन की आवश्यकता है, अभी अपग्रेड करें और सहजता का अनुभव करें!';

  @override
  String get fallbackInfoPanelText =>
      'हमारे सर्वर में कुछ सुधार किए जा रहे हैं, इसलिए प्रतिक्रिया आपके द्वारा विशेष रूप से चुने गए AI के बजाय कॉर्टेक्स के डायनामिक चैट द्वारा उत्पन्न हुई है। प्रक्रिया पूरी होने तक आपके सहयोग के लिए धन्यवाद!';

  @override
  String get falOfflineMessage =>
      'हमारे सर्वर में कुछ सुधार कार्य चल रहे हैं, इसलिए यह इंटेलिजेंस सेवा फिलहाल उपलब्ध नहीं है। सुधार प्रक्रिया पूरी होने तक आपके सहयोग के लिए धन्यवाद!';

  @override
  String get errorInsufficientStorage =>
      'इस मॉडल को डाउनलोड करने के लिए पर्याप्त भंडारण स्थान उपलब्ध नहीं है।';

  @override
  String get backgroundChatNotificationTitle => 'चैट पर वापस!';

  @override
  String get benefitVideoGeneration => 'वीडियो जनरेशन';

  @override
  String get freeOffer => 'निःशुल्क ऑफ़र';

  @override
  String trialMonthlyDescription(String days, String price) {
    return 'पहले $days दिन मुफ्त, फिर $price/माह';
  }

  @override
  String trialAnnualDescription(String days, String price) {
    return 'पहले $days दिन मुफ्त, फिर $price/वर्ष';
  }

  @override
  String freePlan(String plan) {
    return 'मुफ़्त $plan!';
  }

  @override
  String get pinLimitReached => 'आप अधिकतम 3 चैट पिन कर सकते हैं।';

  @override
  String get categoryAll => 'All';

  @override
  String get categoryFree => 'Free';

  @override
  String get categoryPremium => 'Premium';

  @override
  String get categoryVideo => 'Video';

  @override
  String get categoryPhoto => 'Photo';

  @override
  String get categoryMasculine => 'Masculine';

  @override
  String get categoryFeminine => 'Feminine';

  @override
  String get categoryInanimate => 'Inanimate';

  @override
  String get voiceSelection => 'AI Voice';

  @override
  String get voiceSelectionDescription =>
      'Choose the voice Cortex speaks with in voice mode.';

  @override
  String get voiceDefaultOption => 'Default';

  @override
  String get voicePreview => 'Play sample';

  @override
  String get voicePreviewText =>
      'Hello, I am Cortex. How can I help you today?';

  @override
  String get voicePreviewFailed =>
      'Could not play the sample. Check your connection or balance.';

  @override
  String get voiceMale => 'Male voices';

  @override
  String get voiceFemale => 'Female voices';

  @override
  String get premiumChatGateTitle => 'और सुविधाएँ अनलॉक करें';

  @override
  String get premiumChatGateDescription =>
      'इस शक्तिशाली AI मॉडल और अन्य सुविधाओं का उपयोग करने के लिए Cortex Premium में अपग्रेड करें।';

  @override
  String get premiumChatGateCta => 'Premium से जुड़ें';

  @override
  String get testPurchaseTitle => 'टेस्ट खरीदारी';

  @override
  String get testPurchaseBadge => 'टेस्ट';

  @override
  String testPurchaseNotice(String plan, String duration) {
    return 'परीक्षण के लिए अनुकरणित भुगतान — कोई वास्तविक शुल्क नहीं लिया जाएगा। यह $duration के लिए $plan एक्सेस देता है।';
  }

  @override
  String get testPurchaseConfirm => 'टेस्ट खरीदारी पूरी करें';

  @override
  String testDurationMinutes(int minutes) {
    return '$minutes मिनट';
  }

  @override
  String get testModeInfo =>
      'टेस्ट मोड: खरीदारी अनुकरणित हैं और अल्पकालिक टेस्ट अधिकार देती हैं — वास्तविक बिलिंग शामिल नहीं है।';

  @override
  String get testSubscriptionManage => 'टेस्ट सदस्यता रद्द करें';

  @override
  String get testPurchaseSuccess => 'टेस्ट सदस्यता अब सक्रिय है।';

  @override
  String get testPurchaseRevoked => 'टेस्ट सदस्यता रद्द कर दी गई।';

  @override
  String testPurchaseError(String message) {
    return 'टेस्ट खरीदारी विफल: $message';
  }

  @override
  String get generationImageLabel => 'चित्र बनाया जा रहा है';

  @override
  String get generationVideoLabel => 'वीडियो बनाया जा रहा है';

  @override
  String get generationAudioLabel => 'ऑडियो बनाया जा रहा है';

  @override
  String get generationDocumentLabel => 'दस्तावेज़ बनाया जा रहा है';

  @override
  String creditWarningFreeDecliningMessage(String renewalTime) {
    return 'आज के आपके मुफ़्त क्रेडिट खत्म हो गए हैं, जवाब आसान हो सकते हैं। ये $renewalTime में नवीनीकृत होंगे। बेहतरीन बुद्धिमत्ता के लिए अपग्रेड करें।';
  }

  @override
  String creditWarningPaidUpgradeMessage(String renewalTime) {
    return 'आपके क्रेडिट कम हो रहे हैं, जवाब आसान हो सकते हैं। ये $renewalTime में नवीनीकृत होंगे। ज़्यादा उपयोग के लिए अपना प्लान अपग्रेड करें।';
  }

  @override
  String creditWarningUltraMessage(String renewalTime) {
    return 'आप अपनी उपयोग सीमा के पास पहुँच रहे हैं, जवाब आसान हो सकते हैं। यह $renewalTime में नवीनीकृत होगी।';
  }

  @override
  String creditWarningExhaustedMessage(String renewalTime) {
    return 'आपने आज के सारे क्रेडिट इस्तेमाल कर लिए। ये $renewalTime में नवीनीकृत होंगे। बिना सीमा जारी रखने के लिए अपग्रेड करें।';
  }

  @override
  String creditWarningUltraExhaustedMessage(String renewalTime) {
    return 'आप आज की उपयोग सीमा तक पहुँच गए हैं। यह $renewalTime में नवीनीकृत होगी।';
  }

  @override
  String creditRenewalDurationHour(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString घंटे',
      one: '$countString घंटा',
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
      other: '$countString मिनट',
      one: '$countString मिनट',
    );
    return '$_temp0';
  }

  @override
  String voiceTimeRemaining(String time) {
    return 'Voice time left: $time';
  }

  @override
  String get voiceDailyLimitReached =>
      'You\'ve used today\'s voice time. It renews after midnight.';

  @override
  String get offlineSetupWelcome => 'Would you like to use Cortex offline?';

  @override
  String get offlineSetupWelcomeBody =>
      'Download a model once, then chat on your device without an internet connection. Your messages stay on your device. Online search and cloud media generation still need internet.';

  @override
  String get offlineSetupChoiceTitle => 'Your own local Cortex';

  @override
  String get offlineSetupChoiceBody =>
      'Cortex offers a broad catalogue of offline models. Continue to let us recommend a suitable free model for your device. With Plus, you can choose a specific intelligence from the catalogue.';

  @override
  String get offlineSetupChooseSpecific => 'Choose an intelligence';

  @override
  String get offlineSetupContinue => 'Continue';

  @override
  String get offlineSetupChecking => 'Checking your device';

  @override
  String get offlineSetupCheckingBody =>
      'We are checking available memory and storage and comparing the catalogue requirements. No model is downloaded until you confirm.';

  @override
  String get offlineSetupReadyTitle => 'Ready for offline chat';

  @override
  String get offlineSetupReadyBody =>
      'This recommendation leaves room for your device to keep running smoothly. Download it now, then tap Use Offline when it is ready. You can close this panel while the download continues.';

  @override
  String get offlineSetupNoMatch =>
      'We could not safely recommend a model with the available device and catalogue information. Open Offline Models to review the options manually.';

  @override
  String get featureCreateMusicTitle => 'Create Music';

  @override
  String get featureCreateMusicDescription =>
      'Describe the style, mood, duration and lyrics you want. Generate music with a compatible music model, then listen and share it. Uses your media credits.';

  @override
  String get musicGenerationUnavailable =>
      'No compatible music generator is available in the current catalogue. Please try again later. No music request was sent.';

  @override
  String get tasksTitle => 'Tasks';

  @override
  String get tasksIntro => 'Keep the things on your mind in one place.';

  @override
  String get tasksEmptyTitle => 'Nothing on your list yet';

  @override
  String get tasksEmptyBody => 'Add a task and get it off your mind.';

  @override
  String get taskNewTitle => 'New task';

  @override
  String get taskInputHint => 'What needs doing?';

  @override
  String get taskReminderAdd => 'Add reminder';

  @override
  String get taskReminderPermissionNeeded =>
      'Task saved; notification permission is needed for its reminder.';

  @override
  String get taskReminderMayBeDelayed =>
      'रिमाइंडर सहेजा गया। सटीक अलार्म की अनुमति बंद होने के कारण Android सूचना में देरी कर सकता है।';

  @override
  String get examReminderSuggestion =>
      'Would you like a reminder to follow up on this?';

  @override
  String get examReminderAction => 'Set reminder';

  @override
  String get examReminderTaskTitle => 'Follow up on this';

  @override
  String get examReminderNotification => 'Time to follow up';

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
  String get dataSyncStateDisabled => 'Off';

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
  String get dataSyncSectionStorage => 'Storage';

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
  String get dataSyncCatDocuments => 'Documents';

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
  String get dataSyncDisableTitle => 'Turn off cloud sync?';

  @override
  String get dataSyncDisableBody =>
      'What should happen to the chats already stored in the cloud?';

  @override
  String get dataSyncDisableKeep => 'Keep the cloud copy';

  @override
  String get dataSyncDisableDelete => 'Delete the cloud copy';
}
