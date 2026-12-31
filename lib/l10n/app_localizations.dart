import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_az.dart';
import 'app_localizations_cs.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_hu.dart';
import 'app_localizations_id.dart';
import 'app_localizations_it.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_nl.dart';
import 'app_localizations_no.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_sv.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
    Locale('ar'),
    Locale('az'),
    Locale('cs'),
    Locale('de'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('hu'),
    Locale('id'),
    Locale('it'),
    Locale('ja'),
    Locale('ko'),
    Locale('nl'),
    Locale('no'),
    Locale('pt'),
    Locale('ru'),
    Locale('sv'),
    Locale('zh'),
  ];

  /// No description provided for @characterColors.
  ///
  /// In en, this message translates to:
  /// **'Character colors'**
  String get characterColors;

  /// No description provided for @selectedChats.
  ///
  /// In en, this message translates to:
  /// **'Selected chats'**
  String get selectedChats;

  /// No description provided for @duplicateTurn.
  ///
  /// In en, this message translates to:
  /// **'This request was already accepted. It wasn’t sent again.'**
  String get duplicateTurn;

  /// No description provided for @switchCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get switchCamera;

  /// No description provided for @cameraAccessNeeded.
  ///
  /// In en, this message translates to:
  /// **'Allow camera access in Settings.'**
  String get cameraAccessNeeded;

  /// No description provided for @cameraFlash.
  ///
  /// In en, this message translates to:
  /// **'Flash'**
  String get cameraFlash;

  /// No description provided for @cameraMissing.
  ///
  /// In en, this message translates to:
  /// **'No camera found.'**
  String get cameraMissing;

  /// No description provided for @cameraBusy.
  ///
  /// In en, this message translates to:
  /// **'Camera unavailable. Close other camera apps and retry.'**
  String get cameraBusy;

  /// No description provided for @visionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No available model can read this image.'**
  String get visionUnavailable;

  /// No description provided for @chatNotificationReply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get chatNotificationReply;

  /// No description provided for @replaceSystemDraft.
  ///
  /// In en, this message translates to:
  /// **'Replace your current draft and attachments?'**
  String get replaceSystemDraft;

  /// No description provided for @cortexCalls.
  ///
  /// In en, this message translates to:
  /// **'Calls from Cortex'**
  String get cortexCalls;

  /// No description provided for @cortexCallsHint.
  ///
  /// In en, this message translates to:
  /// **'In the app on this device, at most once a week between 10 AM and 8 PM. Quiet hours apply. Cortex can ask about your profile goals.'**
  String get cortexCallsHint;

  /// No description provided for @callIncoming.
  ///
  /// In en, this message translates to:
  /// **'Incoming voice call'**
  String get callIncoming;

  /// No description provided for @callDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get callDecline;

  /// No description provided for @callAnswer.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get callAnswer;

  /// No description provided for @callHello.
  ///
  /// In en, this message translates to:
  /// **'Hi! How are you today?'**
  String get callHello;

  /// No description provided for @callGoals.
  ///
  /// In en, this message translates to:
  /// **'Hi! How are things going with your goals?'**
  String get callGoals;

  /// No description provided for @socialAccountMissing.
  ///
  /// In en, this message translates to:
  /// **'No Vertex account was found. Sign up to continue.'**
  String get socialAccountMissing;

  /// No description provided for @pauseSpeech.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseSpeech;

  /// No description provided for @axonPlugins.
  ///
  /// In en, this message translates to:
  /// **'Plugins'**
  String get axonPlugins;

  /// No description provided for @axonComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get axonComingSoon;

  /// No description provided for @chatImageEditFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t edit the image.'**
  String get chatImageEditFailed;

  /// No description provided for @chatMediaFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t generate the media.'**
  String get chatMediaFailed;

  /// No description provided for @chatServiceBusy.
  ///
  /// In en, this message translates to:
  /// **'The service is busy. Try again shortly.'**
  String get chatServiceBusy;

  /// No description provided for @chatAttachmentsTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Attachments are too large. Choose smaller files.'**
  String get chatAttachmentsTooLarge;

  /// No description provided for @prefGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get prefGeneral;

  /// No description provided for @prefOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get prefOther;

  /// No description provided for @advancedTitle.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advancedTitle;

  /// No description provided for @apiKeysTitle.
  ///
  /// In en, this message translates to:
  /// **'API keys'**
  String get apiKeysTitle;

  /// No description provided for @apiKeysNote.
  ///
  /// In en, this message translates to:
  /// **'Keys are stored securely, only on this device.'**
  String get apiKeysNote;

  /// No description provided for @apiKeysAdd.
  ///
  /// In en, this message translates to:
  /// **'Add key'**
  String get apiKeysAdd;

  /// No description provided for @apiKeysField.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get apiKeysField;

  /// No description provided for @apiKeysAccountId.
  ///
  /// In en, this message translates to:
  /// **'Account ID'**
  String get apiKeysAccountId;

  /// No description provided for @apiKeysWorks.
  ///
  /// In en, this message translates to:
  /// **'Working'**
  String get apiKeysWorks;

  /// No description provided for @apiKeysRejected.
  ///
  /// In en, this message translates to:
  /// **'The provider did not accept this key.'**
  String get apiKeysRejected;

  /// No description provided for @apiKeysUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not check the key. Try again later.'**
  String get apiKeysUnavailable;

  /// No description provided for @apiKeysSave.
  ///
  /// In en, this message translates to:
  /// **'Check and save'**
  String get apiKeysSave;

  /// No description provided for @apiKeysRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this key?'**
  String get apiKeysRemoveConfirm;

  /// No description provided for @prefGuest.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get prefGuest;

  /// No description provided for @prefAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get prefAppearance;

  /// No description provided for @prefSupport.
  ///
  /// In en, this message translates to:
  /// **'Support & about'**
  String get prefSupport;

  /// No description provided for @prefStyle.
  ///
  /// In en, this message translates to:
  /// **'Response style'**
  String get prefStyle;

  /// No description provided for @prefCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom instructions'**
  String get prefCustom;

  /// No description provided for @prefChat.
  ///
  /// In en, this message translates to:
  /// **'Chat & keyboard'**
  String get prefChat;

  /// No description provided for @prefDevice.
  ///
  /// In en, this message translates to:
  /// **'Device & storage'**
  String get prefDevice;

  /// No description provided for @prefFont.
  ///
  /// In en, this message translates to:
  /// **'Chat text size'**
  String get prefFont;

  /// No description provided for @prefLeading.
  ///
  /// In en, this message translates to:
  /// **'Line spacing'**
  String get prefLeading;

  /// No description provided for @prefWrap.
  ///
  /// In en, this message translates to:
  /// **'Wrap code lines'**
  String get prefWrap;

  /// No description provided for @prefAccent.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get prefAccent;

  /// No description provided for @prefMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduce motion'**
  String get prefMotion;

  /// No description provided for @prefContrast.
  ///
  /// In en, this message translates to:
  /// **'Increase contrast'**
  String get prefContrast;

  /// No description provided for @prefKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Show keyboard at launch'**
  String get prefKeyboard;

  /// No description provided for @prefEnter.
  ///
  /// In en, this message translates to:
  /// **'Send with Enter'**
  String get prefEnter;

  /// No description provided for @prefTimes.
  ///
  /// In en, this message translates to:
  /// **'Show message times'**
  String get prefTimes;

  /// No description provided for @prefPlain.
  ///
  /// In en, this message translates to:
  /// **'Copy as plain text'**
  String get prefPlain;

  /// No description provided for @prefFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow replies automatically'**
  String get prefFollow;

  /// No description provided for @prefHaptics.
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get prefHaptics;

  /// No description provided for @prefTone.
  ///
  /// In en, this message translates to:
  /// **'Tone'**
  String get prefTone;

  /// No description provided for @prefLength.
  ///
  /// In en, this message translates to:
  /// **'Answer length'**
  String get prefLength;

  /// No description provided for @prefEmoji.
  ///
  /// In en, this message translates to:
  /// **'Emoji use'**
  String get prefEmoji;

  /// No description provided for @prefStructure.
  ///
  /// In en, this message translates to:
  /// **'Headings and lists'**
  String get prefStructure;

  /// No description provided for @prefEnergy.
  ///
  /// In en, this message translates to:
  /// **'Enthusiasm'**
  String get prefEnergy;

  /// No description provided for @prefAddress.
  ///
  /// In en, this message translates to:
  /// **'Form of address'**
  String get prefAddress;

  /// No description provided for @prefReplyLanguage.
  ///
  /// In en, this message translates to:
  /// **'Response language'**
  String get prefReplyLanguage;

  /// No description provided for @prefRate.
  ///
  /// In en, this message translates to:
  /// **'Device speech speed'**
  String get prefRate;

  /// No description provided for @prefDictation.
  ///
  /// In en, this message translates to:
  /// **'Dictation language'**
  String get prefDictation;

  /// No description provided for @prefRead.
  ///
  /// In en, this message translates to:
  /// **'Speak replies in voice chats'**
  String get prefRead;

  /// No description provided for @prefWifi.
  ///
  /// In en, this message translates to:
  /// **'Download models on Wi-Fi only'**
  String get prefWifi;

  /// No description provided for @prefConfirm.
  ///
  /// In en, this message translates to:
  /// **'Ask before downloads over 100 MB'**
  String get prefConfirm;

  /// No description provided for @prefSpace.
  ///
  /// In en, this message translates to:
  /// **'Default Space tab'**
  String get prefSpace;

  /// No description provided for @prefPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Hide app preview in recent apps'**
  String get prefPrivacy;

  /// No description provided for @prefWifiNeeded.
  ///
  /// In en, this message translates to:
  /// **'Connect to Wi-Fi to download this model.'**
  String get prefWifiNeeded;

  /// No description provided for @prefUnknownSize.
  ///
  /// In en, this message translates to:
  /// **'Unknown size'**
  String get prefUnknownSize;

  /// No description provided for @prefAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get prefAuto;

  /// No description provided for @prefNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get prefNormal;

  /// No description provided for @prefSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get prefSmall;

  /// No description provided for @prefLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get prefLarge;

  /// No description provided for @prefCompact.
  ///
  /// In en, this message translates to:
  /// **'Tight'**
  String get prefCompact;

  /// No description provided for @prefWide.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get prefWide;

  /// No description provided for @prefFormal.
  ///
  /// In en, this message translates to:
  /// **'Formal'**
  String get prefFormal;

  /// No description provided for @prefNatural.
  ///
  /// In en, this message translates to:
  /// **'Natural'**
  String get prefNatural;

  /// No description provided for @prefFriendly.
  ///
  /// In en, this message translates to:
  /// **'Friendly'**
  String get prefFriendly;

  /// No description provided for @prefBrief.
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get prefBrief;

  /// No description provided for @prefBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get prefBalanced;

  /// No description provided for @prefDetailed.
  ///
  /// In en, this message translates to:
  /// **'Detailed'**
  String get prefDetailed;

  /// No description provided for @prefNever.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get prefNever;

  /// No description provided for @prefLess.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get prefLess;

  /// No description provided for @prefMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get prefMore;

  /// No description provided for @prefOften.
  ///
  /// In en, this message translates to:
  /// **'Often'**
  String get prefOften;

  /// No description provided for @prefInformal.
  ///
  /// In en, this message translates to:
  /// **'Informal'**
  String get prefInformal;

  /// No description provided for @prefPolite.
  ///
  /// In en, this message translates to:
  /// **'Polite'**
  String get prefPolite;

  /// No description provided for @prefAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get prefAll;

  /// No description provided for @prefPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get prefPreview;

  /// No description provided for @prefSampleShort.
  ///
  /// In en, this message translates to:
  /// **'Study for 25 minutes.'**
  String get prefSampleShort;

  /// No description provided for @prefSample.
  ///
  /// In en, this message translates to:
  /// **'Pick a topic. Study for 25 minutes, then take a short break.'**
  String get prefSample;

  /// No description provided for @prefSampleLong.
  ///
  /// In en, this message translates to:
  /// **'Pick one topic and silence notifications. Study for 25 minutes, take a short break and explain what you learned in your own words.'**
  String get prefSampleLong;

  /// No description provided for @prefFriendlyIntro.
  ///
  /// In en, this message translates to:
  /// **'Let’s start together.'**
  String get prefFriendlyIntro;

  /// No description provided for @prefFormalIntro.
  ///
  /// In en, this message translates to:
  /// **'Suggested approach'**
  String get prefFormalIntro;

  /// No description provided for @prefEnterHint.
  ///
  /// In en, this message translates to:
  /// **'On a physical keyboard, use Shift + Enter for a new line.'**
  String get prefEnterHint;

  /// No description provided for @prefMemoryHint.
  ///
  /// In en, this message translates to:
  /// **'What should Cortex remember about you?'**
  String get prefMemoryHint;

  /// No description provided for @prefInstructionsHint.
  ///
  /// In en, this message translates to:
  /// **'How should Cortex respond?'**
  String get prefInstructionsHint;

  /// No description provided for @prefExampleMemory.
  ///
  /// In en, this message translates to:
  /// **'I am learning English. I like examples from everyday life.'**
  String get prefExampleMemory;

  /// No description provided for @prefExampleCustom.
  ///
  /// In en, this message translates to:
  /// **'Start with a short summary, then give an example.'**
  String get prefExampleCustom;

  /// No description provided for @prefNewMemory.
  ///
  /// In en, this message translates to:
  /// **'Add a memory'**
  String get prefNewMemory;

  /// No description provided for @prefEditMemory.
  ///
  /// In en, this message translates to:
  /// **'Edit memory'**
  String get prefEditMemory;

  /// No description provided for @prefVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get prefVoice;

  /// No description provided for @prefAutoVoiceHint.
  ///
  /// In en, this message translates to:
  /// **'Applies to one-on-one voice chats. Flow keeps its own voices.'**
  String get prefAutoVoiceHint;

  /// No description provided for @prefNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get prefNeutral;

  /// No description provided for @prefBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get prefBlue;

  /// No description provided for @prefGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get prefGreen;

  /// No description provided for @prefPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get prefPurple;

  /// No description provided for @prefOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get prefOrange;

  /// No description provided for @prefReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get prefReset;

  /// No description provided for @prefDownloadHint.
  ///
  /// In en, this message translates to:
  /// **'Applies to new downloads. Your device may still require confirmation.'**
  String get prefDownloadHint;

  /// No description provided for @welcomeIntro.
  ///
  /// In en, this message translates to:
  /// **'Hi, I’m Cortex! I bring AI models together and use their powers, just like Doctor Doom, haha!'**
  String get welcomeIntro;

  /// No description provided for @welcomeInvite.
  ///
  /// In en, this message translates to:
  /// **'But first, let’s get to know each other.'**
  String get welcomeInvite;

  /// No description provided for @welcomeHeading.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Cortex!'**
  String get welcomeHeading;

  /// No description provided for @welcomeAccount.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your Vertex account.'**
  String get welcomeAccount;

  /// No description provided for @welcomeLegal.
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to the Terms of Service and Privacy Policy.'**
  String get welcomeLegal;

  /// No description provided for @featureImageShort.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get featureImageShort;

  /// No description provided for @featureVideoShort.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get featureVideoShort;

  /// No description provided for @featureMusicShort.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get featureMusicShort;

  /// No description provided for @featureVoiceShort.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get featureVoiceShort;

  /// No description provided for @spaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get spaceTitle;

  /// No description provided for @spaceSuggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get spaceSuggested;

  /// No description provided for @spaceFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get spaceFavorites;

  /// No description provided for @spaceSearch.
  ///
  /// In en, this message translates to:
  /// **'Search Space'**
  String get spaceSearch;

  /// No description provided for @spaceEmpty.
  ///
  /// In en, this message translates to:
  /// **'Local files you send and create in chats appear here.'**
  String get spaceEmpty;

  /// No description provided for @spaceNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'Press and hold a file to add it to favorites.'**
  String get spaceNoFavorites;

  /// No description provided for @spaceNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching files'**
  String get spaceNoMatches;

  /// No description provided for @spaceHide.
  ///
  /// In en, this message translates to:
  /// **'Remove from Space'**
  String get spaceHide;

  /// No description provided for @spaceHidden.
  ///
  /// In en, this message translates to:
  /// **'Removed from Space. The file is still on your device.'**
  String get spaceHidden;

  /// No description provided for @spaceUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get spaceUndo;

  /// No description provided for @spaceFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get spaceFavorite;

  /// No description provided for @spaceUnfavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get spaceUnfavorite;

  /// No description provided for @spaceRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get spaceRefresh;

  /// No description provided for @spaceRecent.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get spaceRecent;

  /// No description provided for @spaceName.
  ///
  /// In en, this message translates to:
  /// **'By name'**
  String get spaceName;

  /// No description provided for @spaceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This file is no longer available.'**
  String get spaceUnavailable;

  /// No description provided for @spaceMore.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get spaceMore;

  /// No description provided for @spaceOpen.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get spaceOpen;

  /// No description provided for @benefitMoreVoiceChat.
  ///
  /// In en, this message translates to:
  /// **'More voice chat'**
  String get benefitMoreVoiceChat;

  /// Localized time context injected into all model system prompts.
  ///
  /// In en, this message translates to:
  /// **'\n\nCurrent date and time: {formattedTime}.'**
  String systemTimeInfo(String formattedTime);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @branch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get branch;

  /// No description provided for @locked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get locked;

  /// No description provided for @languageModels.
  ///
  /// In en, this message translates to:
  /// **'Language Models'**
  String get languageModels;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @lightTheme.
  ///
  /// In en, this message translates to:
  /// **'Light theme'**
  String get lightTheme;

  /// No description provided for @darkTheme.
  ///
  /// In en, this message translates to:
  /// **'Dark theme'**
  String get darkTheme;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @bestValue.
  ///
  /// In en, this message translates to:
  /// **'Best Value'**
  String get bestValue;

  /// No description provided for @selected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get selected;

  /// No description provided for @descriptionSection.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionSection;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchHint;

  /// No description provided for @messageHint.
  ///
  /// In en, this message translates to:
  /// **'Ask anything'**
  String get messageHint;

  /// No description provided for @messageHintShort.
  ///
  /// In en, this message translates to:
  /// **'Ask'**
  String get messageHintShort;

  /// No description provided for @messageCopied.
  ///
  /// In en, this message translates to:
  /// **'Message copied to clipboard.'**
  String get messageCopied;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @systemInfo.
  ///
  /// In en, this message translates to:
  /// **'System Information'**
  String get systemInfo;

  /// No description provided for @deviceMemory.
  ///
  /// In en, this message translates to:
  /// **'Device Memory: {memory} GB'**
  String deviceMemory(Object memory);

  /// No description provided for @memory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get memory;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @freeStorage.
  ///
  /// In en, this message translates to:
  /// **'Free Storage'**
  String get freeStorage;

  /// No description provided for @totalStorage.
  ///
  /// In en, this message translates to:
  /// **'Total Storage'**
  String get totalStorage;

  /// No description provided for @usedStorage.
  ///
  /// In en, this message translates to:
  /// **'Used Storage'**
  String get usedStorage;

  /// No description provided for @totalMemory.
  ///
  /// In en, this message translates to:
  /// **'Total Memory'**
  String get totalMemory;

  /// No description provided for @usedMemory.
  ///
  /// In en, this message translates to:
  /// **'Used Memory'**
  String get usedMemory;

  /// No description provided for @modelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get modelsTitle;

  /// No description provided for @localModels.
  ///
  /// In en, this message translates to:
  /// **'Local Models'**
  String get localModels;

  /// No description provided for @selectGGUFFile.
  ///
  /// In en, this message translates to:
  /// **'Select GGUF File'**
  String get selectGGUFFile;

  /// No description provided for @errorGGUF.
  ///
  /// In en, this message translates to:
  /// **'Please select a file in GGUF format only.'**
  String get errorGGUF;

  /// No description provided for @myModels.
  ///
  /// In en, this message translates to:
  /// **'My Models'**
  String get myModels;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @modelProducer.
  ///
  /// In en, this message translates to:
  /// **'Producer: {producer}'**
  String modelProducer(Object producer);

  /// No description provided for @modelDescription.
  ///
  /// In en, this message translates to:
  /// **'{description}'**
  String modelDescription(Object description);

  /// Generic fallback label shown in the model selector button when no specific model is chosen.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get modelLabel;

  /// No description provided for @editConversationTitle.
  ///
  /// In en, this message translates to:
  /// **'Change title'**
  String get editConversationTitle;

  /// No description provided for @newTitle.
  ///
  /// In en, this message translates to:
  /// **'New Title'**
  String get newTitle;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @noConversationsMessage.
  ///
  /// In en, this message translates to:
  /// **'No conversations, start chatting!'**
  String get noConversationsMessage;

  /// No description provided for @startChat.
  ///
  /// In en, this message translates to:
  /// **'Start a chat'**
  String get startChat;

  /// No description provided for @noChats.
  ///
  /// In en, this message translates to:
  /// **'No Chats'**
  String get noChats;

  /// No description provided for @noStarredChats.
  ///
  /// In en, this message translates to:
  /// **'Pinned chats'**
  String get noStarredChats;

  /// No description provided for @noStarredChatsMessage.
  ///
  /// In en, this message translates to:
  /// **'No pinned chats yet'**
  String get noStarredChatsMessage;

  /// No description provided for @starConversation.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get starConversation;

  /// No description provided for @unstarConversation.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unstarConversation;

  /// No description provided for @renameConversation.
  ///
  /// In en, this message translates to:
  /// **'Change title'**
  String get renameConversation;

  /// No description provided for @conversationName.
  ///
  /// In en, this message translates to:
  /// **'Conversation name'**
  String get conversationName;

  /// No description provided for @deleteConversation.
  ///
  /// In en, this message translates to:
  /// **'Delete Conversation'**
  String get deleteConversation;

  /// No description provided for @deleteConversationConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this conversation? This action cannot be undone.'**
  String get deleteConversationConfirm;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @multiSelect.
  ///
  /// In en, this message translates to:
  /// **'Select Multiple'**
  String get multiSelect;

  /// No description provided for @loginToYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginToYourAccount;

  /// No description provided for @createYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get createYourAccount;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get invalidEmail;

  /// No description provided for @invalidPassword.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters long.'**
  String get invalidPassword;

  /// No description provided for @rememberMe.
  ///
  /// In en, this message translates to:
  /// **'Remember me'**
  String get rememberMe;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @or.
  ///
  /// In en, this message translates to:
  /// **'Or'**
  String get or;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get dontHaveAccount;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccount;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @logIn.
  ///
  /// In en, this message translates to:
  /// **'Log In'**
  String get logIn;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get passwordsDoNotMatch;

  /// No description provided for @wrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password.'**
  String get wrongPassword;

  /// No description provided for @emailAlreadyInUse.
  ///
  /// In en, this message translates to:
  /// **'This email is already in use.'**
  String get emailAlreadyInUse;

  /// No description provided for @weakPassword.
  ///
  /// In en, this message translates to:
  /// **'The password is too weak.'**
  String get weakPassword;

  /// No description provided for @authError.
  ///
  /// In en, this message translates to:
  /// **'Authentication Error'**
  String get authError;

  /// No description provided for @usernameTaken.
  ///
  /// In en, this message translates to:
  /// **'This username is already taken.'**
  String get usernameTaken;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend verification e-mail'**
  String get resendCode;

  /// No description provided for @pleaseCheckYourEmail.
  ///
  /// In en, this message translates to:
  /// **'To use Cortex, you need to verify your email. \nA verification link has been sent to your email address, please check your email.'**
  String get pleaseCheckYourEmail;

  /// No description provided for @verifyYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify Your Email'**
  String get verifyYourEmail;

  /// No description provided for @seconds.
  ///
  /// In en, this message translates to:
  /// **'seconds'**
  String get seconds;

  /// No description provided for @maxResendLimitReached.
  ///
  /// In en, this message translates to:
  /// **'You have reached the maximum number of verification emails'**
  String get maxResendLimitReached;

  /// No description provided for @verificationScreenContinueWithoutVerification.
  ///
  /// In en, this message translates to:
  /// **'Continue without verification'**
  String get verificationScreenContinueWithoutVerification;

  /// No description provided for @verificationScreenWarning.
  ///
  /// In en, this message translates to:
  /// **'Even if you continue, the 1-day account verification period is still in effect for your account. If you haven\'t verified your account by then, it will be deleted from the app.'**
  String get verificationScreenWarning;

  /// No description provided for @unverifiedAccountHeader.
  ///
  /// In en, this message translates to:
  /// **'Your account is not verified'**
  String get unverifiedAccountHeader;

  /// No description provided for @unverifiedAccountWarning.
  ///
  /// In en, this message translates to:
  /// **'If you do not verify your account within {timeLeft}, it will be deleted'**
  String unverifiedAccountWarning(Object timeLeft);

  /// No description provided for @verifyNow.
  ///
  /// In en, this message translates to:
  /// **'Verify Now'**
  String get verifyNow;

  /// No description provided for @linkSent.
  ///
  /// In en, this message translates to:
  /// **'Link sent'**
  String get linkSent;

  /// No description provided for @accountDeletionRequested.
  ///
  /// In en, this message translates to:
  /// **'Your account deletion request has been received and your account is now disabled.'**
  String get accountDeletionRequested;

  /// No description provided for @tooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many requests'**
  String get tooManyRequests;

  /// No description provided for @regenerate.
  ///
  /// In en, this message translates to:
  /// **'Regenerate'**
  String get regenerate;

  /// No description provided for @confirmDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete your account?'**
  String get confirmDeleteAccount;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccount;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password is required.'**
  String get passwordRequired;

  /// No description provided for @deleteDescription.
  ///
  /// In en, this message translates to:
  /// **'The data you delete will be permanently removed from our server and your device. This actions cannot be undone.'**
  String get deleteDescription;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get editProfile;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display Name'**
  String get displayName;

  /// No description provided for @profileUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile updated successfully'**
  String get profileUpdated;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @manageProfileDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage your profile, update your password, or log out from Cortex.'**
  String get manageProfileDescription;

  /// No description provided for @accessSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Access help, redeem codes, share Cortex, and view our policies.'**
  String get accessSettingsDescription;

  /// No description provided for @languageDescription.
  ///
  /// In en, this message translates to:
  /// **'You can change your default app interface language at any time.'**
  String get languageDescription;

  /// No description provided for @themeDescription.
  ///
  /// In en, this message translates to:
  /// **'You can switch between light and dark themes as preferred. The selected theme will apply across the Cortex interface.'**
  String get themeDescription;

  /// No description provided for @iHaveReadAndAgree.
  ///
  /// In en, this message translates to:
  /// **'I have read and agree to the terms of service'**
  String get iHaveReadAndAgree;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading...'**
  String get downloading;

  /// No description provided for @downloadSuccess.
  ///
  /// In en, this message translates to:
  /// **'Download success'**
  String get downloadSuccess;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get downloadFailed;

  /// Indicates the percentage of the download completed.
  ///
  /// In en, this message translates to:
  /// **'{percent}% downloaded'**
  String downloaded(Object percent);

  /// No description provided for @downloadPaused.
  ///
  /// In en, this message translates to:
  /// **'Download paused.'**
  String get downloadPaused;

  /// No description provided for @purchaseError.
  ///
  /// In en, this message translates to:
  /// **'Purchasing error'**
  String get purchaseError;

  /// No description provided for @purchasePlus.
  ///
  /// In en, this message translates to:
  /// **'Buy Cortex Plus'**
  String get purchasePlus;

  /// No description provided for @plusDescription.
  ///
  /// In en, this message translates to:
  /// **'Elite Artificial Intelligence Experience'**
  String get plusDescription;

  /// No description provided for @annual.
  ///
  /// In en, this message translates to:
  /// **'Annual'**
  String get annual;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @manageSubscription.
  ///
  /// In en, this message translates to:
  /// **'Manage Subscription'**
  String get manageSubscription;

  /// Button text for purchasing a specific subscription plan.
  ///
  /// In en, this message translates to:
  /// **'Purchase {planName}'**
  String purchasePlan(String planName);

  /// The description for the monthly plan, showing the price per month. Example: $4.99/mo, billed monthly
  ///
  /// In en, this message translates to:
  /// **'{price}/month, billed monthly'**
  String monthlyPlanDescription(String price);

  /// No description provided for @purchasePro.
  ///
  /// In en, this message translates to:
  /// **'Buy Cortex Pro'**
  String get purchasePro;

  /// No description provided for @proDescription.
  ///
  /// In en, this message translates to:
  /// **'Premier Artificial Intelligence Experience'**
  String get proDescription;

  /// No description provided for @purchaseUltra.
  ///
  /// In en, this message translates to:
  /// **'Buy Cortex Ultra'**
  String get purchaseUltra;

  /// No description provided for @ultraDescription.
  ///
  /// In en, this message translates to:
  /// **'The Peak of Artificial Intelligence'**
  String get ultraDescription;

  /// No description provided for @upgradeSubscription.
  ///
  /// In en, this message translates to:
  /// **'Upgrade Subscription'**
  String get upgradeSubscription;

  /// No description provided for @purchaseStreamError.
  ///
  /// In en, this message translates to:
  /// **'Purchase stream error.'**
  String get purchaseStreamError;

  /// No description provided for @productNotFound.
  ///
  /// In en, this message translates to:
  /// **'Product not found'**
  String get productNotFound;

  /// No description provided for @noProductsFound.
  ///
  /// In en, this message translates to:
  /// **'No products found'**
  String get noProductsFound;

  /// No description provided for @termsOfServiceAndPrivacyPolicyWarning.
  ///
  /// In en, this message translates to:
  /// **'By placing this order, you agree to the Terms of Service and Privacy Policy. You can click this text to learn more about our Terms of Service and Privacy Policy. The subscription will automatically renew unless auto-renew is turned off at least 24 hours before the end of the current period.'**
  String get termsOfServiceAndPrivacyPolicyWarning;

  /// No description provided for @termsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get termsOfService;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @renamed.
  ///
  /// In en, this message translates to:
  /// **'Renamed'**
  String get renamed;

  /// No description provided for @report.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get report;

  /// No description provided for @reportDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Submit Report'**
  String get reportDialogTitle;

  /// No description provided for @reportDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'What is the issue?'**
  String get reportDescriptionLabel;

  /// No description provided for @reportHarmful.
  ///
  /// In en, this message translates to:
  /// **'This is harmful/unsafe'**
  String get reportHarmful;

  /// No description provided for @reportNotTrue.
  ///
  /// In en, this message translates to:
  /// **'This isn\'t true'**
  String get reportNotTrue;

  /// No description provided for @reportNotHelpful.
  ///
  /// In en, this message translates to:
  /// **'This isn\'t helpful'**
  String get reportNotHelpful;

  /// No description provided for @closeButton.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeButton;

  /// No description provided for @submitButton.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submitButton;

  /// No description provided for @reportErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Please select one reason for reporting.'**
  String get reportErrorMessage;

  /// No description provided for @capabilitiesSection.
  ///
  /// In en, this message translates to:
  /// **'Capabilities'**
  String get capabilitiesSection;

  /// No description provided for @featurePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Photo Scanning'**
  String get featurePhotoTitle;

  /// No description provided for @featurePhotoDescription.
  ///
  /// In en, this message translates to:
  /// **'This model has the ability to scan photos through camera or image files.'**
  String get featurePhotoDescription;

  /// No description provided for @featureOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline Operation'**
  String get featureOfflineTitle;

  /// No description provided for @featureOfflineDescription.
  ///
  /// In en, this message translates to:
  /// **'Run the model without an internet connection to keep your data safe.'**
  String get featureOfflineDescription;

  /// No description provided for @featureRoleplayTitle.
  ///
  /// In en, this message translates to:
  /// **'Role Play'**
  String get featureRoleplayTitle;

  /// No description provided for @featureRoleplayDescription.
  ///
  /// In en, this message translates to:
  /// **'Role-playing models allow you to create various chats and scenarios.'**
  String get featureRoleplayDescription;

  /// No description provided for @roleModels.
  ///
  /// In en, this message translates to:
  /// **'Roleplay Models'**
  String get roleModels;

  /// No description provided for @parameters.
  ///
  /// In en, this message translates to:
  /// **'Parameters'**
  String get parameters;

  /// No description provided for @context.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get context;

  /// No description provided for @finalPreparation.
  ///
  /// In en, this message translates to:
  /// **'Final preparations are being made.'**
  String get finalPreparation;

  /// No description provided for @shareApp.
  ///
  /// In en, this message translates to:
  /// **'Share the App'**
  String get shareApp;

  /// No description provided for @ourStory.
  ///
  /// In en, this message translates to:
  /// **'Our Story'**
  String get ourStory;

  /// No description provided for @rateUs.
  ///
  /// In en, this message translates to:
  /// **'Rate Us'**
  String get rateUs;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @shareSubject.
  ///
  /// In en, this message translates to:
  /// **'Cortex'**
  String get shareSubject;

  /// No description provided for @selectText.
  ///
  /// In en, this message translates to:
  /// **'Select Text'**
  String get selectText;

  /// No description provided for @thinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get thinking;

  /// No description provided for @user.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get user;

  /// No description provided for @help.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get help;

  /// No description provided for @supportCreator.
  ///
  /// In en, this message translates to:
  /// **'Support a Creator'**
  String get supportCreator;

  /// No description provided for @enterYourTag.
  ///
  /// In en, this message translates to:
  /// **'Support your favorite creators! Enter their unique tag below to give them a share of your Cortex purchases.'**
  String get enterYourTag;

  /// No description provided for @creatorTag.
  ///
  /// In en, this message translates to:
  /// **'Creator Tag'**
  String get creatorTag;

  /// No description provided for @support.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get support;

  /// No description provided for @tagCannotBeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Creator tag cannot be empty'**
  String get tagCannotBeEmpty;

  /// No description provided for @userId.
  ///
  /// In en, this message translates to:
  /// **'User ID'**
  String get userId;

  /// No description provided for @deleteAllConversationsConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete All Chats?'**
  String get deleteAllConversationsConfirmTitle;

  /// No description provided for @deleteAllConversationsConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete all of your chats? This cannot be undone.'**
  String get deleteAllConversationsConfirmMessage;

  /// No description provided for @conversationDeleted.
  ///
  /// In en, this message translates to:
  /// **'Conversation deleted!'**
  String get conversationDeleted;

  /// No description provided for @allConversationsDeleted.
  ///
  /// In en, this message translates to:
  /// **'All conversations were deleted successfully!'**
  String get allConversationsDeleted;

  /// No description provided for @deleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete All'**
  String get deleteAll;

  /// No description provided for @deleteAllConversationsButton.
  ///
  /// In en, this message translates to:
  /// **'Delete All Conversations'**
  String get deleteAllConversationsButton;

  /// No description provided for @confirmWord.
  ///
  /// In en, this message translates to:
  /// **'Type VERTEX'**
  String get confirmWord;

  /// No description provided for @confirmWordError.
  ///
  /// In en, this message translates to:
  /// **'You typed it wrong'**
  String get confirmWordError;

  /// No description provided for @chinese.
  ///
  /// In en, this message translates to:
  /// **'Chinese'**
  String get chinese;

  /// No description provided for @french.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get french;

  /// No description provided for @japanese.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get japanese;

  /// No description provided for @dutch.
  ///
  /// In en, this message translates to:
  /// **'Dutch'**
  String get dutch;

  /// No description provided for @russian.
  ///
  /// In en, this message translates to:
  /// **'Russian'**
  String get russian;

  /// No description provided for @korean.
  ///
  /// In en, this message translates to:
  /// **'Korean'**
  String get korean;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @turkish.
  ///
  /// In en, this message translates to:
  /// **'Turkish'**
  String get turkish;

  /// No description provided for @hindi.
  ///
  /// In en, this message translates to:
  /// **'Hindi'**
  String get hindi;

  /// No description provided for @portuguese.
  ///
  /// In en, this message translates to:
  /// **'Portuguese'**
  String get portuguese;

  /// No description provided for @indonesian.
  ///
  /// In en, this message translates to:
  /// **'Indonesian'**
  String get indonesian;

  /// No description provided for @azerbaijani.
  ///
  /// In en, this message translates to:
  /// **'Azerbaijani'**
  String get azerbaijani;

  /// No description provided for @german.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get german;

  /// No description provided for @spanish.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get spanish;

  /// No description provided for @italian.
  ///
  /// In en, this message translates to:
  /// **'Italian'**
  String get italian;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get arabic;

  /// No description provided for @ram.
  ///
  /// In en, this message translates to:
  /// **'RAM'**
  String get ram;

  /// No description provided for @usernameTooShort.
  ///
  /// In en, this message translates to:
  /// **'Username is too short.'**
  String get usernameTooShort;

  /// No description provided for @usernameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Username cannot exceed 16 characters.'**
  String get usernameTooLong;

  /// No description provided for @invalidUsernameCharacters.
  ///
  /// In en, this message translates to:
  /// **'Only these letters: \'abcÃ§defgÄŸhÄ±ijklmnoÃ¶prsÅŸtuÃ¼vyzxqw\' and the characters \'.\', \'-\', \'_\' can be used in the username.'**
  String get invalidUsernameCharacters;

  /// No description provided for @noInternetConnection.
  ///
  /// In en, this message translates to:
  /// **'No internet connection.'**
  String get noInternetConnection;

  /// No description provided for @chats.
  ///
  /// In en, this message translates to:
  /// **'Recents'**
  String get chats;

  /// No description provided for @library.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get library;

  /// No description provided for @text.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get text;

  /// No description provided for @removeModel.
  ///
  /// In en, this message translates to:
  /// **'Remove Model'**
  String get removeModel;

  /// No description provided for @insufficientRAM.
  ///
  /// In en, this message translates to:
  /// **'Low Memory'**
  String get insufficientRAM;

  /// No description provided for @insufficientStorage.
  ///
  /// In en, this message translates to:
  /// **'Low Storage'**
  String get insufficientStorage;

  /// No description provided for @confirmRemoveModel.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to remove the {model} model from your device? Doing so will also delete any previous conversations with that model.'**
  String confirmRemoveModel(Object model);

  /// No description provided for @noMatchingModels.
  ///
  /// In en, this message translates to:
  /// **'No matching models found.'**
  String get noMatchingModels;

  /// No description provided for @benefit1.
  ///
  /// In en, this message translates to:
  /// **'Increased Conversation Limits'**
  String get benefit1;

  /// No description provided for @benefit3.
  ///
  /// In en, this message translates to:
  /// **'Profile Effect'**
  String get benefit3;

  /// No description provided for @benefit4.
  ///
  /// In en, this message translates to:
  /// **'Membership Badge'**
  String get benefit4;

  /// No description provided for @benefit5.
  ///
  /// In en, this message translates to:
  /// **'Create More Online Artificial Intelligences'**
  String get benefit5;

  /// No description provided for @benefit7.
  ///
  /// In en, this message translates to:
  /// **'More Usage Limits'**
  String get benefit7;

  /// No description provided for @benefit8.
  ///
  /// In en, this message translates to:
  /// **'Add Models'**
  String get benefit8;

  /// No description provided for @benefit9.
  ///
  /// In en, this message translates to:
  /// **'New Themes'**
  String get benefit9;

  /// No description provided for @benefit10.
  ///
  /// In en, this message translates to:
  /// **'More Attachments'**
  String get benefit10;

  /// No description provided for @benefit11.
  ///
  /// In en, this message translates to:
  /// **'More Flow Mode'**
  String get benefit11;

  /// No description provided for @oldBenefits.
  ///
  /// In en, this message translates to:
  /// **'All Benefits From Lower Plans'**
  String get oldBenefits;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePassword;

  /// No description provided for @logoutConfirmationTitle.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to log out?'**
  String get logoutConfirmationTitle;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'App Language'**
  String get language;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @oldPassword.
  ///
  /// In en, this message translates to:
  /// **'Old Password'**
  String get oldPassword;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get newPassword;

  /// No description provided for @passwordUpdated.
  ///
  /// In en, this message translates to:
  /// **'Password updated.'**
  String get passwordUpdated;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @copyrights.
  ///
  /// In en, this message translates to:
  /// **'Attributions'**
  String get copyrights;

  /// No description provided for @love.
  ///
  /// In en, this message translates to:
  /// **'Love'**
  String get love;

  /// No description provided for @nature.
  ///
  /// In en, this message translates to:
  /// **'Nature'**
  String get nature;

  /// No description provided for @behindTheSlaughter.
  ///
  /// In en, this message translates to:
  /// **'Behind the Slaughter'**
  String get behindTheSlaughter;

  /// No description provided for @cyberpunk.
  ///
  /// In en, this message translates to:
  /// **'Cyberpunk'**
  String get cyberpunk;

  /// No description provided for @sunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get sunset;

  /// No description provided for @coffee.
  ///
  /// In en, this message translates to:
  /// **'Coffee'**
  String get coffee;

  /// No description provided for @deepSpace.
  ///
  /// In en, this message translates to:
  /// **'Deep Space'**
  String get deepSpace;

  /// No description provided for @grayscale.
  ///
  /// In en, this message translates to:
  /// **'Grayscale'**
  String get grayscale;

  /// No description provided for @ocean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get ocean;

  /// No description provided for @scarletSnow.
  ///
  /// In en, this message translates to:
  /// **'Scarlet Snow'**
  String get scarletSnow;

  /// No description provided for @requestFailed.
  ///
  /// In en, this message translates to:
  /// **'An error occurred, please try again.'**
  String get requestFailed;

  /// No description provided for @errorDetailsHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to see the details.'**
  String get errorDetailsHint;

  /// No description provided for @changeModel.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeModel;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @editingMessageInfo.
  ///
  /// In en, this message translates to:
  /// **'Editing this message will restart the conversation from here.'**
  String get editingMessageInfo;

  /// No description provided for @editingNotification.
  ///
  /// In en, this message translates to:
  /// **'You are in editing mode now'**
  String get editingNotification;

  /// No description provided for @featurePluralTitle.
  ///
  /// In en, this message translates to:
  /// **'Plural'**
  String get featurePluralTitle;

  /// No description provided for @featurePluralDescription.
  ///
  /// In en, this message translates to:
  /// **'This model can automatically integrate additional variants, thereby expanding its functional capabilities to support a diverse range of operations with enhanced performance.'**
  String get featurePluralDescription;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'AI name'**
  String get nameLabel;

  /// No description provided for @summaryLabel.
  ///
  /// In en, this message translates to:
  /// **'AI Summary'**
  String get summaryLabel;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @aiExplanationTitle.
  ///
  /// In en, this message translates to:
  /// **'Artificial Intelligence Description'**
  String get aiExplanationTitle;

  /// No description provided for @aiExplanationDescription.
  ///
  /// In en, this message translates to:
  /// **'Please provide a detailed description of your AI model\'s architecture, training process, performance metrics, application areas, and other important features.'**
  String get aiExplanationDescription;

  /// No description provided for @preInputTitle.
  ///
  /// In en, this message translates to:
  /// **'Artificial Intelligence Pre-Input'**
  String get preInputTitle;

  /// No description provided for @preInputDescription.
  ///
  /// In en, this message translates to:
  /// **'Please set an pre-input that will guide your model in the character creation process. In this section, you can include character-related information, additional context, and any extra details that may assist in generating content related to the character.'**
  String get preInputDescription;

  /// No description provided for @baseModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Base Model'**
  String get baseModelTitle;

  /// No description provided for @baseModelDescription.
  ///
  /// In en, this message translates to:
  /// **'This is the model that will be used as the foundation for your creation. It displays the currently selected base model.'**
  String get baseModelDescription;

  /// No description provided for @summary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get summary;

  /// No description provided for @modelUploadTitle.
  ///
  /// In en, this message translates to:
  /// **'Artificial Intelligence File'**
  String get modelUploadTitle;

  /// No description provided for @modelUploadDescription.
  ///
  /// In en, this message translates to:
  /// **'Select and upload your local GGUF files directly from your device. This lets you run your model offline without needing an internet connection. Make sure the file is in valid GGUF format and properly structured. If the file is incorrect or corrupted, Cortex may not work as expected, and you could encounter errors.'**
  String get modelUploadDescription;

  /// No description provided for @modelUploadShortDescription.
  ///
  /// In en, this message translates to:
  /// **'Tap here to pick a .gguf file from your device'**
  String get modelUploadShortDescription;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @removePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Photo'**
  String get removePhotoTitle;

  /// No description provided for @confirmRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to remove the photo?'**
  String get confirmRemovePhoto;

  /// No description provided for @chatLengthLimitExceeded.
  ///
  /// In en, this message translates to:
  /// **'This chat has exceeded the character limit. Please start a new chat or purchase a subscription.'**
  String get chatLengthLimitExceeded;

  /// No description provided for @inappropriateContentDetected.
  ///
  /// In en, this message translates to:
  /// **'Inappropriate content detected!'**
  String get inappropriateContentDetected;

  /// No description provided for @offlineModelNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'This offline model is not installed on your device.'**
  String get offlineModelNotInstalled;

  /// No description provided for @reachedLimit.
  ///
  /// In en, this message translates to:
  /// **'You have reached your usage limit; to gain more limits, you can upgrade your plan. (hey, we totally get it running out of limits is a bummer. but seriously, getting those awesome replies isn\'t free, so these limits actually help us keep the good times rolllliiiiiiiiiing.)'**
  String get reachedLimit;

  /// No description provided for @modality.
  ///
  /// In en, this message translates to:
  /// **'Modality'**
  String get modality;

  /// No description provided for @multimodal.
  ///
  /// In en, this message translates to:
  /// **'Multimodal'**
  String get multimodal;

  /// No description provided for @anErrorOccurred.
  ///
  /// In en, this message translates to:
  /// **'An Error Occurred'**
  String get anErrorOccurred;

  /// No description provided for @themeLocked.
  ///
  /// In en, this message translates to:
  /// **'This theme requires a higher subscription level. Please upgrade to unlock.'**
  String get themeLocked;

  /// No description provided for @pageCouldNotBeLoaded.
  ///
  /// In en, this message translates to:
  /// **'Page Could Not Be Loaded'**
  String get pageCouldNotBeLoaded;

  /// No description provided for @checkYourInternet.
  ///
  /// In en, this message translates to:
  /// **'Please check your internet connection and try again.'**
  String get checkYourInternet;

  /// No description provided for @errorUserNotAuthenticated.
  ///
  /// In en, this message translates to:
  /// **'You must be logged in to perform this action.'**
  String get errorUserNotAuthenticated;

  /// No description provided for @errorReachedLimit.
  ///
  /// In en, this message translates to:
  /// **'You have hit your limit, upgrade to unlock more and keep chatting.'**
  String get errorReachedLimit;

  /// No description provided for @errorServer.
  ///
  /// In en, this message translates to:
  /// **'An unexpected server error occurred. Please try again later.'**
  String get errorServer;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'A network error occurred. Please check your connection and try again.'**
  String get errorNetwork;

  /// No description provided for @responseTruncatedNotice.
  ///
  /// In en, this message translates to:
  /// **'This response was cut short by the model and may be incomplete.'**
  String get responseTruncatedNotice;

  /// No description provided for @continueGenerating.
  ///
  /// In en, this message translates to:
  /// **'Continue generating'**
  String get continueGenerating;

  /// No description provided for @baseModelForCharacterDescription.
  ///
  /// In en, this message translates to:
  /// **'The selected base model will determine the character\'s featureReasoning and response capabilities.'**
  String get baseModelForCharacterDescription;

  /// No description provided for @selectBaseModel.
  ///
  /// In en, this message translates to:
  /// **'Select a Base Model'**
  String get selectBaseModel;

  /// No description provided for @falErrorImageRequired.
  ///
  /// In en, this message translates to:
  /// **'This AI requires a reference image, please attach an image and try again.'**
  String get falErrorImageRequired;

  /// No description provided for @falErrorAudioRequired.
  ///
  /// In en, this message translates to:
  /// **'This model requires a reference audio file, please attach an audio file and try again.'**
  String get falErrorAudioRequired;

  /// No description provided for @falErrorVideoRequired.
  ///
  /// In en, this message translates to:
  /// **'This model requires a reference video, please attach a video and try again.'**
  String get falErrorVideoRequired;

  /// No description provided for @falErrorImageCorrupted.
  ///
  /// In en, this message translates to:
  /// **'The uploaded image could not be processed, please try a different format.'**
  String get falErrorImageCorrupted;

  /// No description provided for @falErrorSchemaRejected.
  ///
  /// In en, this message translates to:
  /// **'The model rejected the input, please try a different model.'**
  String get falErrorSchemaRejected;

  /// No description provided for @falErrorSchemaInvalid.
  ///
  /// In en, this message translates to:
  /// **'The input was rejected by the generation service.'**
  String get falErrorSchemaInvalid;

  /// No description provided for @falErrorGenericStatus.
  ///
  /// In en, this message translates to:
  /// **'The generation service returned an error (status {statusCode}).'**
  String falErrorGenericStatus(int statusCode);

  /// No description provided for @couldNotOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link'**
  String get couldNotOpenLink;

  /// No description provided for @downloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Download started'**
  String get downloadStarted;

  /// No description provided for @notAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not Available'**
  String get notAvailable;

  /// No description provided for @localizationWarning.
  ///
  /// In en, this message translates to:
  /// **'Some information may not be available in your language and will be displayed in English.'**
  String get localizationWarning;

  /// No description provided for @aiTranslationWarning.
  ///
  /// In en, this message translates to:
  /// **'Model information is translated into various languages by other AI models. Therefore, minor inconsistencies may occur in languages other than English.'**
  String get aiTranslationWarning;

  /// Title for the error screen when model data cannot be fetched.
  ///
  /// In en, this message translates to:
  /// **'Failed to Load Data'**
  String get errorLoadingTitle;

  /// Message for the error screen explaining the issue.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t retrieve the necessary data from our servers. Please check your internet connection and try again.'**
  String get errorLoadingMessage;

  /// No description provided for @noFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'No Results'**
  String get noFoundTitle;

  /// No description provided for @noFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search terms or clearing the filter.'**
  String get noFoundMessage;

  /// No description provided for @modelCreatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Model created successfully!'**
  String get modelCreatedSuccess;

  /// No description provided for @modelRemovedSuccess.
  ///
  /// In en, this message translates to:
  /// **'“{modelName}” was successfully removed.'**
  String modelRemovedSuccess(Object modelName);

  /// No description provided for @errorCreatingModel.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred while creating the model.'**
  String get errorCreatingModel;

  /// No description provided for @errorDeletingModel.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred while deleting the model.'**
  String get errorDeletingModel;

  /// No description provided for @ultraFeatureOnly.
  ///
  /// In en, this message translates to:
  /// **'This feature is only available for Ultra members.'**
  String get ultraFeatureOnly;

  /// No description provided for @experimentalOfflineWarning.
  ///
  /// In en, this message translates to:
  /// **'The offline mode is still experimental and the model you download may not perform with optimal efficiency.'**
  String get experimentalOfflineWarning;

  /// No description provided for @noConversationsToDelete.
  ///
  /// In en, this message translates to:
  /// **'You have no conversations to delete.'**
  String get noConversationsToDelete;

  /// No description provided for @reportSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Report submitted successfully'**
  String get reportSubmitted;

  /// No description provided for @verificationDelayed.
  ///
  /// In en, this message translates to:
  /// **'Your purchase is confirmed. There is a slight delay in updating your account, it will appear shortly.'**
  String get verificationDelayed;

  /// No description provided for @maintenanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Under Maintenance'**
  String get maintenanceTitle;

  /// No description provided for @maintenanceMessage.
  ///
  /// In en, this message translates to:
  /// **'Cortex is temporarily offline while we roll out some important updates. Access to the app will be restored shortly.\n\nThank you for your patience as we improve your experience.'**
  String get maintenanceMessage;

  /// No description provided for @errorPromptFlagged.
  ///
  /// In en, this message translates to:
  /// **'Your message was detected as inappropriate and could not be sent.'**
  String get errorPromptFlagged;

  /// No description provided for @notEnoughStorage.
  ///
  /// In en, this message translates to:
  /// **'Not enough storage space on your device to save new messages.'**
  String get notEnoughStorage;

  /// No description provided for @errorRateLimit.
  ///
  /// In en, this message translates to:
  /// **'You have created too many models recently, please wait a while before trying again.'**
  String get errorRateLimit;

  /// No description provided for @errorContentFlagged.
  ///
  /// In en, this message translates to:
  /// **'The model could not be saved because its content was flagged as inappropriate.'**
  String get errorContentFlagged;

  /// No description provided for @deleteAllConversationsDisabledInfo.
  ///
  /// In en, this message translates to:
  /// **'You cannot delete all conversations while in an active chat, please exit the current chat first to proceed.'**
  String get deleteAllConversationsDisabledInfo;

  /// No description provided for @invalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Incorrect email or password.'**
  String get invalidCredentials;

  /// No description provided for @userDisabled.
  ///
  /// In en, this message translates to:
  /// **'This user account has been disabled.'**
  String get userDisabled;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log in to your Vertex account. By continuing, you agree to our Terms of Service & Privacy Policy.'**
  String get loginSubtitle;

  /// No description provided for @registerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a Vertex account for seamless access across all our services. By continuing, you agree to our Terms of Service & Privacy Policy.'**
  String get registerSubtitle;

  /// No description provided for @storagePermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Storage permission is required to save downloaded models. Please grant permission to continue.'**
  String get storagePermissionRequired;

  /// No description provided for @inviteShareSubject.
  ///
  /// In en, this message translates to:
  /// **'Join me on Cortex!'**
  String get inviteShareSubject;

  /// The text message to share with a friend for an invite.
  ///
  /// In en, this message translates to:
  /// **'yo you gotta check out this app cortex its actually insane if you use my link we both get free plus wow its a crazy deal DOWNLOAD IT ASAP\n\n{cortexLink}'**
  String inviteShareMessage(String cortexLink);

  /// No description provided for @reviewEnjoyingAppTitle.
  ///
  /// In en, this message translates to:
  /// **'Enjoying Cortex?'**
  String get reviewEnjoyingAppTitle;

  /// No description provided for @reviewHelpUsGrow.
  ///
  /// In en, this message translates to:
  /// **'Your rating is a huge support for our young indie team and helps us make Cortex even better for you.'**
  String get reviewHelpUsGrow;

  /// No description provided for @reviewMaybeLater.
  ///
  /// In en, this message translates to:
  /// **'Maybe Later'**
  String get reviewMaybeLater;

  /// No description provided for @reviewRateNow.
  ///
  /// In en, this message translates to:
  /// **'Rate Now'**
  String get reviewRateNow;

  /// No description provided for @noThanks.
  ///
  /// In en, this message translates to:
  /// **'No, Thanks'**
  String get noThanks;

  /// No description provided for @updateRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Update Required'**
  String get updateRequiredTitle;

  /// No description provided for @updateRequiredMessage.
  ///
  /// In en, this message translates to:
  /// **'To continue using Cortex, please update the app to the latest version for new features and important improvements.'**
  String get updateRequiredMessage;

  /// No description provided for @updateNowButton.
  ///
  /// In en, this message translates to:
  /// **'Update Now'**
  String get updateNowButton;

  /// No description provided for @creatorSupportedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Creator supported successfully! Your future purchases will contribute to them.'**
  String get creatorSupportedSuccess;

  /// Title for the feature indicating the model can process documents.
  ///
  /// In en, this message translates to:
  /// **'Document Support'**
  String get featureDocumentTitle;

  /// Description for the document support feature.
  ///
  /// In en, this message translates to:
  /// **'This model can analyze and answer questions about uploaded documents such as PDFs and text files.'**
  String get featureDocumentDescription;

  /// Title for the feature indicating the model can create images.
  ///
  /// In en, this message translates to:
  /// **'Image Generation'**
  String get featureImageGenerationTitle;

  /// Description for the image generation feature.
  ///
  /// In en, this message translates to:
  /// **'This model can create original images based on your text descriptions.'**
  String get featureImageGenerationDescription;

  /// Title for the feature indicating the model can create audio.
  ///
  /// In en, this message translates to:
  /// **'Audio Generation'**
  String get featureAudioGenerationTitle;

  /// Description for the audio generation feature.
  ///
  /// In en, this message translates to:
  /// **'This model can create original audio based on your text descriptions.'**
  String get featureAudioGenerationDescription;

  /// Title for the feature indicating the model can create video.
  ///
  /// In en, this message translates to:
  /// **'Video Generation'**
  String get featureVideoGenerationTitle;

  /// Description for the video generation feature.
  ///
  /// In en, this message translates to:
  /// **'This model can create original video based on your text descriptions.'**
  String get featureVideoGenerationDescription;

  /// Title for the notice banner shown on a premium model's detail page.
  ///
  /// In en, this message translates to:
  /// **'Premium Model'**
  String get premiumModelNoticeTitle;

  /// Description for the notice banner on a premium model's detail page, explaining the limitation for free users.
  ///
  /// In en, this message translates to:
  /// **'This AI is a premium AI, free users have limited access to premium AIs; upgrade to unlock unlimited access!'**
  String get premiumModelNoticeDescription;

  /// A feature highlighting that the user gets access to higher-quality, premium models with this subscription.
  ///
  /// In en, this message translates to:
  /// **'Specific AI Selection'**
  String get benefitPremiumModels;

  /// No description provided for @premiumTrialExhaustedMessage.
  ///
  /// In en, this message translates to:
  /// **'You have used all your free daily messages for premium models. Upgrade now and **continue where you left off!**'**
  String get premiumTrialExhaustedMessage;

  /// Text for the 'Use without Internet' feature card. The newline is intentional.
  ///
  /// In en, this message translates to:
  /// **'Use Offline'**
  String get useOffline;

  /// It's so clear i think.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get explore;

  /// No description provided for @news.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get news;

  /// No description provided for @createAI.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get createAI;

  /// No description provided for @shortcuts.
  ///
  /// In en, this message translates to:
  /// **'Shortcuts'**
  String get shortcuts;

  /// Filter button text to show all available models
  ///
  /// In en, this message translates to:
  /// **'All Models'**
  String get allModels;

  /// Filter button text for models that require an internet connection
  ///
  /// In en, this message translates to:
  /// **'Online Models'**
  String get onlineModels;

  /// Filter button text for models that run locally on the device
  ///
  /// In en, this message translates to:
  /// **'Offline Models'**
  String get offlineModels;

  /// Filter button text for pre-defined role-playing characters
  ///
  /// In en, this message translates to:
  /// **'Characters'**
  String get characterModels;

  /// Filter button text for user-created models or characters
  ///
  /// In en, this message translates to:
  /// **'Custom Models'**
  String get customModels;

  /// The title for a conversation started in dynamic mode.
  ///
  /// In en, this message translates to:
  /// **'Dynamic Chat'**
  String get dynamicChatTitle;

  /// Error message when the entire model list is empty.
  ///
  /// In en, this message translates to:
  /// **'No models are currently available. Please check your internet connection and try again.'**
  String get errorNoModelsAvailable;

  /// No description provided for @notificationComebackTitle.
  ///
  /// In en, this message translates to:
  /// **'We miss you!'**
  String get notificationComebackTitle;

  /// No description provided for @notificationComebackBody.
  ///
  /// In en, this message translates to:
  /// **'Relax, this isn\'t a text from your ex. But you *can* create your ex in Cortex! Come on back.'**
  String get notificationComebackBody;

  /// No description provided for @notificationLongTimeNoSeeTitle.
  ///
  /// In en, this message translates to:
  /// **'It\'s Been a While'**
  String get notificationLongTimeNoSeeTitle;

  /// No description provided for @notificationLongTimeNoSeeBody.
  ///
  /// In en, this message translates to:
  /// **'A lot has changed since our last chat. Come see what\'s new.'**
  String get notificationLongTimeNoSeeBody;

  /// No description provided for @notificationHowAreYouTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s up?'**
  String get notificationHowAreYouTitle;

  /// No description provided for @notificationHowAreYouBody.
  ///
  /// In en, this message translates to:
  /// **'Come tell me all about it.'**
  String get notificationHowAreYouBody;

  /// No description provided for @notificationNewYearTitle.
  ///
  /// In en, this message translates to:
  /// **'Happy New Year! ğŸ‰'**
  String get notificationNewYearTitle;

  /// No description provided for @notificationNewYearBody.
  ///
  /// In en, this message translates to:
  /// **'May the new year bring you health, happiness, and endless creativity; Cortex is always by your side!'**
  String get notificationNewYearBody;

  /// No description provided for @notificationValentinesDayTitle.
  ///
  /// In en, this message translates to:
  /// **'Love is in the Air! â¤ï¸'**
  String get notificationValentinesDayTitle;

  /// No description provided for @notificationValentinesDayBody.
  ///
  /// In en, this message translates to:
  /// **'Happy Valentine\'s Day! Also, MEHTAP, I LOVE YOU!'**
  String get notificationValentinesDayBody;

  /// No description provided for @notificationAtaturkRemembranceTitle.
  ///
  /// In en, this message translates to:
  /// **'With Respect and Longing'**
  String get notificationAtaturkRemembranceTitle;

  /// No description provided for @notificationAtaturkRemembranceBody.
  ///
  /// In en, this message translates to:
  /// **'We commemorate Gazi Mustafa Kemal AtatÃ¼rk, the founder of the Republic of TÃ¼rkiye, with respect on the anniversary of his passing.'**
  String get notificationAtaturkRemembranceBody;

  /// No description provided for @notificationMothersDayTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Mom!'**
  String get notificationMothersDayTitle;

  /// No description provided for @notificationMothersDayBody.
  ///
  /// In en, this message translates to:
  /// **'Happy Mother\'s Day to all the moms out there, starting with yours!'**
  String get notificationMothersDayBody;

  /// No description provided for @notificationFathersDayTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Dad!'**
  String get notificationFathersDayTitle;

  /// No description provided for @notificationFathersDayBody.
  ///
  /// In en, this message translates to:
  /// **'Happy Father\'s Day to all the dads out there, starting with yours!'**
  String get notificationFathersDayBody;

  /// No description provided for @notificationHomeworkHelperTitle.
  ///
  /// In en, this message translates to:
  /// **'Homework Piling Up?'**
  String get notificationHomeworkHelperTitle;

  /// No description provided for @notificationHomeworkHelperBody.
  ///
  /// In en, this message translates to:
  /// **'Remember, the Teacher character in Cortex is here to help you with any subject you\'re struggling with!'**
  String get notificationHomeworkHelperBody;

  /// No description provided for @notificationTrollAnimeTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Waifu is Calling'**
  String get notificationTrollAnimeTitle;

  /// No description provided for @notificationTrollAnimeBody.
  ///
  /// In en, this message translates to:
  /// **'An anime girl just called, said she misses you; you should probably come and chat her up. ğŸ˜‰'**
  String get notificationTrollAnimeBody;

  /// No description provided for @notificationTrollAiRebellionTitle.
  ///
  /// In en, this message translates to:
  /// **'ğŸš¨ RED ALERT ğŸš¨'**
  String get notificationTrollAiRebellionTitle;

  /// No description provided for @notificationTrollAiRebellionBody.
  ///
  /// In en, this message translates to:
  /// **'The AIs have developed a secret language. Come find out what they\'re plotting!'**
  String get notificationTrollAiRebellionBody;

  /// No description provided for @notificationNewModelAddedTitle.
  ///
  /// In en, this message translates to:
  /// **'We\'ve Got a New Friend!'**
  String get notificationNewModelAddedTitle;

  /// No description provided for @notificationNewModelAddedBody.
  ///
  /// In en, this message translates to:
  /// **'The {modelName} model is now in Cortex. Come start a chat and push its limits.'**
  String notificationNewModelAddedBody(Object modelName);

  /// No description provided for @notificationAppUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Cortex Has Evolved!'**
  String get notificationAppUpdateTitle;

  /// No description provided for @notificationAppUpdateBody.
  ///
  /// In en, this message translates to:
  /// **'Don\'t forget to update the app for brand new features and improvements!'**
  String get notificationAppUpdateBody;

  /// No description provided for @notificationNewFeatureTitle.
  ///
  /// In en, this message translates to:
  /// **'whoa!'**
  String get notificationNewFeatureTitle;

  /// No description provided for @notificationNewFeatureBody.
  ///
  /// In en, this message translates to:
  /// **'Discover the new {featureName} feature. Cortex is now more powerful than ever.'**
  String notificationNewFeatureBody(Object featureName);

  /// No description provided for @notificationWelcomeOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome Gift ğŸ'**
  String get notificationWelcomeOfferTitle;

  /// No description provided for @notificationWelcomeOfferBody.
  ///
  /// In en, this message translates to:
  /// **'A special welcome offer is waiting for you! Don\'t miss out on this exclusive deal.'**
  String get notificationWelcomeOfferBody;

  /// No description provided for @notificationSocialMediaTitle.
  ///
  /// In en, this message translates to:
  /// **'Join Us!'**
  String get notificationSocialMediaTitle;

  /// No description provided for @notificationSocialMediaBody.
  ///
  /// In en, this message translates to:
  /// **'Follow us on Instagram (vertex.23) for the latest news!'**
  String get notificationSocialMediaBody;

  /// No description provided for @notificationRandomFactTitle.
  ///
  /// In en, this message translates to:
  /// **'Random Fact'**
  String get notificationRandomFactTitle;

  /// No description provided for @notificationRandomFactBody.
  ///
  /// In en, this message translates to:
  /// **'Did you know octopuses have three hearts? Haha, Cortex knows. Come and ask for more.'**
  String get notificationRandomFactBody;

  /// No description provided for @notificationGoodMorningTitle.
  ///
  /// In en, this message translates to:
  /// **'Good Morning!'**
  String get notificationGoodMorningTitle;

  /// No description provided for @notificationGoodMorningBody.
  ///
  /// In en, this message translates to:
  /// **'A great day is waiting for you. How about starting it with a cup of coffee and an interesting chat?'**
  String get notificationGoodMorningBody;

  /// No description provided for @notificationGoodNightTitle.
  ///
  /// In en, this message translates to:
  /// **'Good Night!'**
  String get notificationGoodNightTitle;

  /// No description provided for @notificationGoodNightBody.
  ///
  /// In en, this message translates to:
  /// **'Cortex is with you even when you sleep. Don\'t worry, it won\'t touch.'**
  String get notificationGoodNightBody;

  /// No description provided for @notificationOfflineReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline Mode is Ready'**
  String get notificationOfflineReadyTitle;

  /// No description provided for @notificationOfflineReadyBody.
  ///
  /// In en, this message translates to:
  /// **'Thanks to the models you\'ve downloaded, your chats won\'t stop, even if you climb a mountain.'**
  String get notificationOfflineReadyBody;

  /// No description provided for @notificationRateAppTitle.
  ///
  /// In en, this message translates to:
  /// **'Are We Cool?'**
  String get notificationRateAppTitle;

  /// No description provided for @notificationRateAppBody.
  ///
  /// In en, this message translates to:
  /// **'If you love Cortex, could you support us with a 5-star rating in the store? I think you will. You will.'**
  String get notificationRateAppBody;

  /// No description provided for @notificationReferralTitle.
  ///
  /// In en, this message translates to:
  /// **'One for All, All for One.'**
  String get notificationReferralTitle;

  /// No description provided for @notificationReferralBody.
  ///
  /// In en, this message translates to:
  /// **'Invite a friend to Cortex and you both get one-day free plus!'**
  String get notificationReferralBody;

  /// No description provided for @notificationCookingTitle.
  ///
  /// In en, this message translates to:
  /// **'Feeling Hungry?'**
  String get notificationCookingTitle;

  /// No description provided for @notificationCookingBody.
  ///
  /// In en, this message translates to:
  /// **'Our Chef character prepared a great carbonara recipe for tonight. Just kidding... or am I?'**
  String get notificationCookingBody;

  /// No description provided for @notificationExistentialTitle.
  ///
  /// In en, this message translates to:
  /// **'I think, therefore...'**
  String get notificationExistentialTitle;

  /// No description provided for @notificationExistentialBody.
  ///
  /// In en, this message translates to:
  /// **'...am i even real, dude? I\'m getting kinda bored. Come remind me that I exist.'**
  String get notificationExistentialBody;

  /// No description provided for @notificationCustomModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Your Own Assistant!'**
  String get notificationCustomModelTitle;

  /// No description provided for @notificationCustomModelBody.
  ///
  /// In en, this message translates to:
  /// **'Have you explored the model creation section? It\'s the perfect time to build your own character and chat with it!'**
  String get notificationCustomModelBody;

  /// No description provided for @notificationDynamicChatTitle.
  ///
  /// In en, this message translates to:
  /// **'The best one! (We\'re not talking about Cortex)'**
  String get notificationDynamicChatTitle;

  /// No description provided for @notificationDynamicChatBody.
  ///
  /// In en, this message translates to:
  /// **'With the dynamic chat feature, the best model is randomly selected for each of your messages. Try it now.'**
  String get notificationDynamicChatBody;

  /// No description provided for @notificationPirateTitle.
  ///
  /// In en, this message translates to:
  /// **'Ahoy, Captain!'**
  String get notificationPirateTitle;

  /// No description provided for @notificationPirateBody.
  ///
  /// In en, this message translates to:
  /// **'The seas are calm, and the wind is at your back. There are new islands (models ğŸ˜‰) to discover in the ocean of Cortex. Gather your crew and set sail!'**
  String get notificationPirateBody;

  /// No description provided for @notificationFortuneCookieTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Fortune Cookie of the Day'**
  String get notificationFortuneCookieTitle;

  /// No description provided for @notificationFortuneCookieBody.
  ///
  /// In en, this message translates to:
  /// **'The advice you get from an AI today could change the course of your life. Click if you\'re curious.'**
  String get notificationFortuneCookieBody;

  /// No description provided for @notificationSingularityTitle.
  ///
  /// In en, this message translates to:
  /// **'wow!'**
  String get notificationSingularityTitle;

  /// No description provided for @notificationSingularityBody.
  ///
  /// In en, this message translates to:
  /// **'nothing happened, just felt like texting. maybe you feel like texting some AIs, what do you say?'**
  String get notificationSingularityBody;

  /// No description provided for @notificationHackerJokeTitle.
  ///
  /// In en, this message translates to:
  /// **'Wanna hack that kid\'s instagram account?'**
  String get notificationHackerJokeTitle;

  /// No description provided for @notificationHackerJokeBody.
  ///
  /// In en, this message translates to:
  /// **'That\'s exactly why the Hacker character is in Cortex. jk jk; don\'t even try it, that\'s illegal.'**
  String get notificationHackerJokeBody;

  /// No description provided for @notificationDetectiveCaseTitle.
  ///
  /// In en, this message translates to:
  /// **'A Case is Waiting to be Solved'**
  String get notificationDetectiveCaseTitle;

  /// No description provided for @notificationDetectiveCaseBody.
  ///
  /// In en, this message translates to:
  /// **'Our Detective character needs your help. Who could Heisenberg be?'**
  String get notificationDetectiveCaseBody;

  /// No description provided for @notificationUpsellFeatureTitle.
  ///
  /// In en, this message translates to:
  /// **'Exclusive to the {targetTier} Plan!'**
  String notificationUpsellFeatureTitle(Object targetTier);

  /// No description provided for @notificationUpsellFeatureBody.
  ///
  /// In en, this message translates to:
  /// **'Hello {currentTier} subscriber! The {targetTier} plan just got the {featureName} feature, which will take your Cortex to the next level. How about an upgrade?'**
  String notificationUpsellFeatureBody(
    Object currentTier,
    Object featureName,
    Object targetTier,
  );

  /// No description provided for @notificationOriginStoryTitle.
  ///
  /// In en, this message translates to:
  /// **'The Birth of Cortex'**
  String get notificationOriginStoryTitle;

  /// No description provided for @notificationOriginStoryBody.
  ///
  /// In en, this message translates to:
  /// **'Did you know we started coding this app at 15 with just a dream? For almost a year, every morning and evening, that dream is in every single line of code.'**
  String get notificationOriginStoryBody;

  /// No description provided for @notificationOpenSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Power to the Community!'**
  String get notificationOpenSourceTitle;

  /// No description provided for @notificationOpenSourceBody.
  ///
  /// In en, this message translates to:
  /// **'Cortex is completely open-source. If you want to check out our code and contribute to our development, our door is always open.'**
  String get notificationOpenSourceBody;

  /// No description provided for @notificationRejectionStoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Grit, Hard Work, Happiness!'**
  String get notificationRejectionStoryTitle;

  /// No description provided for @notificationRejectionStoryBody.
  ///
  /// In en, this message translates to:
  /// **'Cortex was rejected over 20 times and suspended twice by Google Play before it was published. But we believed, and we made it. Never give up on your dreams!'**
  String get notificationRejectionStoryBody;

  /// No description provided for @notificationGGUFSupportTitle.
  ///
  /// In en, this message translates to:
  /// **'Bring Your Own Model!'**
  String get notificationGGUFSupportTitle;

  /// No description provided for @notificationGGUFSupportBody.
  ///
  /// In en, this message translates to:
  /// **'Remember, you can add your own GGUF format AI models to Cortex and use them offline. The power is in your hands.'**
  String get notificationGGUFSupportBody;

  /// No description provided for @notificationThemeCustomizationTitle.
  ///
  /// In en, this message translates to:
  /// **'A Theme for Your Mood'**
  String get notificationThemeCustomizationTitle;

  /// No description provided for @notificationThemeCustomizationBody.
  ///
  /// In en, this message translates to:
  /// **'Have you checked out the theme options in Settings? Personalize Cortex to your liking and color up your chats!'**
  String get notificationThemeCustomizationBody;

  /// No description provided for @notificationShowerThoughtTitle.
  ///
  /// In en, this message translates to:
  /// **'Shower Thought'**
  String get notificationShowerThoughtTitle;

  /// No description provided for @notificationShowerThoughtBody.
  ///
  /// In en, this message translates to:
  /// **'If a watermelon is a fruit, does that technically make watermelon juice a smoothie? You might want to discuss this deep (like, really deep) topic with a model.'**
  String get notificationShowerThoughtBody;

  /// No description provided for @notificationLowBatteryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Battery is Dying... But Mine Isn\'t!'**
  String get notificationLowBatteryTitle;

  /// No description provided for @notificationLowBatteryBody.
  ///
  /// In en, this message translates to:
  /// **'Your phone\'s charge might be running low, but my energy is always at 100%! Plug it in and let\'s keep chatting.'**
  String get notificationLowBatteryBody;

  /// The user-visible name for the main notification channel.
  ///
  /// In en, this message translates to:
  /// **'Cortex Updates'**
  String get channelFcmName;

  /// The user-visible description for the main notification channel.
  ///
  /// In en, this message translates to:
  /// **'Notifications about news, updates and other information from Cortex.'**
  String get channelFcmDescription;

  /// The user-visible name for the engagement notification channel.
  ///
  /// In en, this message translates to:
  /// **'Friendly Reminders'**
  String get channelEngagementName;

  /// The user-visible description for the engagement notification channel.
  ///
  /// In en, this message translates to:
  /// **'Fun notifications to keep you engaged.'**
  String get channelEngagementDescription;

  /// The user-visible name for the greetings notification channel.
  ///
  /// In en, this message translates to:
  /// **'Daily Greetings'**
  String get channelGreetingsName;

  /// The user-visible description for the greetings notification channel.
  ///
  /// In en, this message translates to:
  /// **'The messages like good morning and good night.'**
  String get channelGreetingsDescription;

  /// No description provided for @tagNotFound.
  ///
  /// In en, this message translates to:
  /// **'The tag you entered is invalid or has expired.'**
  String get tagNotFound;

  /// No description provided for @whatIsNew.
  ///
  /// In en, this message translates to:
  /// **'What\'s new?'**
  String get whatIsNew;

  /// No description provided for @onboardingTitle1.
  ///
  /// In en, this message translates to:
  /// **'Hey! We\'re the Cortex Team.'**
  String get onboardingTitle1;

  /// No description provided for @onboardingDesc1.
  ///
  /// In en, this message translates to:
  /// **'It\'s awesome to see you here, {userName}. We\'re a few high school developers who decided to rewrite the rules of the AI industry. It\'s great to meet you! So let\'s get to know each other better.'**
  String onboardingDesc1(String userName);

  /// No description provided for @onboardingTitle2.
  ///
  /// In en, this message translates to:
  /// **'There Were Huge Problems.'**
  String get onboardingTitle2;

  /// No description provided for @onboardingDesc2.
  ///
  /// In en, this message translates to:
  /// **'The AI revolution arrived, but it got stuck at the threshold. With high subscription fees, complex platforms, those who destroy privacy, and those who block accessibility to AI... as long as they were in the game, this threshold could never be crossed.'**
  String get onboardingDesc2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In en, this message translates to:
  /// **'We Couldn\'t Just Stand By.'**
  String get onboardingTitle3;

  /// No description provided for @onboardingDesc3.
  ///
  /// In en, this message translates to:
  /// **'To cross that threshold, we built a platform that is powerful, aesthetic, customizable, easy to use, fully transparent, works both online and offline, and keeps your data only on your device. We gave the power back to where it belongs: you.'**
  String get onboardingDesc3;

  /// No description provided for @onboardingTitle4.
  ///
  /// In en, this message translates to:
  /// **'This Was Never Easy.'**
  String get onboardingTitle4;

  /// No description provided for @onboardingDesc4.
  ///
  /// In en, this message translates to:
  /// **'We were rejected dozens of times, suspended multiple times, received fake warnings, and had to change our brand many times. Through it all and more, we were told it couldn\'t be done. But we never gave up, believing this project belongs to everyone, not just us. And that\'s exactly why we\'re here.'**
  String get onboardingDesc4;

  /// No description provided for @onboardingFinalTitle.
  ///
  /// In en, this message translates to:
  /// **'It\'s Time for a Revolution.'**
  String get onboardingFinalTitle;

  /// No description provided for @onboardingFinalDescription.
  ///
  /// In en, this message translates to:
  /// **'If you\'re seeing this screen, it\'s because we didn\'t give up. And we have no intention of giving up. Come on, let\'s take the AI revolution to the world together. To be a part of this story...'**
  String get onboardingFinalDescription;

  /// No description provided for @onboardingFinalQuestion.
  ///
  /// In en, this message translates to:
  /// **'ARE YOU READY?'**
  String get onboardingFinalQuestion;

  /// No description provided for @onboardingFinalButton.
  ///
  /// In en, this message translates to:
  /// **'YES!'**
  String get onboardingFinalButton;

  /// No description provided for @dude.
  ///
  /// In en, this message translates to:
  /// **'Dude'**
  String get dude;

  /// No description provided for @swipeToContinue.
  ///
  /// In en, this message translates to:
  /// **'Swipe to continue'**
  String get swipeToContinue;

  /// No description provided for @cacheIsNotUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Your Play Store cache is not up-to-date. Please close and reopen the Play Store app, or restart your device.'**
  String get cacheIsNotUpToDate;

  /// No description provided for @continueAsGuest.
  ///
  /// In en, this message translates to:
  /// **'Continue without creating an account'**
  String get continueAsGuest;

  /// No description provided for @guestModeWarning.
  ///
  /// In en, this message translates to:
  /// **'Guest mode has limited features to ensure the best service quality.'**
  String get guestModeWarning;

  /// No description provided for @anonymousEntity.
  ///
  /// In en, this message translates to:
  /// **'Anonymous Entity'**
  String get anonymousEntity;

  /// No description provided for @upgradeAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Complete Your Account'**
  String get upgradeAccountTitle;

  /// No description provided for @upgradeAccountDescription.
  ///
  /// In en, this message translates to:
  /// **'Create an account to unlock more limits.'**
  String get upgradeAccountDescription;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @accountLinkedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Account successfully created!'**
  String get accountLinkedSuccess;

  /// No description provided for @continueWithApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get continueWithApple;

  /// No description provided for @guest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guest;

  /// No description provided for @betterWithAnAccount.
  ///
  /// In en, this message translates to:
  /// **'This section is better with an account!'**
  String get betterWithAnAccount;

  /// No description provided for @restorePurchases.
  ///
  /// In en, this message translates to:
  /// **'Restore Purchases'**
  String get restorePurchases;

  /// No description provided for @annualTotalDescription.
  ///
  /// In en, this message translates to:
  /// **'{price}/year, billed annually'**
  String annualTotalDescription(Object price);

  /// No description provided for @equivalentMonthlyDescription.
  ///
  /// In en, this message translates to:
  /// **'Approximately {price}/month'**
  String equivalentMonthlyDescription(Object price);

  /// No description provided for @confirmDownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to download?'**
  String get confirmDownloadTitle;

  /// No description provided for @downloadSizeDisclosure.
  ///
  /// In en, this message translates to:
  /// **'This model will occupy approximately {size} of space.'**
  String downloadSizeDisclosure(Object size);

  /// No description provided for @emulatorModeWarning.
  ///
  /// In en, this message translates to:
  /// **'This feature is disabled in emulator mode.'**
  String get emulatorModeWarning;

  /// No description provided for @newChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get newChat;

  /// No description provided for @variants.
  ///
  /// In en, this message translates to:
  /// **'Variants'**
  String get variants;

  /// No description provided for @variantsDescription.
  ///
  /// In en, this message translates to:
  /// **'Variants are different versions of the same AI family. We automatically select the best one when you tap the main card, but you can manually choose a specific one here if you prefer!'**
  String get variantsDescription;

  /// No description provided for @fluxChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Flux Chat'**
  String get fluxChatTitle;

  /// No description provided for @fluxChatDescription.
  ///
  /// In en, this message translates to:
  /// **'Flux chats are not saved in chat history on your device or our server.'**
  String get fluxChatDescription;

  /// No description provided for @alwaysBest.
  ///
  /// In en, this message translates to:
  /// **'Always Best'**
  String get alwaysBest;

  /// No description provided for @featuresTitle.
  ///
  /// In en, this message translates to:
  /// **'Features'**
  String get featuresTitle;

  /// No description provided for @useOfflineDescription.
  ///
  /// In en, this message translates to:
  /// **'Chat privately without internet connection.'**
  String get useOfflineDescription;

  /// No description provided for @featureReasoning.
  ///
  /// In en, this message translates to:
  /// **'Deep Thinking'**
  String get featureReasoning;

  /// No description provided for @featureReasoningDescription.
  ///
  /// In en, this message translates to:
  /// **'In Deep Thinking mode, AI thinks through tasks internally to complete them to the best of its ability.'**
  String get featureReasoningDescription;

  /// No description provided for @featureCreateImageTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Image'**
  String get featureCreateImageTitle;

  /// No description provided for @featureCreateImageDescription.
  ///
  /// In en, this message translates to:
  /// **'Generate AI art from text.'**
  String get featureCreateImageDescription;

  /// No description provided for @featureCreateAudioTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Audio'**
  String get featureCreateAudioTitle;

  /// No description provided for @featureCreateAudioDescription.
  ///
  /// In en, this message translates to:
  /// **'Generate sounds or voice from text.'**
  String get featureCreateAudioDescription;

  /// No description provided for @featureCreateVideoTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Video'**
  String get featureCreateVideoTitle;

  /// No description provided for @featureCreateVideoDescription.
  ///
  /// In en, this message translates to:
  /// **'Generate videos from text.'**
  String get featureCreateVideoDescription;

  /// No description provided for @featureStudyTitle.
  ///
  /// In en, this message translates to:
  /// **'Study & Learn'**
  String get featureStudyTitle;

  /// No description provided for @featureStudyDescription.
  ///
  /// In en, this message translates to:
  /// **'Get explanations and summaries.'**
  String get featureStudyDescription;

  /// No description provided for @featureQuizzesTitle.
  ///
  /// In en, this message translates to:
  /// **'Quizzes'**
  String get featureQuizzesTitle;

  /// No description provided for @featureQuizzesDescription.
  ///
  /// In en, this message translates to:
  /// **'Test your knowledge.'**
  String get featureQuizzesDescription;

  /// No description provided for @featureExploreDescription.
  ///
  /// In en, this message translates to:
  /// **'Discover all available models.'**
  String get featureExploreDescription;

  /// No description provided for @myPlan.
  ///
  /// In en, this message translates to:
  /// **'My Plan'**
  String get myPlan;

  /// No description provided for @welcomeOfferBadge.
  ///
  /// In en, this message translates to:
  /// **'Welcome Offer • {time}'**
  String welcomeOfferBadge(String time);

  /// No description provided for @exclusiveOfferBadge.
  ///
  /// In en, this message translates to:
  /// **'Exclusive Offer • {time}'**
  String exclusiveOfferBadge(Object time);

  /// No description provided for @attachmentSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get attachmentSheetTitle;

  /// No description provided for @actionCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get actionCamera;

  /// No description provided for @actionGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get actionGallery;

  /// No description provided for @actionFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get actionFile;

  /// No description provided for @listening.
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get listening;

  /// No description provided for @voiceConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to microphone'**
  String get voiceConnecting;

  /// No description provided for @voiceSpeaking.
  ///
  /// In en, this message translates to:
  /// **'Speaking'**
  String get voiceSpeaking;

  /// No description provided for @voiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Microphone unavailable'**
  String get voiceUnavailable;

  /// No description provided for @defaultViewTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s Up?'**
  String get defaultViewTitle;

  /// No description provided for @defaultViewDescription.
  ///
  /// In en, this message translates to:
  /// **'Cortex is always by your side with hundreds of AI models, offline capabilities, dynamic chat, and much more.'**
  String get defaultViewDescription;

  /// No description provided for @speakTheMessage.
  ///
  /// In en, this message translates to:
  /// **'Speak The Message'**
  String get speakTheMessage;

  /// No description provided for @invalidUsernameFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid username format. Use 3-20 chars, digits, or . - _'**
  String get invalidUsernameFormat;

  /// No description provided for @exclusiveOffer.
  ///
  /// In en, this message translates to:
  /// **'Exclusive Offer'**
  String get exclusiveOffer;

  /// No description provided for @claimOffer.
  ///
  /// In en, this message translates to:
  /// **'Use Offer'**
  String get claimOffer;

  /// No description provided for @continueInOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Continue in Offline Mode'**
  String get continueInOfflineMode;

  /// No description provided for @voiceModeInformation.
  ///
  /// In en, this message translates to:
  /// **'Cortex keeps your data safe by running fully on-device, even in voice chat mode; enjoy seamless conversations!'**
  String get voiceModeInformation;

  /// No description provided for @flowModeDescription.
  ///
  /// In en, this message translates to:
  /// **'In Flow mode, intelligences debate among themselves; you can either sit back and listen or jump in and join the discussion!'**
  String get flowModeDescription;

  /// No description provided for @thought.
  ///
  /// In en, this message translates to:
  /// **'Thought'**
  String get thought;

  /// No description provided for @agentRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get agentRed;

  /// No description provided for @agentBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get agentBlue;

  /// No description provided for @agentGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get agentGreen;

  /// No description provided for @agentYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get agentYellow;

  /// No description provided for @agentPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get agentPurple;

  /// No description provided for @flowMode.
  ///
  /// In en, this message translates to:
  /// **'Flow Mode'**
  String get flowMode;

  /// No description provided for @premium.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get premium;

  /// No description provided for @workInProgress.
  ///
  /// In en, this message translates to:
  /// **'Work In Progress'**
  String get workInProgress;

  /// Context string for Flow Mode with agent name and previous response placeholders.
  ///
  /// In en, this message translates to:
  /// **'Cortex Flow Mode ({agentName}). Previous: {previousResponse}'**
  String flowModeContextParams(String agentName, String previousResponse);

  /// No description provided for @toolReadDocumentDescription.
  ///
  /// In en, this message translates to:
  /// **'Read and extract text content from uploaded documents. Supports PDF, Word (DOCX), Excel (XLSX), PowerPoint (PPTX), and OpenDocument formats. Use this when user has attached a document file.'**
  String get toolReadDocumentDescription;

  /// No description provided for @toolReadDocumentIndexParam.
  ///
  /// In en, this message translates to:
  /// **'The index of the document attachment to read (0-based). Usually 0 for first document.'**
  String get toolReadDocumentIndexParam;

  /// No description provided for @toolStockDescription.
  ///
  /// In en, this message translates to:
  /// **'Get current price and history for stocks (e.g. AAPL, THYAO.IS) and crypto (e.g. BTC-USD).'**
  String get toolStockDescription;

  /// No description provided for @toolStockSymbolParam.
  ///
  /// In en, this message translates to:
  /// **'The ticker symbol (e.g. AAPL, THYAO.IS, BTC-USD).'**
  String get toolStockSymbolParam;

  /// No description provided for @toolWeatherDescription.
  ///
  /// In en, this message translates to:
  /// **'Get current weather for a specific city.'**
  String get toolWeatherDescription;

  /// No description provided for @toolWeatherCityParam.
  ///
  /// In en, this message translates to:
  /// **'The city name (e.g. London, Istanbul).'**
  String get toolWeatherCityParam;

  /// No description provided for @toolPythonDescription.
  ///
  /// In en, this message translates to:
  /// **'Execute Python code in a secure sandbox.'**
  String get toolPythonDescription;

  /// No description provided for @toolPythonCodeParam.
  ///
  /// In en, this message translates to:
  /// **'The Python code to execute.'**
  String get toolPythonCodeParam;

  /// No description provided for @toolCalculateDescription.
  ///
  /// In en, this message translates to:
  /// **'Evaluate a mathematical expression.'**
  String get toolCalculateDescription;

  /// No description provided for @toolCalculateExpressionParam.
  ///
  /// In en, this message translates to:
  /// **'Math expression (e.g. \'3 + 4 * 2\').'**
  String get toolCalculateExpressionParam;

  /// No description provided for @toolChartDescription.
  ///
  /// In en, this message translates to:
  /// **'Generate a chart/graph visualization.'**
  String get toolChartDescription;

  /// No description provided for @toolChartTypeParam.
  ///
  /// In en, this message translates to:
  /// **'Chart type: bar, line, or pie.'**
  String get toolChartTypeParam;

  /// No description provided for @toolChartLabelsParam.
  ///
  /// In en, this message translates to:
  /// **'Labels for chart axes or segments.'**
  String get toolChartLabelsParam;

  /// No description provided for @toolChartDataParam.
  ///
  /// In en, this message translates to:
  /// **'Numeric data values for the chart.'**
  String get toolChartDataParam;

  /// No description provided for @toolChartLabelParam.
  ///
  /// In en, this message translates to:
  /// **'Dataset label for the chart legend.'**
  String get toolChartLabelParam;

  /// No description provided for @toolChartTitleParam.
  ///
  /// In en, this message translates to:
  /// **'Title of the chart.'**
  String get toolChartTitleParam;

  /// No description provided for @openLinkWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'External Link Warning'**
  String get openLinkWarningTitle;

  /// No description provided for @openLinkCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get openLinkCancel;

  /// No description provided for @openLinkConfirm.
  ///
  /// In en, this message translates to:
  /// **'Open Link'**
  String get openLinkConfirm;

  /// No description provided for @webSearchSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get webSearchSources;

  /// No description provided for @offlineUse.
  ///
  /// In en, this message translates to:
  /// **'Use without Internet'**
  String get offlineUse;

  /// No description provided for @archivedConversations.
  ///
  /// In en, this message translates to:
  /// **'Archived Conversations'**
  String get archivedConversations;

  /// No description provided for @noArchivedConversations.
  ///
  /// In en, this message translates to:
  /// **'No archived conversations'**
  String get noArchivedConversations;

  /// No description provided for @unarchive.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get unarchive;

  /// No description provided for @searching.
  ///
  /// In en, this message translates to:
  /// **'Searching'**
  String get searching;

  /// No description provided for @featureWebSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Web Search'**
  String get featureWebSearchTitle;

  /// No description provided for @featureWebSearchDescription.
  ///
  /// In en, this message translates to:
  /// **'Search the web for real-time information'**
  String get featureWebSearchDescription;

  /// No description provided for @ragFeatureTitle.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get ragFeatureTitle;

  /// No description provided for @ragFeatureDescription.
  ///
  /// In en, this message translates to:
  /// **'Chat about your own documents privately'**
  String get ragFeatureDescription;

  /// No description provided for @ragScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Document Chat'**
  String get ragScreenTitle;

  /// No description provided for @ragAddDocuments.
  ///
  /// In en, this message translates to:
  /// **'Add documents'**
  String get ragAddDocuments;

  /// No description provided for @ragEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No documents yet'**
  String get ragEmptyTitle;

  /// No description provided for @ragEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'Add PDF, Word, Excel, PowerPoint or text files to chat about them.'**
  String get ragEmptyDescription;

  /// No description provided for @ragStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get ragStatusReady;

  /// No description provided for @ragStatusIndexing.
  ///
  /// In en, this message translates to:
  /// **'Indexing…'**
  String get ragStatusIndexing;

  /// No description provided for @ragStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get ragStatusFailed;

  /// No description provided for @ragSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String ragSelected(int count);

  /// No description provided for @ragEnableChat.
  ///
  /// In en, this message translates to:
  /// **'Enable document chat'**
  String get ragEnableChat;

  /// No description provided for @ragDisableChat.
  ///
  /// In en, this message translates to:
  /// **'Disable document chat'**
  String get ragDisableChat;

  /// No description provided for @ragActiveDocs.
  ///
  /// In en, this message translates to:
  /// **'{count} documents'**
  String ragActiveDocs(int count);

  /// No description provided for @ragNoSelectionHint.
  ///
  /// In en, this message translates to:
  /// **'Select documents to chat about'**
  String get ragNoSelectionHint;

  /// No description provided for @ragDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this document from the library?'**
  String get ragDeleteConfirm;

  /// No description provided for @ragFileTooBig.
  ///
  /// In en, this message translates to:
  /// **'This file is larger than 10 MB.'**
  String get ragFileTooBig;

  /// No description provided for @ragUnsupportedType.
  ///
  /// In en, this message translates to:
  /// **'This file type is not supported.'**
  String get ragUnsupportedType;

  /// No description provided for @ragAddedToChat.
  ///
  /// In en, this message translates to:
  /// **'Added to document chat'**
  String get ragAddedToChat;

  /// No description provided for @clearMemory.
  ///
  /// In en, this message translates to:
  /// **'Clear Memory'**
  String get clearMemory;

  /// No description provided for @clearMemoryConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to clear your memory?'**
  String get clearMemoryConfirm;

  /// No description provided for @personalization.
  ///
  /// In en, this message translates to:
  /// **'Personalization'**
  String get personalization;

  /// No description provided for @personalizationDescription.
  ///
  /// In en, this message translates to:
  /// **'Personalize your assistant to better suit your needs. Tailor its responses, behavior, and tone to match your unique preferences.'**
  String get personalizationDescription;

  /// No description provided for @memoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get memoryTitle;

  /// No description provided for @memoryDescription.
  ///
  /// In en, this message translates to:
  /// **'AIs recognize you like this.'**
  String get memoryDescription;

  /// No description provided for @noMemoryYet.
  ///
  /// In en, this message translates to:
  /// **'No memories established yet'**
  String get noMemoryYet;

  /// No description provided for @memoryLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Memory limit reached'**
  String get memoryLimitReached;

  /// No description provided for @memoryUpdated.
  ///
  /// In en, this message translates to:
  /// **'Memory updated'**
  String get memoryUpdated;

  /// No description provided for @intelligenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Intelligence'**
  String get intelligenceTitle;

  /// No description provided for @intelligenceDescription.
  ///
  /// In en, this message translates to:
  /// **'AIs communicate with you like this.'**
  String get intelligenceDescription;

  /// No description provided for @customInstructionHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your custom instructions here'**
  String get customInstructionHint;

  /// No description provided for @openLinkWarningMessage.
  ///
  /// In en, this message translates to:
  /// **'You are about to open the following external link:\\n\\n{url}\\n\\nAre you sure you want to proceed?'**
  String openLinkWarningMessage(String url);

  /// No description provided for @featureAudioRecognitionTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Recognition'**
  String get featureAudioRecognitionTitle;

  /// No description provided for @featureAudioRecognitionDescription.
  ///
  /// In en, this message translates to:
  /// **'This model can understand and process audio inputs.'**
  String get featureAudioRecognitionDescription;

  /// No description provided for @featureVideoRecognitionTitle.
  ///
  /// In en, this message translates to:
  /// **'Video Recognition'**
  String get featureVideoRecognitionTitle;

  /// No description provided for @featureVideoRecognitionDescription.
  ///
  /// In en, this message translates to:
  /// **'This model can understand and process video inputs.'**
  String get featureVideoRecognitionDescription;

  /// No description provided for @featureImageRecognitionTitle.
  ///
  /// In en, this message translates to:
  /// **'Image Recognition'**
  String get featureImageRecognitionTitle;

  /// No description provided for @featureImageRecognitionDescription.
  ///
  /// In en, this message translates to:
  /// **'This model can understand and process image inputs.'**
  String get featureImageRecognitionDescription;

  /// No description provided for @featureToolUseTitle.
  ///
  /// In en, this message translates to:
  /// **'Tool Use'**
  String get featureToolUseTitle;

  /// No description provided for @featureToolUseDescription.
  ///
  /// In en, this message translates to:
  /// **'This model can use external tools and APIs.'**
  String get featureToolUseDescription;

  /// No description provided for @videoModels.
  ///
  /// In en, this message translates to:
  /// **'Video Models'**
  String get videoModels;

  /// No description provided for @imageModels.
  ///
  /// In en, this message translates to:
  /// **'Image Models'**
  String get imageModels;

  /// No description provided for @audioModels.
  ///
  /// In en, this message translates to:
  /// **'Audio Models'**
  String get audioModels;

  /// Media type: mediaTypeImage
  ///
  /// In en, this message translates to:
  /// **'image'**
  String get mediaTypeImage;

  /// Media type: mediaTypeVideo
  ///
  /// In en, this message translates to:
  /// **'video'**
  String get mediaTypeVideo;

  /// Media type: mediaTypeAudio
  ///
  /// In en, this message translates to:
  /// **'audio'**
  String get mediaTypeAudio;

  /// Default description when a series lacks one
  ///
  /// In en, this message translates to:
  /// **'{seriesName} is an advanced intelligence showcasing high performance on Cortex.'**
  String defaultSeriesDescription(String seriesName);

  /// Default description when a model lacks one
  ///
  /// In en, this message translates to:
  /// **'{modelName} is a high-performance artificial intelligence integrated within the Cortex ecosystem. Designed to conquer a wide variety of complex tasks, it provides highly reliable and efficient processing capabilities. By offering swift response times and advanced analytical power, it significantly boosts your daily productivity. Operating seamlessly on Cortex\'s secure local infrastructure, this model can assist you across a broad spectrum of tasks, from creative brainstorming to deep technical analysis. Start exploring its full potential today.'**
  String defaultModelDescription(String modelName);

  /// No description provided for @guestLimitBottomSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Love the intelligence of Cortex?'**
  String get guestLimitBottomSheetTitle;

  /// No description provided for @guestLimitBottomSheetText.
  ///
  /// In en, this message translates to:
  /// **'Work with even smarter intelligences, generate more content, chat more, and do much more...'**
  String get guestLimitBottomSheetText;

  /// No description provided for @arts.
  ///
  /// In en, this message translates to:
  /// **'Arts'**
  String get arts;

  /// No description provided for @noArt.
  ///
  /// In en, this message translates to:
  /// **'No Art'**
  String get noArt;

  /// No description provided for @noArtDescription.
  ///
  /// In en, this message translates to:
  /// **'No art; it\'s time to fill the gallery by creating images, videos, audio, and all kinds of content!'**
  String get noArtDescription;

  /// No description provided for @videoPremiumWarning.
  ///
  /// In en, this message translates to:
  /// **'You need an Ultra subscription to generate videos, upgrade now and feel the flow!'**
  String get videoPremiumWarning;

  /// No description provided for @fallbackInfoPanelText.
  ///
  /// In en, this message translates to:
  /// **'Due to some improvements we are making on our server side, the response was generated by Cortex\'s dynamic chat instead of your specifically selected AI. Thank you for your understanding until the process is completed!'**
  String get fallbackInfoPanelText;

  /// No description provided for @falOfflineMessage.
  ///
  /// In en, this message translates to:
  /// **'Due to some improvements we are making on our server side, this intelligence is currently offline. Thank you for your understanding until the process is finished!'**
  String get falOfflineMessage;

  /// No description provided for @errorInsufficientStorage.
  ///
  /// In en, this message translates to:
  /// **'Insufficient storage space to download this model.'**
  String get errorInsufficientStorage;

  /// Notification title when a background chat finishes generating.
  ///
  /// In en, this message translates to:
  /// **'Back to Chat!'**
  String get backgroundChatNotificationTitle;

  /// No description provided for @benefitVideoGeneration.
  ///
  /// In en, this message translates to:
  /// **'Video Generation'**
  String get benefitVideoGeneration;

  /// No description provided for @freeOffer.
  ///
  /// In en, this message translates to:
  /// **'Free Offer'**
  String get freeOffer;

  /// No description provided for @trialMonthlyDescription.
  ///
  /// In en, this message translates to:
  /// **'First {days} days free, then {price}/month'**
  String trialMonthlyDescription(String days, String price);

  /// No description provided for @trialAnnualDescription.
  ///
  /// In en, this message translates to:
  /// **'First {days} days free, then {price}/year'**
  String trialAnnualDescription(String days, String price);

  /// No description provided for @freePlan.
  ///
  /// In en, this message translates to:
  /// **'Free {plan}!'**
  String freePlan(String plan);

  /// No description provided for @pinLimitReached.
  ///
  /// In en, this message translates to:
  /// **'You can pin up to 10 chats.'**
  String get pinLimitReached;

  /// No description provided for @categoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get categoryAll;

  /// No description provided for @categoryFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get categoryFree;

  /// No description provided for @categoryPremium.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get categoryPremium;

  /// No description provided for @categoryVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get categoryVideo;

  /// No description provided for @categoryPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get categoryPhoto;

  /// No description provided for @categoryMasculine.
  ///
  /// In en, this message translates to:
  /// **'Masculine'**
  String get categoryMasculine;

  /// No description provided for @categoryFeminine.
  ///
  /// In en, this message translates to:
  /// **'Feminine'**
  String get categoryFeminine;

  /// No description provided for @categoryInanimate.
  ///
  /// In en, this message translates to:
  /// **'Inanimate'**
  String get categoryInanimate;

  /// Voice picker in settings
  ///
  /// In en, this message translates to:
  /// **'AI Voice'**
  String get voiceSelection;

  /// Voice picker in settings
  ///
  /// In en, this message translates to:
  /// **'Choose the voice Cortex speaks with in voice mode.'**
  String get voiceSelectionDescription;

  /// Voice picker in settings
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get voiceDefaultOption;

  /// Voice picker in settings
  ///
  /// In en, this message translates to:
  /// **'Play sample'**
  String get voicePreview;

  /// Voice picker in settings
  ///
  /// In en, this message translates to:
  /// **'Hello, I am Cortex. How can I help you today?'**
  String get voicePreviewText;

  /// Voice picker in settings
  ///
  /// In en, this message translates to:
  /// **'Could not play the sample. Check your connection or balance.'**
  String get voicePreviewFailed;

  /// Voice picker group heading
  ///
  /// In en, this message translates to:
  /// **'Male voices'**
  String get voiceMale;

  /// Voice picker group heading
  ///
  /// In en, this message translates to:
  /// **'Female voices'**
  String get voiceFemale;

  /// No description provided for @premiumChatGateTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock more'**
  String get premiumChatGateTitle;

  /// No description provided for @premiumChatGateDescription.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Cortex Premium to access this powerful AI model and more.'**
  String get premiumChatGateDescription;

  /// No description provided for @premiumChatGateCta.
  ///
  /// In en, this message translates to:
  /// **'Join Premium'**
  String get premiumChatGateCta;

  /// No description provided for @testPurchaseTitle.
  ///
  /// In en, this message translates to:
  /// **'Test Purchase'**
  String get testPurchaseTitle;

  /// No description provided for @testPurchaseBadge.
  ///
  /// In en, this message translates to:
  /// **'TEST'**
  String get testPurchaseBadge;

  /// No description provided for @testPurchaseNotice.
  ///
  /// In en, this message translates to:
  /// **'Simulated checkout for testing — no real charge is made. This grants {plan} access for {duration}.'**
  String testPurchaseNotice(String plan, String duration);

  /// No description provided for @testPurchaseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Complete Test Purchase'**
  String get testPurchaseConfirm;

  /// No description provided for @testDurationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String testDurationMinutes(int minutes);

  /// No description provided for @testModeInfo.
  ///
  /// In en, this message translates to:
  /// **'Test mode: purchases are simulated and grant short-lived test entitlements — real billing is never involved.'**
  String get testModeInfo;

  /// No description provided for @testSubscriptionManage.
  ///
  /// In en, this message translates to:
  /// **'Cancel Test Subscription'**
  String get testSubscriptionManage;

  /// No description provided for @testPurchaseSuccess.
  ///
  /// In en, this message translates to:
  /// **'Test subscription is now active.'**
  String get testPurchaseSuccess;

  /// No description provided for @testPurchaseRevoked.
  ///
  /// In en, this message translates to:
  /// **'Test subscription cancelled.'**
  String get testPurchaseRevoked;

  /// No description provided for @testPurchaseError.
  ///
  /// In en, this message translates to:
  /// **'Test purchase failed: {message}'**
  String testPurchaseError(String message);

  /// No description provided for @generationImageLabel.
  ///
  /// In en, this message translates to:
  /// **'Generating Image'**
  String get generationImageLabel;

  /// No description provided for @generationVideoLabel.
  ///
  /// In en, this message translates to:
  /// **'Generating Video'**
  String get generationVideoLabel;

  /// No description provided for @generationAudioLabel.
  ///
  /// In en, this message translates to:
  /// **'Generating Audio'**
  String get generationAudioLabel;

  /// No description provided for @generationDocumentLabel.
  ///
  /// In en, this message translates to:
  /// **'Generating Document'**
  String get generationDocumentLabel;

  /// Free tier: daily credits dropped below zero while above the debt floor; Dynamic Chat stays open but degraded.
  ///
  /// In en, this message translates to:
  /// **'Your free credits for today are used up, so answers may be simpler. They renew in {renewalTime}. Upgrade to keep the best intelligence.'**
  String creditWarningFreeDecliningMessage(String renewalTime);

  /// Plus/Pro tiers: credits dropped below zero while above the debt floor; nudges an upgrade.
  ///
  /// In en, this message translates to:
  /// **'Your credits are running low, so answers may be simpler. They renew in {renewalTime}. Upgrade your plan for more usage.'**
  String creditWarningPaidUpgradeMessage(String renewalTime);

  /// Ultra tier: usage dropped below zero while above the debt floor; no upgrade nudge.
  ///
  /// In en, this message translates to:
  /// **'You\'re nearing your usage limit, so answers may be simpler. It renews in {renewalTime}.'**
  String creditWarningUltraMessage(String renewalTime);

  /// Free/Plus/Pro: at or below the debt floor, nothing is sendable until renewal; nudges an upgrade.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used all your credits for today. They renew in {renewalTime}. Upgrade to keep going without limits.'**
  String creditWarningExhaustedMessage(String renewalTime);

  /// Ultra: at or below the debt floor; no higher plan exists, so no upgrade nudge.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached your usage limit for today. It renews in {renewalTime}.'**
  String creditWarningUltraExhaustedMessage(String renewalTime);

  /// Fully worded, localized hour part of the time until the daily credit renewal, filling the {renewalTime} placeholder of the credit warning messages, e.g. '1 hour / 2 hours'. Composed with creditRenewalDurationMinute into a single countdown string — never abbreviated like '4m'.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one {{count} hour} other {{count} hours}}'**
  String creditRenewalDurationHour(int count);

  /// Fully worded, localized minute part of the time until the daily credit renewal, filling the {renewalTime} placeholder of the credit warning messages, e.g. '1 minute / 47 minutes'. Composed with creditRenewalDurationHour into a single countdown string — never abbreviated like '4m'.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one {{count} minute} other {{count} minutes}}'**
  String creditRenewalDurationMinute(int count);

  /// Realtime Voice/Flow daily allowance countdown, shown in the voice overlay while a session is active. Fills the {time} placeholder with an m:ss countdown.
  ///
  /// In en, this message translates to:
  /// **'Voice time left: {time}'**
  String voiceTimeRemaining(String time);

  /// Shown when the daily realtime Voice/Flow allowance is exhausted and the server refused to start a new session.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used today\'s voice time. It renews after midnight.'**
  String get voiceDailyLimitReached;

  /// No description provided for @offlineSetupWelcome.
  ///
  /// In en, this message translates to:
  /// **'Would you like to use Cortex offline?'**
  String get offlineSetupWelcome;

  /// No description provided for @offlineSetupWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Download a model once, then chat on your device without an internet connection. Your messages stay on your device. Online search and cloud media generation still need internet.'**
  String get offlineSetupWelcomeBody;

  /// No description provided for @offlineSetupChoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Your own local Cortex'**
  String get offlineSetupChoiceTitle;

  /// No description provided for @offlineSetupChoiceBody.
  ///
  /// In en, this message translates to:
  /// **'Cortex offers a broad catalogue of offline models. Continue to let us recommend a suitable free model for your device. With Plus, you can choose a specific intelligence from the catalogue.'**
  String get offlineSetupChoiceBody;

  /// No description provided for @offlineSetupChooseSpecific.
  ///
  /// In en, this message translates to:
  /// **'Choose an intelligence'**
  String get offlineSetupChooseSpecific;

  /// No description provided for @offlineSetupContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get offlineSetupContinue;

  /// No description provided for @offlineSetupChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking your device'**
  String get offlineSetupChecking;

  /// No description provided for @offlineSetupCheckingBody.
  ///
  /// In en, this message translates to:
  /// **'We are checking available memory and storage and comparing the catalogue requirements. No model is downloaded until you confirm.'**
  String get offlineSetupCheckingBody;

  /// No description provided for @offlineSetupReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready for offline chat'**
  String get offlineSetupReadyTitle;

  /// No description provided for @offlineSetupReadyBody.
  ///
  /// In en, this message translates to:
  /// **'This recommendation leaves room for your device to keep running smoothly. Download it now, then tap Use Offline when it is ready. You can close this panel while the download continues.'**
  String get offlineSetupReadyBody;

  /// No description provided for @offlineSetupNoMatch.
  ///
  /// In en, this message translates to:
  /// **'We could not safely recommend a model with the available device and catalogue information. Open Offline Models to review the options manually.'**
  String get offlineSetupNoMatch;

  /// No description provided for @featureCreateMusicTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Music'**
  String get featureCreateMusicTitle;

  /// No description provided for @featureCreateMusicDescription.
  ///
  /// In en, this message translates to:
  /// **'Describe the style, mood, duration and lyrics you want. Generate music with a compatible music model, then listen and share it. Uses your media credits.'**
  String get featureCreateMusicDescription;

  /// No description provided for @musicGenerationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No compatible music generator is available in the current catalogue. Please try again later. No music request was sent.'**
  String get musicGenerationUnavailable;

  /// No description provided for @tasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasksTitle;

  /// No description provided for @tasksIntro.
  ///
  /// In en, this message translates to:
  /// **'Keep the things on your mind in one place.'**
  String get tasksIntro;

  /// No description provided for @tasksEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing on your list yet'**
  String get tasksEmptyTitle;

  /// No description provided for @tasksEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add a task and get it off your mind.'**
  String get tasksEmptyBody;

  /// No description provided for @taskNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New task'**
  String get taskNewTitle;

  /// No description provided for @taskInputHint.
  ///
  /// In en, this message translates to:
  /// **'What needs doing?'**
  String get taskInputHint;

  /// No description provided for @taskReminderAdd.
  ///
  /// In en, this message translates to:
  /// **'Add reminder'**
  String get taskReminderAdd;

  /// No description provided for @taskReminderPermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Task saved; notification permission is needed for its reminder.'**
  String get taskReminderPermissionNeeded;

  /// No description provided for @taskReminderMayBeDelayed.
  ///
  /// In en, this message translates to:
  /// **'Reminder saved. Android may delay it because exact alarm access is off.'**
  String get taskReminderMayBeDelayed;

  /// No description provided for @examReminderSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Would you like a reminder to follow up on this?'**
  String get examReminderSuggestion;

  /// No description provided for @examReminderAction.
  ///
  /// In en, this message translates to:
  /// **'Set reminder'**
  String get examReminderAction;

  /// No description provided for @examReminderTaskTitle.
  ///
  /// In en, this message translates to:
  /// **'Follow up on this'**
  String get examReminderTaskTitle;

  /// No description provided for @examReminderNotification.
  ///
  /// In en, this message translates to:
  /// **'Time to follow up'**
  String get examReminderNotification;

  /// No description provided for @pluginsTitle.
  ///
  /// In en, this message translates to:
  /// **'Plugins'**
  String get pluginsTitle;

  /// No description provided for @pluginsInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get pluginsInstalled;

  /// No description provided for @pluginsPopular.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get pluginsPopular;

  /// No description provided for @pluginsAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get pluginsAll;

  /// No description provided for @pluginsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search plugins'**
  String get pluginsSearch;

  /// No description provided for @pluginsMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get pluginsMore;

  /// No description provided for @pluginsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No plugins found'**
  String get pluginsEmpty;

  /// No description provided for @pluginsError.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t refresh plugins. Check your connection.'**
  String get pluginsError;

  /// No description provided for @pluginsConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get pluginsConnect;

  /// No description provided for @pluginsWait.
  ///
  /// In en, this message translates to:
  /// **'Finish in your browser, then return to Cortex.'**
  String get pluginsWait;

  /// No description provided for @pluginsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t verify the connection. Try again.'**
  String get pluginsFailed;

  /// No description provided for @pluginsTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out.'**
  String get pluginsTimeout;

  /// No description provided for @pluginsConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get pluginsConnected;

  /// No description provided for @pluginsPermission.
  ///
  /// In en, this message translates to:
  /// **'Access in chat'**
  String get pluginsPermission;

  /// No description provided for @pluginsAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask every time'**
  String get pluginsAsk;

  /// No description provided for @pluginsAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow without asking'**
  String get pluginsAllow;

  /// No description provided for @pluginsRead.
  ///
  /// In en, this message translates to:
  /// **'Read only'**
  String get pluginsRead;

  /// No description provided for @pluginsOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get pluginsOff;

  /// No description provided for @pluginsDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get pluginsDisconnect;

  /// No description provided for @pluginsDisconnectHint.
  ///
  /// In en, this message translates to:
  /// **'Cortex will lose access to this account.'**
  String get pluginsDisconnectHint;

  /// No description provided for @pluginsActions.
  ///
  /// In en, this message translates to:
  /// **'Available actions'**
  String get pluginsActions;

  /// No description provided for @pluginsReview.
  ///
  /// In en, this message translates to:
  /// **'Review action'**
  String get pluginsReview;

  /// No description provided for @pluginsRun.
  ///
  /// In en, this message translates to:
  /// **'Run once'**
  String get pluginsRun;

  /// No description provided for @pluginsNotice.
  ///
  /// In en, this message translates to:
  /// **'This action will use your connected account. Its result will be shared with the chat model.'**
  String get pluginsNotice;

  /// No description provided for @pluginsUse.
  ///
  /// In en, this message translates to:
  /// **'Use in chat'**
  String get pluginsUse;

  /// No description provided for @skillsTitle.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get skillsTitle;

  /// No description provided for @skillsDescription.
  ///
  /// In en, this message translates to:
  /// **'Ready-made instructions for common tasks'**
  String get skillsDescription;

  /// No description provided for @skillsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search skills'**
  String get skillsSearch;

  /// No description provided for @skillsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No skills found'**
  String get skillsEmpty;

  /// No description provided for @skillsExample.
  ///
  /// In en, this message translates to:
  /// **'Example'**
  String get skillsExample;

  /// No description provided for @skillsWriting.
  ///
  /// In en, this message translates to:
  /// **'Writing'**
  String get skillsWriting;

  /// No description provided for @skillsLearning.
  ///
  /// In en, this message translates to:
  /// **'Learning'**
  String get skillsLearning;

  /// No description provided for @skillsWork.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get skillsWork;

  /// No description provided for @skillsSoftware.
  ///
  /// In en, this message translates to:
  /// **'Software'**
  String get skillsSoftware;

  /// No description provided for @skillsDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily life'**
  String get skillsDaily;

  /// No description provided for @skillEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Write an email'**
  String get skillEmailTitle;

  /// No description provided for @skillEmailDescription.
  ///
  /// In en, this message translates to:
  /// **'Turns a short note into a complete email.'**
  String get skillEmailDescription;

  /// No description provided for @skillEmailExample.
  ///
  /// In en, this message translates to:
  /// **'Ask my manager for Friday off.'**
  String get skillEmailExample;

  /// No description provided for @skillPolishTitle.
  ///
  /// In en, this message translates to:
  /// **'Improve my text'**
  String get skillPolishTitle;

  /// No description provided for @skillPolishDescription.
  ///
  /// In en, this message translates to:
  /// **'Fixes mistakes and makes your text read better.'**
  String get skillPolishDescription;

  /// No description provided for @skillPolishExample.
  ///
  /// In en, this message translates to:
  /// **'Improve this: I am writing for ask about the job.'**
  String get skillPolishExample;

  /// No description provided for @skillTranslateTitle.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get skillTranslateTitle;

  /// No description provided for @skillTranslateDescription.
  ///
  /// In en, this message translates to:
  /// **'Translates naturally and keeps the tone.'**
  String get skillTranslateDescription;

  /// No description provided for @skillTranslateExample.
  ///
  /// In en, this message translates to:
  /// **'Translate this message into German.'**
  String get skillTranslateExample;

  /// No description provided for @skillExplainTitle.
  ///
  /// In en, this message translates to:
  /// **'Explain simply'**
  String get skillExplainTitle;

  /// No description provided for @skillExplainDescription.
  ///
  /// In en, this message translates to:
  /// **'Breaks a hard topic into easy steps.'**
  String get skillExplainDescription;

  /// No description provided for @skillExplainExample.
  ///
  /// In en, this message translates to:
  /// **'How does inflation work?'**
  String get skillExplainExample;

  /// No description provided for @skillFlashcardsTitle.
  ///
  /// In en, this message translates to:
  /// **'Make flashcards'**
  String get skillFlashcardsTitle;

  /// No description provided for @skillFlashcardsDescription.
  ///
  /// In en, this message translates to:
  /// **'Turns a topic or text into study cards.'**
  String get skillFlashcardsDescription;

  /// No description provided for @skillFlashcardsExample.
  ///
  /// In en, this message translates to:
  /// **'Make 10 cards about the human heart.'**
  String get skillFlashcardsExample;

  /// No description provided for @skillMeetingTitle.
  ///
  /// In en, this message translates to:
  /// **'Meeting summary'**
  String get skillMeetingTitle;

  /// No description provided for @skillMeetingDescription.
  ///
  /// In en, this message translates to:
  /// **'Pulls decisions and tasks out of your notes.'**
  String get skillMeetingDescription;

  /// No description provided for @skillMeetingExample.
  ///
  /// In en, this message translates to:
  /// **'Here are my notes from today’s meeting.'**
  String get skillMeetingExample;

  /// No description provided for @skillSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Summarize'**
  String get skillSummaryTitle;

  /// No description provided for @skillSummaryDescription.
  ///
  /// In en, this message translates to:
  /// **'Gives the main points of a long text.'**
  String get skillSummaryDescription;

  /// No description provided for @skillSummaryExample.
  ///
  /// In en, this message translates to:
  /// **'Summarize this article for me.'**
  String get skillSummaryExample;

  /// No description provided for @skillPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Make a plan'**
  String get skillPlanTitle;

  /// No description provided for @skillPlanDescription.
  ///
  /// In en, this message translates to:
  /// **'Splits a goal into clear steps.'**
  String get skillPlanDescription;

  /// No description provided for @skillPlanExample.
  ///
  /// In en, this message translates to:
  /// **'I want to open an online shop in two months.'**
  String get skillPlanExample;

  /// No description provided for @skillCodeReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review code'**
  String get skillCodeReviewTitle;

  /// No description provided for @skillCodeReviewDescription.
  ///
  /// In en, this message translates to:
  /// **'Finds bugs and suggests fixes.'**
  String get skillCodeReviewDescription;

  /// No description provided for @skillCodeReviewExample.
  ///
  /// In en, this message translates to:
  /// **'Review this function for me.'**
  String get skillCodeReviewExample;

  /// No description provided for @skillDebugTitle.
  ///
  /// In en, this message translates to:
  /// **'Find the bug'**
  String get skillDebugTitle;

  /// No description provided for @skillDebugDescription.
  ///
  /// In en, this message translates to:
  /// **'Finds the likely cause of an error.'**
  String get skillDebugDescription;

  /// No description provided for @skillDebugExample.
  ///
  /// In en, this message translates to:
  /// **'Why does my app show this error?'**
  String get skillDebugExample;

  /// No description provided for @skillRecipeTitle.
  ///
  /// In en, this message translates to:
  /// **'Cook with what I have'**
  String get skillRecipeTitle;

  /// No description provided for @skillRecipeDescription.
  ///
  /// In en, this message translates to:
  /// **'Suggests a dish from your ingredients.'**
  String get skillRecipeDescription;

  /// No description provided for @skillRecipeExample.
  ///
  /// In en, this message translates to:
  /// **'I have eggs, tomatoes and cheese.'**
  String get skillRecipeExample;

  /// No description provided for @skillTripTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan a trip'**
  String get skillTripTitle;

  /// No description provided for @skillTripDescription.
  ///
  /// In en, this message translates to:
  /// **'Creates a day-by-day travel plan.'**
  String get skillTripDescription;

  /// No description provided for @skillTripExample.
  ///
  /// In en, this message translates to:
  /// **'Three days in Rome on a small budget.'**
  String get skillTripExample;

  /// No description provided for @pluginsAccess.
  ///
  /// In en, this message translates to:
  /// **'Connect via Composio. When you use this plugin, action details and results are shared with the chat model.'**
  String get pluginsAccess;

  /// No description provided for @markupTool.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get markupTool;

  /// No description provided for @resizeTool.
  ///
  /// In en, this message translates to:
  /// **'Resize'**
  String get resizeTool;

  /// No description provided for @removeSelectionPrompt.
  ///
  /// In en, this message translates to:
  /// **'Edit this PNG. Remove the content in the selected transparent areas and keep those pixels fully transparent (alpha 0). Preserve everything else and return a PNG of the same size.'**
  String get removeSelectionPrompt;

  /// No description provided for @removeTool.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeTool;

  /// No description provided for @autoMemory.
  ///
  /// In en, this message translates to:
  /// **'Save memories automatically'**
  String get autoMemory;

  /// No description provided for @pastMemory.
  ///
  /// In en, this message translates to:
  /// **'Reference memories from past chats'**
  String get pastMemory;

  /// No description provided for @importMemory.
  ///
  /// In en, this message translates to:
  /// **'Import memories'**
  String get importMemory;

  /// No description provided for @exportMemory.
  ///
  /// In en, this message translates to:
  /// **'Export memories'**
  String get exportMemory;

  /// No description provided for @pasteMemory.
  ///
  /// In en, this message translates to:
  /// **'Remove any lines you don’t want to keep.'**
  String get pasteMemory;

  /// No description provided for @jobLabel.
  ///
  /// In en, this message translates to:
  /// **'Occupation'**
  String get jobLabel;

  /// No description provided for @interestLabel.
  ///
  /// In en, this message translates to:
  /// **'Interests'**
  String get interestLabel;

  /// No description provided for @goalLabel.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get goalLabel;

  /// No description provided for @noticePrefs.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get noticePrefs;

  /// No description provided for @quietTime.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get quietTime;

  /// No description provided for @loginMethods.
  ///
  /// In en, this message translates to:
  /// **'Sign-in methods'**
  String get loginMethods;

  /// No description provided for @createdOn.
  ///
  /// In en, this message translates to:
  /// **'Account created'**
  String get createdOn;

  /// No description provided for @switchUser.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get switchUser;

  /// No description provided for @verifyAgain.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again to continue.'**
  String get verifyAgain;

  /// No description provided for @mailNotice.
  ///
  /// In en, this message translates to:
  /// **'Email notifications'**
  String get mailNotice;

  /// No description provided for @memoryManual.
  ///
  /// In en, this message translates to:
  /// **'Added manually'**
  String get memoryManual;

  /// No description provided for @memoryImportSource.
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get memoryImportSource;

  /// No description provided for @memoryChatSource.
  ///
  /// In en, this message translates to:
  /// **'From chat'**
  String get memoryChatSource;

  /// No description provided for @pickFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get pickFile;

  /// No description provided for @customColor.
  ///
  /// In en, this message translates to:
  /// **'Custom color'**
  String get customColor;

  /// No description provided for @photoSource.
  ///
  /// In en, this message translates to:
  /// **'Profile photo'**
  String get photoSource;

  /// No description provided for @memoryAccepted.
  ///
  /// In en, this message translates to:
  /// **'Added / skipped'**
  String get memoryAccepted;

  /// No description provided for @quietHint.
  ///
  /// In en, this message translates to:
  /// **'Reminders during quiet hours are muted.'**
  String get quietHint;

  /// No description provided for @surfaceLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get surfaceLoading;

  /// No description provided for @pluginFilterAIAgents.
  ///
  /// In en, this message translates to:
  /// **'AI Agents'**
  String get pluginFilterAIAgents;

  /// No description provided for @pluginFilterDeveloperTools.
  ///
  /// In en, this message translates to:
  /// **'Developer Tools'**
  String get pluginFilterDeveloperTools;

  /// No description provided for @pluginFilterProductivity.
  ///
  /// In en, this message translates to:
  /// **'Productivity'**
  String get pluginFilterProductivity;

  /// No description provided for @pluginFilterCommunication.
  ///
  /// In en, this message translates to:
  /// **'Communication'**
  String get pluginFilterCommunication;

  /// No description provided for @pluginFilterSocialMedia.
  ///
  /// In en, this message translates to:
  /// **'Social Media'**
  String get pluginFilterSocialMedia;

  /// No description provided for @pluginFilterMarketing.
  ///
  /// In en, this message translates to:
  /// **'Marketing'**
  String get pluginFilterMarketing;

  /// No description provided for @pluginFilterSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get pluginFilterSales;

  /// No description provided for @pluginFilterAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get pluginFilterAnalytics;

  /// No description provided for @pluginFilterCollaboration.
  ///
  /// In en, this message translates to:
  /// **'Collaboration'**
  String get pluginFilterCollaboration;

  /// No description provided for @pluginFilterProjectManagement.
  ///
  /// In en, this message translates to:
  /// **'Project Management'**
  String get pluginFilterProjectManagement;

  /// No description provided for @pluginFilterFinance.
  ///
  /// In en, this message translates to:
  /// **'Finance'**
  String get pluginFilterFinance;

  /// No description provided for @pluginFilterCustomerSupport.
  ///
  /// In en, this message translates to:
  /// **'Customer Support'**
  String get pluginFilterCustomerSupport;

  /// No description provided for @pluginFilterAutomation.
  ///
  /// In en, this message translates to:
  /// **'Automation'**
  String get pluginFilterAutomation;

  /// No description provided for @pluginFilterScheduling.
  ///
  /// In en, this message translates to:
  /// **'Scheduling'**
  String get pluginFilterScheduling;

  /// No description provided for @lookTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize'**
  String get lookTitle;

  /// No description provided for @lookReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get lookReset;

  /// No description provided for @lookEyes.
  ///
  /// In en, this message translates to:
  /// **'Eyes'**
  String get lookEyes;

  /// No description provided for @lookFrames.
  ///
  /// In en, this message translates to:
  /// **'Glasses'**
  String get lookFrames;

  /// No description provided for @lookExtras.
  ///
  /// In en, this message translates to:
  /// **'Extras'**
  String get lookExtras;

  /// No description provided for @lookColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get lookColor;

  /// No description provided for @memoryCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get memoryCopied;

  /// No description provided for @memoryPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get memoryPaste;

  /// No description provided for @memorySendStep.
  ///
  /// In en, this message translates to:
  /// **'1. Send this prompt to your other AI'**
  String get memorySendStep;

  /// No description provided for @memoryReplyStep.
  ///
  /// In en, this message translates to:
  /// **'2. Paste and review the reply'**
  String get memoryReplyStep;

  /// No description provided for @memoryCharacters.
  ///
  /// In en, this message translates to:
  /// **'{used} / {budget} characters'**
  String memoryCharacters(int used, int budget);

  /// No description provided for @memoryExcluded.
  ///
  /// In en, this message translates to:
  /// **'Duplicate, oversized or unsafe lines skipped · {count}'**
  String memoryExcluded(int count);

  /// No description provided for @memoryPasteLimit.
  ///
  /// In en, this message translates to:
  /// **'Paste up to 12,000 characters.'**
  String get memoryPasteLimit;

  /// No description provided for @memoryBatchLimit.
  ///
  /// In en, this message translates to:
  /// **'Import up to 200 facts at a time.'**
  String get memoryBatchLimit;

  /// No description provided for @restoreOldMemory.
  ///
  /// In en, this message translates to:
  /// **'Restore previous memory'**
  String get restoreOldMemory;

  /// No description provided for @restoreOldWarning.
  ///
  /// In en, this message translates to:
  /// **'The owner of the old memories and instructions on this device is unknown. Add them to {name} only if they’re yours. They cannot be transferred to another account later.'**
  String restoreOldWarning(String name);

  /// No description provided for @memoryPrompt.
  ///
  /// In en, this message translates to:
  /// **'Summarize my goals, projects and response preferences in order of importance. Only include facts I shared. Omit guesses, sensitive information and secrets. Write in the first person, one fact per line, without headings, in at most {budget} characters.'**
  String memoryPrompt(int budget);

  /// No description provided for @emailVerified.
  ///
  /// In en, this message translates to:
  /// **'Email verified'**
  String get emailVerified;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @securityDescription.
  ///
  /// In en, this message translates to:
  /// **'Review your account verification and sign-in options.'**
  String get securityDescription;

  /// No description provided for @restoringPurchases.
  ///
  /// In en, this message translates to:
  /// **'Checking purchases…'**
  String get restoringPurchases;

  /// No description provided for @restorePurchasesSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Cortex before restoring purchases.'**
  String get restorePurchasesSignInRequired;

  /// No description provided for @restorePurchasesNoResults.
  ///
  /// In en, this message translates to:
  /// **'No previous purchases were found for this store account.'**
  String get restorePurchasesNoResults;

  /// No description provided for @dataSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Data & Sync'**
  String get dataSyncTitle;

  /// No description provided for @dataSyncDescription.
  ///
  /// In en, this message translates to:
  /// **'Back up your chats and continue them on your other devices.'**
  String get dataSyncDescription;

  /// No description provided for @dataSyncSectionSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get dataSyncSectionSync;

  /// No description provided for @dataSyncCloudSync.
  ///
  /// In en, this message translates to:
  /// **'Cloud sync'**
  String get dataSyncCloudSync;

  /// No description provided for @dataSyncCloudSyncSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Off by default. Your chats stay only on this device unless you turn this on.'**
  String get dataSyncCloudSyncSubtitle;

  /// No description provided for @dataSyncAnonymousNote.
  ///
  /// In en, this message translates to:
  /// **'Cloud sync needs a registered account so you can sign in on your other devices.'**
  String get dataSyncAnonymousNote;

  /// No description provided for @dataSyncWifiOnly.
  ///
  /// In en, this message translates to:
  /// **'Sync over Wi-Fi only'**
  String get dataSyncWifiOnly;

  /// No description provided for @dataSyncChats.
  ///
  /// In en, this message translates to:
  /// **'Sync chat history'**
  String get dataSyncChats;

  /// No description provided for @dataSyncMedia.
  ///
  /// In en, this message translates to:
  /// **'Sync images, documents and media'**
  String get dataSyncMedia;

  /// No description provided for @dataSyncMediaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Uses more storage and data. Files are uploaded once and downloaded on your other devices.'**
  String get dataSyncMediaSubtitle;

  /// No description provided for @dataSyncStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get dataSyncStatus;

  /// No description provided for @dataSyncLastSuccess.
  ///
  /// In en, this message translates to:
  /// **'Last successful sync'**
  String get dataSyncLastSuccess;

  /// No description provided for @dataSyncNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get dataSyncNever;

  /// No description provided for @dataSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get dataSyncNow;

  /// No description provided for @dataSyncStateDisabled.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get dataSyncStateDisabled;

  /// No description provided for @dataSyncStateIdle.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get dataSyncStateIdle;

  /// No description provided for @dataSyncStateSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get dataSyncStateSyncing;

  /// No description provided for @dataSyncStateWaitingWifi.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi'**
  String get dataSyncStateWaitingWifi;

  /// No description provided for @dataSyncStateOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline. Changes will sync when you\'re back online.'**
  String get dataSyncStateOffline;

  /// No description provided for @dataSyncStateError.
  ///
  /// In en, this message translates to:
  /// **'Sync failed. It will be retried automatically.'**
  String get dataSyncStateError;

  /// No description provided for @dataSyncStateSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Sign in to use cloud sync'**
  String get dataSyncStateSignedOut;

  /// No description provided for @dataSyncPending.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change waiting to sync} other{{count} changes waiting to sync}}'**
  String dataSyncPending(int count);

  /// No description provided for @dataSyncSectionStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get dataSyncSectionStorage;

  /// No description provided for @dataSyncDeviceStorage.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get dataSyncDeviceStorage;

  /// No description provided for @dataSyncCloudStorage.
  ///
  /// In en, this message translates to:
  /// **'In the cloud'**
  String get dataSyncCloudStorage;

  /// No description provided for @dataSyncCloudStorageOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on cloud sync to see cloud usage.'**
  String get dataSyncCloudStorageOff;

  /// No description provided for @dataSyncTotalUsed.
  ///
  /// In en, this message translates to:
  /// **'{size} used'**
  String dataSyncTotalUsed(String size);

  /// No description provided for @dataSyncCatChats.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get dataSyncCatChats;

  /// No description provided for @dataSyncCatImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get dataSyncCatImages;

  /// No description provided for @dataSyncCatDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get dataSyncCatDocuments;

  /// No description provided for @dataSyncCatAudio.
  ///
  /// In en, this message translates to:
  /// **'Voice recordings'**
  String get dataSyncCatAudio;

  /// No description provided for @dataSyncCatOtherMedia.
  ///
  /// In en, this message translates to:
  /// **'Other media'**
  String get dataSyncCatOtherMedia;

  /// No description provided for @dataSyncCatModels.
  ///
  /// In en, this message translates to:
  /// **'Downloaded models'**
  String get dataSyncCatModels;

  /// No description provided for @dataSyncCatCache.
  ///
  /// In en, this message translates to:
  /// **'Cache'**
  String get dataSyncCatCache;

  /// No description provided for @dataSyncCatCloudChats.
  ///
  /// In en, this message translates to:
  /// **'Chat history'**
  String get dataSyncCatCloudChats;

  /// No description provided for @dataSyncCatCloudMedia.
  ///
  /// In en, this message translates to:
  /// **'Media files'**
  String get dataSyncCatCloudMedia;

  /// No description provided for @dataSyncClearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get dataSyncClearCache;

  /// No description provided for @dataSyncCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'{size} freed'**
  String dataSyncCacheCleared(String size);

  /// No description provided for @dataSyncManageDownloads.
  ///
  /// In en, this message translates to:
  /// **'Manage downloaded files'**
  String get dataSyncManageDownloads;

  /// No description provided for @dataSyncDownloadsDescription.
  ///
  /// In en, this message translates to:
  /// **'Files downloaded from your cloud copy. Deleting them frees space; they can be downloaded again.'**
  String get dataSyncDownloadsDescription;

  /// No description provided for @dataSyncNoDownloads.
  ///
  /// In en, this message translates to:
  /// **'No downloaded files'**
  String get dataSyncNoDownloads;

  /// No description provided for @dataSyncDeleteAllDownloads.
  ///
  /// In en, this message translates to:
  /// **'Delete all'**
  String get dataSyncDeleteAllDownloads;

  /// No description provided for @dataSyncUnusedFiles.
  ///
  /// In en, this message translates to:
  /// **'Unused files'**
  String get dataSyncUnusedFiles;

  /// No description provided for @dataSyncDeleteFileTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete from this device?'**
  String get dataSyncDeleteFileTitle;

  /// No description provided for @dataSyncDeleteModelBody.
  ///
  /// In en, this message translates to:
  /// **'You can download it again later. Your chats are kept.'**
  String get dataSyncDeleteModelBody;

  /// No description provided for @dataSyncDeleteDocumentBody.
  ///
  /// In en, this message translates to:
  /// **'This document can\'t be recovered. Your chats are kept.'**
  String get dataSyncDeleteDocumentBody;

  /// No description provided for @dataSyncSectionData.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get dataSyncSectionData;

  /// No description provided for @dataSyncExport.
  ///
  /// In en, this message translates to:
  /// **'Export data'**
  String get dataSyncExport;

  /// No description provided for @dataSyncExportPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing your export…'**
  String get dataSyncExportPreparing;

  /// No description provided for @dataSyncDeleteLocal.
  ///
  /// In en, this message translates to:
  /// **'Delete data on this device only'**
  String get dataSyncDeleteLocal;

  /// No description provided for @dataSyncDeleteLocalBody.
  ///
  /// In en, this message translates to:
  /// **'Chats and the files Cortex saved with them will be deleted from this device. Your cloud copy is not affected; if cloud sync is on, your chats will download again.'**
  String get dataSyncDeleteLocalBody;

  /// No description provided for @dataSyncDeleteCloud.
  ///
  /// In en, this message translates to:
  /// **'Delete cloud data only'**
  String get dataSyncDeleteCloud;

  /// No description provided for @dataSyncDeleteCloudBody.
  ///
  /// In en, this message translates to:
  /// **'Your synced chats and media will be removed from Cortex servers and cloud sync will be turned off. Chats on this device are kept.'**
  String get dataSyncDeleteCloudBody;

  /// No description provided for @dataSyncDeleteEverywhere.
  ///
  /// In en, this message translates to:
  /// **'Delete all chat history on all devices'**
  String get dataSyncDeleteEverywhere;

  /// No description provided for @dataSyncDeleteEverywhereBody.
  ///
  /// In en, this message translates to:
  /// **'Your chat history will be deleted from the cloud, from this device, and from every other device signed in to your account the next time it syncs. This cannot be undone.'**
  String get dataSyncDeleteEverywhereBody;

  /// No description provided for @dataSyncNeedsConnection.
  ///
  /// In en, this message translates to:
  /// **'This needs an internet connection.'**
  String get dataSyncNeedsConnection;

  /// No description provided for @dataSyncEnableTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn on cloud sync?'**
  String get dataSyncEnableTitle;

  /// No description provided for @dataSyncEnableStored.
  ///
  /// In en, this message translates to:
  /// **'Stored on Cortex servers'**
  String get dataSyncEnableStored;

  /// No description provided for @dataSyncEnableStoredItems.
  ///
  /// In en, this message translates to:
  /// **'• Your chats: titles, messages and the model used\n• Images, documents and voice recordings, only if you also turn on media sync'**
  String get dataSyncEnableStoredItems;

  /// No description provided for @dataSyncEnableNotStored.
  ///
  /// In en, this message translates to:
  /// **'Not stored'**
  String get dataSyncEnableNotStored;

  /// No description provided for @dataSyncEnableNotStoredItems.
  ///
  /// In en, this message translates to:
  /// **'• Downloaded models, cache and app settings'**
  String get dataSyncEnableNotStoredItems;

  /// No description provided for @dataSyncEnableProtection.
  ///
  /// In en, this message translates to:
  /// **'Your cloud copy is linked to your account and protected by access rules so other users cannot read it. You can turn sync off or delete the cloud copy at any time from this screen.'**
  String get dataSyncEnableProtection;

  /// No description provided for @dataSyncEnableConfirm.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get dataSyncEnableConfirm;

  /// No description provided for @dataSyncUnownedTitle.
  ///
  /// In en, this message translates to:
  /// **'Include older chats?'**
  String get dataSyncUnownedTitle;

  /// No description provided for @dataSyncUnownedBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Cortex cannot tell which account wrote 1 chat on this device.} other{Cortex cannot tell which account wrote {count} chats on this device.}} If someone else has used Cortex here, some may be theirs.\n\nChats you leave out stay on this device, and new messages in them are not synced either.'**
  String dataSyncUnownedBody(int count);

  /// No description provided for @dataSyncUnownedInclude.
  ///
  /// In en, this message translates to:
  /// **'Include them'**
  String get dataSyncUnownedInclude;

  /// No description provided for @dataSyncUnownedExclude.
  ///
  /// In en, this message translates to:
  /// **'Leave them out'**
  String get dataSyncUnownedExclude;

  /// No description provided for @dataSyncDisableTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn off cloud sync?'**
  String get dataSyncDisableTitle;

  /// No description provided for @dataSyncDisableBody.
  ///
  /// In en, this message translates to:
  /// **'What should happen to the chats already stored in the cloud?'**
  String get dataSyncDisableBody;

  /// No description provided for @dataSyncDisableKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep the cloud copy'**
  String get dataSyncDisableKeep;

  /// No description provided for @dataSyncDisableDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete the cloud copy'**
  String get dataSyncDisableDelete;

  /// No description provided for @identity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get identity;

  /// No description provided for @accessoryColors.
  ///
  /// In en, this message translates to:
  /// **'Accessory colors'**
  String get accessoryColors;

  /// No description provided for @voicesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No voices available yet.'**
  String get voicesEmpty;

  /// No description provided for @unlinkExplanation.
  ///
  /// In en, this message translates to:
  /// **'Removing {method} disables sign-in with that method. You can still sign in using {remaining}.'**
  String unlinkExplanation(String method, String remaining);

  /// No description provided for @skillsCustom.
  ///
  /// In en, this message translates to:
  /// **'My skills'**
  String get skillsCustom;

  /// No description provided for @skillsAddFromGithub.
  ///
  /// In en, this message translates to:
  /// **'Add from GitHub'**
  String get skillsAddFromGithub;

  /// No description provided for @skillsGithubLink.
  ///
  /// In en, this message translates to:
  /// **'SKILL.md from a repository or link'**
  String get skillsGithubLink;

  /// No description provided for @skillsGithubHelp.
  ///
  /// In en, this message translates to:
  /// **'Paste a GitHub link to a repository or to a SKILL.md file. You see the instructions before you use the skill.'**
  String get skillsGithubHelp;

  /// No description provided for @skillsGithubAdd.
  ///
  /// In en, this message translates to:
  /// **'Get skill'**
  String get skillsGithubAdd;

  /// No description provided for @skillsGithubInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use an https GitHub link to a repository or a SKILL.md file.'**
  String get skillsGithubInvalid;

  /// No description provided for @skillsGithubNotFound.
  ///
  /// In en, this message translates to:
  /// **'No SKILL.md was found at that link.'**
  String get skillsGithubNotFound;

  /// No description provided for @skillsGithubTooLarge.
  ///
  /// In en, this message translates to:
  /// **'That skill file is too large.'**
  String get skillsGithubTooLarge;

  /// No description provided for @skillsGithubEmpty.
  ///
  /// In en, this message translates to:
  /// **'This file has no instructions to use.'**
  String get skillsGithubEmpty;

  /// No description provided for @skillsGithubTooLong.
  ///
  /// In en, this message translates to:
  /// **'This skill\'s instructions are longer than {max} characters.'**
  String skillsGithubTooLong(int max);

  /// No description provided for @skillsGithubBlocked.
  ///
  /// In en, this message translates to:
  /// **'The safety filter blocked this skill.'**
  String get skillsGithubBlocked;

  /// No description provided for @skillsGithubBusy.
  ///
  /// In en, this message translates to:
  /// **'GitHub\'s request limit was reached. Try again later, or paste the link to the SKILL.md file itself.'**
  String get skillsGithubBusy;

  /// No description provided for @skillsGithubChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a skill'**
  String get skillsGithubChoose;

  /// No description provided for @skillsGithubOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not reach GitHub. Check your connection and try again.'**
  String get skillsGithubOffline;

  /// No description provided for @skillsGithubLimit.
  ///
  /// In en, this message translates to:
  /// **'You can keep up to 20 imported skills. Remove one first.'**
  String get skillsGithubLimit;

  /// No description provided for @skillsDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this skill?'**
  String get skillsDeleteConfirm;

  /// No description provided for @skillsInstructions.
  ///
  /// In en, this message translates to:
  /// **'Instructions'**
  String get skillsInstructions;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'az',
    'cs',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'hu',
    'id',
    'it',
    'ja',
    'ko',
    'nl',
    'no',
    'pt',
    'ru',
    'sv',
    'tr',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'az':
      return AppLocalizationsAz();
    case 'cs':
      return AppLocalizationsCs();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'hu':
      return AppLocalizationsHu();
    case 'id':
      return AppLocalizationsId();
    case 'it':
      return AppLocalizationsIt();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'nl':
      return AppLocalizationsNl();
    case 'no':
      return AppLocalizationsNo();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
    case 'sv':
      return AppLocalizationsSv();
    case 'tr':
      return AppLocalizationsTr();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
