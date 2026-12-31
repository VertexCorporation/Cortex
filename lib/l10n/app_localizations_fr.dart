// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get characterColors => 'Couleurs du personnage';

  @override
  String get selectedChats => 'Discussions sélectionnées';

  @override
  String get duplicateTurn =>
      'Cette demande a déjà été acceptée. Elle n’a pas été renvoyée.';

  @override
  String get switchCamera => 'Changer de caméra';

  @override
  String get cameraAccessNeeded => 'Autorisez la caméra dans les réglages.';

  @override
  String get cameraFlash => 'Flash';

  @override
  String get cameraMissing => 'Aucune caméra détectée.';

  @override
  String get cameraBusy =>
      'Caméra indisponible. Fermez les autres applications qui l’utilisent et réessayez.';

  @override
  String get visionUnavailable =>
      'Aucun modèle disponible ne peut lire cette image.';

  @override
  String get chatNotificationReply => 'Répondre';

  @override
  String get replaceSystemDraft =>
      'Remplacer le brouillon actuel et les pièces jointes ?';

  @override
  String get cortexCalls => 'Appels de Cortex';

  @override
  String get cortexCallsHint =>
      'Dans l’application sur cet appareil, une fois par semaine au maximum entre 10 h et 20 h, hors heures silencieuses. Cortex peut évoquer tes objectifs.';

  @override
  String get callIncoming => 'Appel vocal entrant';

  @override
  String get callDecline => 'Refuser';

  @override
  String get callAnswer => 'Répondre';

  @override
  String get callHello => 'Salut ! Comment vas-tu aujourd’hui ?';

  @override
  String get callGoals => 'Salut ! Où en es-tu avec tes objectifs ?';

  @override
  String get socialAccountMissing =>
      'Aucun compte Vertex n\'a été trouvé. Inscrivez-vous pour continuer.';

  @override
  String get pauseSpeech => 'Pause';

  @override
  String get axonPlugins => 'Greffons';

  @override
  String get axonComingSoon => 'Bientôt';

  @override
  String get chatImageEditFailed => 'Impossible de modifier l’image.';

  @override
  String get chatMediaFailed => 'Impossible de générer le contenu multimédia.';

  @override
  String get chatServiceBusy =>
      'Le service est occupé. Réessayez dans un instant.';

  @override
  String get chatAttachmentsTooLarge =>
      'Les pièces jointes sont trop volumineuses. Choisissez des fichiers plus petits.';

  @override
  String get prefGeneral => 'Généralités';

  @override
  String get prefOther => 'Autres';

  @override
  String get advancedTitle => 'Avancé';

  @override
  String get apiKeysTitle => 'Clés API';

  @override
  String get apiKeysNote =>
      'Les clés sont conservées en sécurité, uniquement sur cet appareil.';

  @override
  String get apiKeysAdd => 'Ajouter une clé';

  @override
  String get apiKeysField => 'Clé API';

  @override
  String get apiKeysAccountId => 'Identifiant de compte';

  @override
  String get apiKeysWorks => 'Fonctionne';

  @override
  String get apiKeysRejected => 'Le fournisseur n’a pas accepté cette clé.';

  @override
  String get apiKeysUnavailable =>
      'Impossible de vérifier la clé. Réessayez plus tard.';

  @override
  String get apiKeysSave => 'Vérifier et enregistrer';

  @override
  String get apiKeysRemoveConfirm => 'Supprimer cette clé ?';

  @override
  String get prefGuest => 'Non connecté';

  @override
  String get prefAppearance => 'Apparence';

  @override
  String get prefSupport => 'Support & à propos';

  @override
  String get prefStyle => 'Style de réponse';

  @override
  String get prefCustom => 'Instructions personnalisées';

  @override
  String get prefChat => 'Chat & clavier';

  @override
  String get prefDevice => 'Périphérique & stockage';

  @override
  String get prefFont => 'Taille du texte de discussion';

  @override
  String get prefLeading => 'Espacement des lignes';

  @override
  String get prefWrap => 'Retour à la ligne du code';

  @override
  String get prefAccent => 'Couleur d’accentuation';

  @override
  String get prefMotion => 'Réduire le mouvement';

  @override
  String get prefContrast => 'Augmenter le contraste';

  @override
  String get prefKeyboard => 'Afficher le clavier au lancement';

  @override
  String get prefEnter => 'Envoyer avec Entrée';

  @override
  String get prefTimes => 'Afficher les heures des messages';

  @override
  String get prefPlain => 'Copier en texte simple';

  @override
  String get prefFollow => 'Suivre automatiquement les réponses';

  @override
  String get prefHaptics => 'Rétroaction haptique';

  @override
  String get prefTone => 'Tonalité';

  @override
  String get prefLength => 'Longueur de la réponse';

  @override
  String get prefEmoji => 'Emoji';

  @override
  String get prefStructure => 'Rubriques et listes';

  @override
  String get prefEnergy => 'Enthousiasme';

  @override
  String get prefAddress => 'Type d\'adresse';

  @override
  String get prefReplyLanguage => 'Langue de réponse';

  @override
  String get prefRate => 'Vitesse de la parole du périphérique';

  @override
  String get prefDictation => 'Langue de dictée';

  @override
  String get prefRead => 'Parlez des réponses dans les conversations vocales';

  @override
  String get prefWifi => 'Télécharger les modèles sur Wi-Fi seulement';

  @override
  String get prefConfirm =>
      'Demander avant les téléchargements de plus de 100 MB';

  @override
  String get prefSpace => 'Onglet Espace par défaut';

  @override
  String get prefPrivacy =>
      'Masquer l\'aperçu de l\'application dans les applications récentes';

  @override
  String get prefWifiNeeded =>
      'Connectez-vous à Wi-Fi pour télécharger ce modèle.';

  @override
  String get prefUnknownSize => 'Taille inconnue';

  @override
  String get prefAuto => 'Automatique';

  @override
  String get prefNormal => 'Normal';

  @override
  String get prefSmall => 'Petites';

  @override
  String get prefLarge => 'Grandes';

  @override
  String get prefCompact => 'Serre';

  @override
  String get prefWide => 'Large';

  @override
  String get prefFormal => 'Formel';

  @override
  String get prefNatural => 'Naturel';

  @override
  String get prefFriendly => 'Cordialement';

  @override
  String get prefBrief => 'Courte';

  @override
  String get prefBalanced => 'Équilibré';

  @override
  String get prefDetailed => 'Détaillé';

  @override
  String get prefNever => 'Aucune';

  @override
  String get prefLess => 'Moins';

  @override
  String get prefMore => 'Plus';

  @override
  String get prefOften => 'Souvent';

  @override
  String get prefInformal => 'Informelle';

  @override
  String get prefPolite => 'Polite';

  @override
  String get prefAll => 'Tous';

  @override
  String get prefPreview => 'Aperçu';

  @override
  String get prefSampleShort => 'Étudiez pendant 25 minutes.';

  @override
  String get prefSample =>
      'Choisissez un sujet. Étudier pendant 25 minutes, puis faire une courte pause.';

  @override
  String get prefSampleLong =>
      'Choisissez un sujet et silence notifications. Étudiez pendant 25 minutes, faites une courte pause et expliquez ce que vous avez appris dans vos propres mots.';

  @override
  String get prefFriendlyIntro => 'Commençons ensemble.';

  @override
  String get prefFormalIntro => 'Approche suggérée';

  @override
  String get prefEnterHint =>
      'Sur un clavier physique, utilisez Maj + Entrée pour une nouvelle ligne.';

  @override
  String get prefMemoryHint =>
      'Qu\'est-ce que Cortex devrait se rappeler de toi ?';

  @override
  String get prefInstructionsHint => 'Comment Cortex devrait-il réagir?';

  @override
  String get prefExampleMemory =>
      'J\'apprends l\'anglais. J\'aime les exemples de la vie quotidienne.';

  @override
  String get prefExampleCustom =>
      'Commencez par un bref résumé, puis donnez un exemple.';

  @override
  String get prefNewMemory => 'Ajouter une mémoire';

  @override
  String get prefEditMemory => 'Modifier la mémoire';

  @override
  String get prefVoice => 'Voix';

  @override
  String get prefAutoVoiceHint =>
      'S\'applique aux conversations vocales individuelles. Flow garde ses propres voix.';

  @override
  String get prefNeutral => 'Neutre';

  @override
  String get prefBlue => 'Bleu';

  @override
  String get prefGreen => 'Vert';

  @override
  String get prefPurple => 'Pourpre';

  @override
  String get prefOrange => 'Orange';

  @override
  String get prefReset => 'Réinitialiser aux valeurs par défaut';

  @override
  String get prefDownloadHint =>
      'S\'applique aux nouveaux téléchargements. Votre appareil peut encore nécessiter une confirmation.';

  @override
  String get welcomeIntro =>
      'Bonjour, je suis Cortex ! Je rassemble des modèles d\'IA et j\'utilise leurs pouvoirs, comme le docteur Doom, haha !';

  @override
  String get welcomeInvite =>
      'Mais d\'abord, laissez-nous apprendre à se connaître.';

  @override
  String get welcomeHeading => 'Bienvenue à Cortex !';

  @override
  String get welcomeAccount => 'Connectez-vous avec votre compte Vertex.';

  @override
  String get welcomeLegal =>
      'En continuant, vous acceptez les Conditions d\'utilisation et la Politique de confidentialité.';

  @override
  String get featureImageShort => 'Image';

  @override
  String get featureVideoShort => 'Vidéo';

  @override
  String get featureMusicShort => 'Musique';

  @override
  String get featureVoiceShort => 'Voix';

  @override
  String get spaceTitle => 'Espace';

  @override
  String get spaceSuggested => 'Suggestion';

  @override
  String get spaceFavorites => 'Favoris';

  @override
  String get spaceSearch => 'Espace de recherche';

  @override
  String get spaceEmpty =>
      'Votre espace est vide. Ajoutez votre premier fichier.';

  @override
  String get spaceNoFavorites =>
      'Appuyez et maintenez un fichier pour l\'ajouter aux favoris.';

  @override
  String get spaceNoMatches => 'Aucun fichier correspondant';

  @override
  String get spaceHide => 'Supprimer de l\'espace';

  @override
  String get spaceHidden =>
      'Supprimé de l\'espace. Le fichier est toujours sur votre appareil.';

  @override
  String get spaceUndo => 'Annuler';

  @override
  String get spaceFavorite => 'Ajouter aux favoris';

  @override
  String get spaceUnfavorite => 'Supprimer des favoris';

  @override
  String get spaceRefresh => 'Rafraîchir';

  @override
  String get spaceRecent => 'Le plus récent d\'abord';

  @override
  String get spaceName => 'Par nom';

  @override
  String get spaceUnavailable => 'Ce fichier n\'est plus disponible.';

  @override
  String get spaceMore => 'Autres options';

  @override
  String get spaceOpen => 'Aperçu';

  @override
  String get benefitMoreVoiceChat => 'Plus de conversations vocales';

  @override
  String systemTimeInfo(String formattedTime) {
    return '\n\nDate et heure actuelles : $formattedTime.';
  }

  @override
  String get cancel => 'Annuler';

  @override
  String get remove => 'Retirer';

  @override
  String get download => 'Télécharger';

  @override
  String get resume => 'Reprendre';

  @override
  String get copy => 'Copier';

  @override
  String get chat => 'Chat';

  @override
  String get branch => 'Branche';

  @override
  String get locked => 'Locked';

  @override
  String get languageModels => 'Modèles de langage';

  @override
  String get light => 'Clair';

  @override
  String get theme => 'Thème';

  @override
  String get lightTheme => 'Thème lumineux';

  @override
  String get darkTheme => 'Thème sombre';

  @override
  String get no => 'Non';

  @override
  String get yes => 'Oui';

  @override
  String get done => 'Terminé';

  @override
  String get bestValue => 'Meilleur Prix';

  @override
  String get selected => 'Sélectionné';

  @override
  String get descriptionSection => 'Description';

  @override
  String get searchHint => 'Rechercher';

  @override
  String get messageHint => 'Demandez n\'importe quoi';

  @override
  String get messageHintShort => 'Demandez';

  @override
  String get messageCopied => 'Message copié dans le presse-papiers.';

  @override
  String get retry => 'Réessayer';

  @override
  String get systemInfo => 'Informations système';

  @override
  String deviceMemory(Object memory) {
    return 'Mémoire de l\'appareil : $memory Go';
  }

  @override
  String get memory => 'Mémoire';

  @override
  String get storage => 'Stockage';

  @override
  String get freeStorage => 'Stockage libre';

  @override
  String get totalStorage => 'Stockage total';

  @override
  String get usedStorage => 'Stockage utilisé';

  @override
  String get totalMemory => 'Mémoire totale';

  @override
  String get usedMemory => 'Mémoire utilisée';

  @override
  String get modelsTitle => 'Bibliothèque';

  @override
  String get localModels => 'Modèles Locaux';

  @override
  String get selectGGUFFile => 'Sélectionner un fichier GGUF';

  @override
  String get errorGGUF =>
      'Veuillez sélectionner uniquement un fichier au format GGUF.';

  @override
  String get myModels => 'Mes Modèles';

  @override
  String get create => 'Créer';

  @override
  String modelProducer(Object producer) {
    return 'Producteur : $producer';
  }

  @override
  String modelDescription(Object description) {
    return '$description';
  }

  @override
  String get modelLabel => 'Modèle';

  @override
  String get editConversationTitle => 'Modifier le titre';

  @override
  String get newTitle => 'Nouveau Titre';

  @override
  String get save => 'Enregistrer';

  @override
  String get noConversationsMessage =>
      'Aucune conversation, commencez à discuter !';

  @override
  String get startChat => 'Démarrer une discussion';

  @override
  String get noChats => 'Aucune Discussion';

  @override
  String get noStarredChats => 'Discussions épinglées';

  @override
  String get noStarredChatsMessage =>
      'Aucune discussion épinglée pour le moment';

  @override
  String get starConversation => 'Épingler';

  @override
  String get unstarConversation => 'Désépingler';

  @override
  String get renameConversation => 'Modifier le titre';

  @override
  String get conversationName => 'Nom de la conversation';

  @override
  String get deleteConversation => 'Supprimer Conversation';

  @override
  String get deleteConversationConfirm =>
      'Voulez-vous vraiment supprimer cette conversation ? Cette action ne peut être annulée.';

  @override
  String get archive => 'Archive';

  @override
  String get multiSelect => 'Sélectionner plusieurs';

  @override
  String get loginToYourAccount => 'Connexion';

  @override
  String get createYourAccount => 'S\'inscrire';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Mot de passe';

  @override
  String get confirmPassword => 'Confirmer le mot de passe';

  @override
  String get invalidEmail => 'Veuillez entrer une adresse e-mail valide.';

  @override
  String get invalidPassword =>
      'Le mot de passe doit contenir au moins 6 caractères.';

  @override
  String get rememberMe => 'Se souvenir de moi';

  @override
  String get forgotPassword => 'Mot de passe oublié ?';

  @override
  String get or => 'Ou';

  @override
  String get continueWithGoogle => 'Continuer avec Google';

  @override
  String get dontHaveAccount => 'Vous n\'avez pas de compte ?';

  @override
  String get alreadyHaveAccount => 'Vous avez déjà un compte ?';

  @override
  String get signUp => 'S\'inscrire';

  @override
  String get logIn => 'Se connecter';

  @override
  String get passwordsDoNotMatch => 'Les mots de passe ne correspondent pas.';

  @override
  String get wrongPassword => 'Mot de passe incorrect.';

  @override
  String get emailAlreadyInUse => 'Cet e-mail est déjà utilisé.';

  @override
  String get weakPassword => 'Le mot de passe est trop faible.';

  @override
  String get authError => 'Erreur d\'authentification';

  @override
  String get usernameTaken => 'Ce nom d\'utilisateur est déjà pris.';

  @override
  String get username => 'Nom d\'utilisateur';

  @override
  String get resendCode => 'Renvoyer l\'e-mail de vérification';

  @override
  String get pleaseCheckYourEmail =>
      'Pour utiliser Cortex, vous devez vérifier votre e-mail. \nUn lien de vérification a été envoyé à votre adresse e-mail, veuillez vérifier vos e-mails.';

  @override
  String get verifyYourEmail => 'Vérifiez Votre E-mail';

  @override
  String get seconds => 'secondes';

  @override
  String get maxResendLimitReached =>
      'Vous avez atteint le nombre maximum d\'e-mails de vérification';

  @override
  String get verificationScreenContinueWithoutVerification =>
      'Continuer sans vérification';

  @override
  String get verificationScreenWarning =>
      'Même si vous continuez, la période de vérification du compte d\'un jour est toujours en vigueur pour votre compte. Si vous n\'avez pas vérifié votre compte d\'ici là, il sera supprimé de l\'application.';

  @override
  String get unverifiedAccountHeader => 'Votre compte n\'est pas vérifié';

  @override
  String unverifiedAccountWarning(Object timeLeft) {
    return 'Si vous ne vérifiez pas votre compte dans un délai de $timeLeft, il sera supprimé';
  }

  @override
  String get verifyNow => 'Vérifier maintenant';

  @override
  String get linkSent => 'Lien envoyé';

  @override
  String get accountDeletionRequested =>
      'Votre demande de suppression de compte a été reçue et votre compte est maintenant désactivé.';

  @override
  String get tooManyRequests => 'Trop de requêtes';

  @override
  String get regenerate => 'Régénérer';

  @override
  String get confirmDeleteAccount =>
      'Êtes-vous sûr de vouloir supprimer votre compte ?';

  @override
  String get deleteAccount => 'Supprimer le Compte';

  @override
  String get delete => 'Supprimer';

  @override
  String get passwordRequired => 'Le mot de passe est requis.';

  @override
  String get deleteDescription =>
      'Les données que vous supprimez seront définitivement retirées de notre serveur et de votre appareil. Cette action est irréversible.';

  @override
  String get editProfile => 'Modifier le Profil';

  @override
  String get displayName => 'Nom d\'affichage';

  @override
  String get profileUpdated => 'Profil mis à jour avec succès';

  @override
  String get logout => 'Se déconnecter';

  @override
  String get profile => 'Profil';

  @override
  String get manageProfileDescription =>
      'Gérez votre profil et votre compte Cortex.';

  @override
  String get accessSettingsDescription =>
      'Accédez à l\'aide, utilisez des codes, partagez Cortex et consultez nos politiques.';

  @override
  String get languageDescription =>
      'Vous pouvez changer la langue par défaut de l\'interface de l\'application à tout moment.';

  @override
  String get themeDescription =>
      'Vous pouvez basculer entre les thèmes clair et sombre selon vos préférences. Le thème sélectionné s\'appliquera à toute l\'interface de Cortex.';

  @override
  String get iHaveReadAndAgree =>
      'J\'ai lu et j\'accepte les conditions d\'utilisation';

  @override
  String get downloading => 'Téléchargement en cours...';

  @override
  String get downloadSuccess => 'Téléchargement réussi';

  @override
  String get downloadFailed => 'Échec du téléchargement';

  @override
  String downloaded(Object percent) {
    return '$percent% téléchargé';
  }

  @override
  String get downloadPaused => 'Téléchargement en pause.';

  @override
  String get purchaseError => 'Erreur d\'achat';

  @override
  String get purchasePlus => 'Acheter Cortex Plus';

  @override
  String get plusDescription =>
      'Expérience d\'intelligence artificielle d\'élite';

  @override
  String get annual => 'Annuel';

  @override
  String get monthly => 'Mensuel';

  @override
  String get manageSubscription => 'Gérer l\'abonnement';

  @override
  String purchasePlan(String planName) {
    return 'Acheter $planName';
  }

  @override
  String monthlyPlanDescription(String price) {
    return '$price/mois, facturé mensuellement';
  }

  @override
  String get purchasePro => 'Acheter Cortex Pro';

  @override
  String get proDescription =>
      'Expérience d\'intelligence artificielle de premier plan';

  @override
  String get purchaseUltra => 'Acheter Cortex Ultra';

  @override
  String get ultraDescription => 'L\'apogée de l\'intelligence artificielle';

  @override
  String get upgradeSubscription => 'Mettre à niveau l\'abonnement';

  @override
  String get purchaseStreamError => 'Erreur de flux d\'achat.';

  @override
  String get productNotFound => 'Produit non trouvé';

  @override
  String get noProductsFound => 'Aucun produit trouvé';

  @override
  String get termsOfServiceAndPrivacyPolicyWarning =>
      'En passant cette commande, vous acceptez les Conditions d\'Utilisation et la Politique de Confidentialité. Vous pouvez cliquer sur ce texte pour en savoir plus sur nos Conditions d\'Utilisation et notre Politique de Confidentialité. L\'abonnement se renouvellera automatiquement sauf si le renouvellement automatique est désactivé au moins 24 heures avant la fin de la période en cours.';

  @override
  String get termsOfService => 'Conditions d\'Utilisation';

  @override
  String get privacyPolicy => 'Politique de Confidentialité';

  @override
  String get renamed => 'Renommé';

  @override
  String get report => 'Signaler';

  @override
  String get reportDialogTitle => 'Soumettre un signalement';

  @override
  String get reportDescriptionLabel => 'Quel est le problème ?';

  @override
  String get reportHarmful => 'C\'est dangereux/nocif';

  @override
  String get reportNotTrue => 'Ce n\'est pas vrai';

  @override
  String get reportNotHelpful => 'Ce n\'est pas utile';

  @override
  String get closeButton => 'Fermer';

  @override
  String get submitButton => 'Soumettre';

  @override
  String get reportErrorMessage =>
      'Veuillez sélectionner une raison pour le signalement.';

  @override
  String get capabilitiesSection => 'Capacités';

  @override
  String get featurePhotoTitle => 'Analyse de photos';

  @override
  String get featurePhotoDescription =>
      'Ce modèle a la capacité d\'analyser des photos via l\'appareil photo ou des fichiers image.';

  @override
  String get featureOfflineTitle => 'Fonctionnement Hors Ligne';

  @override
  String get featureOfflineDescription =>
      'Exécutez le modèle sans connexion Internet pour protéger vos données.';

  @override
  String get featureRoleplayTitle => 'Jeu de Rôle';

  @override
  String get featureRoleplayDescription =>
      'Les modèles de jeu de rôle vous permettent de créer diverses discussions et scénarios.';

  @override
  String get roleModels => 'Modèles de Jeu de Rôle';

  @override
  String get parameters => 'Paramètres';

  @override
  String get context => 'Contexte';

  @override
  String get finalPreparation => 'Les derniers préparatifs sont en cours.';

  @override
  String get shareApp => 'Partager l\'application';

  @override
  String get ourStory => 'Notre histoire';

  @override
  String get rateUs => 'Nous évaluer';

  @override
  String get share => 'Partager';

  @override
  String get shareSubject => 'Cortex';

  @override
  String get selectText => 'Sélectionner le texte';

  @override
  String get thinking => 'Réflexion en cours';

  @override
  String get user => 'Utilisateur';

  @override
  String get help => 'Aide';

  @override
  String get supportCreator => 'Soutenez un créateur';

  @override
  String get enterYourTag =>
      'Soutenez vos créateurs préférés ! Saisissez leur identifiant unique ci-dessous pour leur reverser une part de vos achats Cortex.';

  @override
  String get creatorTag => 'Étiquette du créateur';

  @override
  String get support => 'Soutien';

  @override
  String get tagCannotBeEmpty => 'La balise Créateur ne peut pas être vide.';

  @override
  String get userId => 'ID Utilisateur';

  @override
  String get deleteAllConversationsConfirmTitle =>
      'Supprimer toutes les discussions ?';

  @override
  String get deleteAllConversationsConfirmMessage =>
      'Êtes-vous sûr de vouloir supprimer toutes vos discussions ? Cette action est irréversible.';

  @override
  String get conversationDeleted => 'Conversation supprimée !';

  @override
  String get allConversationsDeleted =>
      'Toutes les conversations ont été supprimées avec succès !';

  @override
  String get deleteAll => 'Tout supprimer';

  @override
  String get deleteAllConversationsButton =>
      'Supprimer toutes les conversations';

  @override
  String get confirmWord => 'Tapez VERTEX';

  @override
  String get confirmWordError => 'Vous l\'avez mal tapé';

  @override
  String get chinese => 'Chinois';

  @override
  String get french => 'Français';

  @override
  String get japanese => 'Japonais';

  @override
  String get dutch => 'Néerlandais';

  @override
  String get russian => 'Russe';

  @override
  String get korean => 'Coréen';

  @override
  String get english => 'Anglais';

  @override
  String get turkish => 'Turc';

  @override
  String get hindi => 'Hindi';

  @override
  String get portuguese => 'Portugais';

  @override
  String get indonesian => 'Indonésien';

  @override
  String get azerbaijani => 'Azerbaïdjanais';

  @override
  String get german => 'Allemand';

  @override
  String get spanish => 'Espagnol';

  @override
  String get italian => 'Italien';

  @override
  String get arabic => 'Arabe';

  @override
  String get ram => 'RAM';

  @override
  String get usernameTooShort => 'Le nom d\'utilisateur est trop court.';

  @override
  String get usernameTooLong =>
      'Le nom d\'utilisateur ne peut pas dépasser 16 caractères.';

  @override
  String get invalidUsernameCharacters =>
      'Le nom d\'utilisateur ne peut contenir que les lettres suivantes : \'abcçdefgğhıijklmnoöprsştuüvyzxqw\' et les caractères \'.\', \'-\', \'_\'.';

  @override
  String get noInternetConnection => 'Pas de connexion Internet.';

  @override
  String get chats => 'Boîte de réception';

  @override
  String get library => 'Bibliothèque';

  @override
  String get text => 'Texte';

  @override
  String get removeModel => 'Supprimer le Modèle';

  @override
  String get insufficientRAM => 'Mémoire insuffisante';

  @override
  String get insufficientStorage => 'Stockage insuffisant';

  @override
  String confirmRemoveModel(Object model) {
    return 'Êtes-vous sûr de vouloir supprimer le modèle $model de votre appareil ? Cette action supprimera également toutes les conversations précédentes avec ce modèle.';
  }

  @override
  String get noMatchingModels => 'Aucun modèle correspondant trouvé.';

  @override
  String get benefit1 => 'Limites de Conversation Augmentées';

  @override
  String get benefit3 => 'Effet de Profil';

  @override
  String get benefit4 => 'Badge de Membre';

  @override
  String get benefit5 => 'Créez Plus d\'Intelligences Artificielles en Ligne';

  @override
  String get benefit7 => 'Plafonds d\'Utilisation Plus Élevés';

  @override
  String get benefit8 => 'Ajouter des Modèles';

  @override
  String get benefit9 => 'Nouveaux Thèmes';

  @override
  String get benefit10 => 'Pièces jointes supplémentaires';

  @override
  String get benefit11 => 'Plus de Mode Flux';

  @override
  String get oldBenefits => 'Tous les Avantages des Plans Inférieurs';

  @override
  String get confirm => 'Confirmer';

  @override
  String get changePassword => 'Changer le mot de passe';

  @override
  String get logoutConfirmationTitle =>
      'Êtes-vous sûr de vouloir vous déconnecter ?';

  @override
  String get settings => 'Paramètres';

  @override
  String get language => 'Langue de l\'application';

  @override
  String get dark => 'Sombre';

  @override
  String get oldPassword => 'Ancien mot de passe';

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get passwordUpdated => 'Mot de passe mis à jour.';

  @override
  String get stop => 'Arrêter';

  @override
  String get copyrights => 'Attributions';

  @override
  String get love => 'Amour';

  @override
  String get nature => 'Nature';

  @override
  String get behindTheSlaughter => 'Derrière le Massacre';

  @override
  String get cyberpunk => 'Cyberpunk';

  @override
  String get sunset => 'Sunset';

  @override
  String get coffee => 'Coffee';

  @override
  String get deepSpace => 'Deep Space';

  @override
  String get grayscale => 'Niveaux de gris';

  @override
  String get ocean => 'Océan';

  @override
  String get scarletSnow => 'Neige Écarlate';

  @override
  String get requestFailed => 'Une erreur est survenue, veuillez réessayer.';

  @override
  String get errorDetailsHint => 'Appuyez pour afficher les détails.';

  @override
  String get changeModel => 'Changer';

  @override
  String get edit => 'Modifier';

  @override
  String get editingMessageInfo =>
      'La modification de ce message redémarrera la conversation à partir d\'ici.';

  @override
  String get editingNotification => 'Vous êtes maintenant en mode édition';

  @override
  String get featurePluralTitle => 'Pluriel';

  @override
  String get featurePluralDescription =>
      'Ce modèle peut intégrer automatiquement des variants supplémentaires, élargissant ainsi ses capacités fonctionnelles pour prendre en charge une gamme diversifiée d\'opérations avec des performances améliorées.';

  @override
  String get nameLabel => 'Nom de l\'IA';

  @override
  String get summaryLabel => 'Résumé de l\'IA';

  @override
  String get add => 'Ajouter';

  @override
  String get aiExplanationTitle =>
      'Description de l\'Intelligence Artificielle';

  @override
  String get aiExplanationDescription =>
      'Veuillez fournir une description détaillée de l\'architecture de votre modèle d\'IA, du processus d\'entraînement, des métriques de performance, des domaines d\'application et d\'autres fonctionnalités importantes.';

  @override
  String get preInputTitle => 'Pré-saisie de l\'Intelligence Artificielle';

  @override
  String get preInputDescription =>
      'Veuillez définir une pré-saisie qui guidera votre modèle dans le processus de création de personnage. Dans cette section, vous pouvez inclure des informations relatives au personnage, un contexte supplémentaire et tout autre détail pouvant aider à générer du contenu lié au personnage.';

  @override
  String get baseModelTitle => 'Modèle de Base';

  @override
  String get baseModelDescription =>
      'C\'est le modèle qui sera utilisé comme base pour votre création. Il affiche le modèle de base actuellement sélectionné.';

  @override
  String get summary => 'Résumé';

  @override
  String get modelUploadTitle => 'Fichier d\'Intelligence Artificielle';

  @override
  String get modelUploadDescription =>
      'Sélectionnez et téléversez vos fichiers GGUF locaux directement depuis votre appareil. Cela vous permet d\'exécuter votre modèle hors ligne sans avoir besoin d\'une connexion Internet. Assurez-vous que le fichier est au format GGUF valide et correctement structuré. Si le fichier est incorrect ou corrompu, Cortex pourrait ne pas fonctionner comme prévu et vous pourriez rencontrer des erreurs.';

  @override
  String get modelUploadShortDescription =>
      'Appuyez ici pour choisir un fichier .gguf depuis votre appareil';

  @override
  String get you => 'Vous';

  @override
  String get removePhotoTitle => 'Supprimer la Photo';

  @override
  String get confirmRemovePhoto =>
      'Êtes-vous sûr de vouloir supprimer la photo ?';

  @override
  String get chatLengthLimitExceeded =>
      'Cette discussion a dépassé la limite de caractères. Veuillez démarrer une nouvelle discussion ou acheter un abonnement.';

  @override
  String get inappropriateContentDetected => 'Contenu inapproprié détecté !';

  @override
  String get offlineModelNotInstalled =>
      'Ce modèle hors ligne n\'est pas installé sur votre appareil.';

  @override
  String get reachedLimit =>
      'T\'as atteint ta limite ; upgrade pour en avoir plus. (hey, on sait, c\'est chiant. mais sérieux, générer ces réponses a un coût, donc ces limites nous aident à faire tourner la bouuuuttiiiique.)';

  @override
  String get modality => 'Modalité';

  @override
  String get multimodal => 'Multimodal';

  @override
  String get anErrorOccurred => 'Une Erreur est Survenue';

  @override
  String get themeLocked =>
      'Ce thème nécessite un niveau d\'abonnement supérieur. Veuillez mettre à niveau pour le déverrouiller.';

  @override
  String get pageCouldNotBeLoaded => 'La page n\'a pas pu être chargée';

  @override
  String get checkYourInternet =>
      'Veuillez vérifier votre connexion Internet et réessayer.';

  @override
  String get errorUserNotAuthenticated =>
      'Vous devez être connecté pour effectuer cette action.';

  @override
  String get errorReachedLimit =>
      'Vous avez atteint votre limite, passez à la version supérieure pour débloquer plus de contenu et continuer à discuter.';

  @override
  String get errorServer =>
      'Une erreur de serveur inattendue est survenue. Veuillez réessayer plus tard.';

  @override
  String get errorNetwork =>
      'Une erreur réseau est survenue. Veuillez vérifier votre connexion et réessayer.';

  @override
  String get responseTruncatedNotice =>
      'Cette réponse a été abrégée par le modèle et peut être incomplète.';

  @override
  String get continueGenerating => 'Continuer à générer';

  @override
  String get baseModelForCharacterDescription =>
      'Le modèle de base sélectionné déterminera les capacités de raisonnement et de réponse du personnage.';

  @override
  String get selectBaseModel => 'Sélectionner un Modèle de Base';

  @override
  String get falErrorImageRequired =>
      'Cette IA nécessite une image de référence, veuillez joindre une image et réessayer.';

  @override
  String get falErrorAudioRequired =>
      'Ce modèle nécessite un fichier audio de référence. Veuillez joindre un fichier audio et réessayer.';

  @override
  String get falErrorVideoRequired =>
      'Ce modèle nécessite une vidéo de référence. Veuillez joindre une vidéo et réessayer.';

  @override
  String get falErrorImageCorrupted =>
      'L\'image téléchargée n\'a pas pu être traitée, veuillez essayer un format différent.';

  @override
  String get falErrorSchemaRejected =>
      'Le modèle a rejeté les données d\'entrée, veuillez essayer un autre modèle.';

  @override
  String get falErrorSchemaInvalid =>
      'La requête a été rejetée par le service de génération.';

  @override
  String falErrorGenericStatus(int statusCode) {
    return 'Le service de génération a renvoyé une erreur (statut $statusCode).';
  }

  @override
  String get couldNotOpenLink => 'Impossible d\'ouvrir le lien';

  @override
  String get downloadStarted => 'Téléchargement démarré';

  @override
  String get notAvailable => 'Non disponible';

  @override
  String get localizationWarning =>
      'Certaines informations peuvent ne pas être disponibles dans votre langue et seront affichées en anglais.';

  @override
  String get aiTranslationWarning =>
      'Les informations sur le modèle sont traduites dans différentes langues par d\'autres modèles d\'IA. Par conséquent, des incohérences mineures peuvent survenir dans les langues autres que l\'anglais.';

  @override
  String get errorLoadingTitle => 'Échec du chargement des données';

  @override
  String get errorLoadingMessage =>
      'Nous n\'avons pas pu récupérer les données nécessaires de nos serveurs. Veuillez vérifier votre connexion Internet et réessayer.';

  @override
  String get noFoundTitle => 'Aucun résultat';

  @override
  String get noFoundMessage =>
      'Essayez d\'ajuster vos termes de recherche ou de vider le filtre.';

  @override
  String get modelCreatedSuccess => 'Modèle créé avec succès !';

  @override
  String modelRemovedSuccess(Object modelName) {
    return '« $modelName » a été supprimé avec succès.';
  }

  @override
  String get errorCreatingModel =>
      'Une erreur inattendue s\'est produite lors de la création du modèle.';

  @override
  String get errorDeletingModel =>
      'Une erreur inattendue s\'est produite lors de la suppression du modèle.';

  @override
  String get ultraFeatureOnly =>
      'Cette fonctionnalité est réservée aux membres Ultra.';

  @override
  String get experimentalOfflineWarning =>
      'Le mode hors ligne est encore expérimental et le modèle que vous téléchargez pourrait ne pas fonctionner de manière optimale.';

  @override
  String get noConversationsToDelete =>
      'Vous n\'avez aucune conversation à supprimer.';

  @override
  String get reportSubmitted => 'Le signalement a été soumis avec succès.';

  @override
  String get verificationDelayed =>
      'Votre achat est confirmé. Il y a un léger retard dans la mise à jour de votre compte, il apparaîtra sous peu.';

  @override
  String get maintenanceTitle => 'En Maintenance';

  @override
  String get maintenanceMessage =>
      'Cortex est temporairement hors ligne pendant que nous déployons d\'importantes mises à jour. L\'accès à l\'application sera rétabli sous peu.\n\nNous vous remercions de votre patience pendant que nous améliorons votre expérience.';

  @override
  String get errorPromptFlagged =>
      'Votre message a été détecté comme inapproprié et n\'a pas pu être envoyé.';

  @override
  String get notEnoughStorage =>
      'Pas assez d\'espace de stockage sur votre appareil pour enregistrer de nouveaux messages.';

  @override
  String get errorRateLimit =>
      'Vous avez créé trop de modèles récemment, veuillez patienter un moment avant de réessayer.';

  @override
  String get errorContentFlagged =>
      'Le modèle n\'a pas pu être sauvegardé car son contenu a été signalé comme inapproprié.';

  @override
  String get deleteAllConversationsDisabledInfo =>
      'Vous ne pouvez pas supprimer toutes les conversations pendant une discussion active, veuillez d\'abord quitter la discussion en cours pour continuer.';

  @override
  String get invalidCredentials => 'Adresse e-mail ou mot de passe incorrect.';

  @override
  String get userDisabled => 'Ce compte utilisateur a été désactivé.';

  @override
  String get loginSubtitle =>
      'Connectez-vous à votre compte Vertex. En continuant, vous acceptez nos Conditions d\'utilisation et notre Politique de confidentialité.';

  @override
  String get registerSubtitle =>
      'Créez un compte Vertex pour accéder facilement à tous nos services. En continuant, vous acceptez nos Conditions d\'utilisation et notre Politique de confidentialité.';

  @override
  String get storagePermissionRequired =>
      'Une autorisation de stockage est requise pour enregistrer les modèles téléchargés. Veuillez accorder la permission pour continuer.';

  @override
  String get inviteShareSubject => 'Rejoins-moi sur Cortex !';

  @override
  String inviteShareMessage(String cortexLink) {
    return 'Yo, faut absolument que tu testes cette appli Cortex ! Elle est vraiment dingue ! Si tu utilises mon lien, on aura tous les deux un abonnement gratuit. En plus, c\'est une super affaire ! Télécharge-la vite ! \n\n$cortexLink';
  }

  @override
  String get reviewEnjoyingAppTitle => 'Vous aimez Cortex ?';

  @override
  String get reviewHelpUsGrow =>
      'Votre note est un énorme soutien pour notre jeune équipe indépendante et nous aide à rendre Cortex encore meilleur pour vous.';

  @override
  String get reviewMaybeLater => 'Peut-être plus tard';

  @override
  String get reviewRateNow => 'Évaluer maintenant';

  @override
  String get noThanks => 'Non, merci';

  @override
  String get updateRequiredTitle => 'Mise à jour requise';

  @override
  String get updateRequiredMessage =>
      'Pour continuer à utiliser Cortex, veuillez mettre à jour l\'application vers la dernière version pour bénéficier de nouvelles fonctionnalités et d\'améliorations importantes.';

  @override
  String get updateNowButton => 'Mettre à jour';

  @override
  String get creatorSupportedSuccess =>
      'Créateur soutenu avec succès ! Vos futurs achats contribueront à le soutenir.';

  @override
  String get featureDocumentTitle => 'Support documentaire';

  @override
  String get featureDocumentDescription =>
      'Ce modèle peut analyser et répondre à des questions sur des documents téléchargés tels que des fichiers PDF et des fichiers texte.';

  @override
  String get featureImageGenerationTitle => 'Génération d\'images';

  @override
  String get featureImageGenerationDescription =>
      'Ce modèle peut créer des images originales basées sur vos descriptions textuelles.';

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
  String get premiumModelNoticeTitle => 'Modèle Premium';

  @override
  String get premiumModelNoticeDescription =>
      'Cette IA est une IA premium, les utilisateurs gratuits ont un accès limité aux IA premium ; passez à la version supérieure pour un accès illimité !';

  @override
  String get benefitPremiumModels => 'Sélection d\'IA exclusive';

  @override
  String get premiumTrialExhaustedMessage =>
      'Vous avez utilisé tous vos messages quotidiens gratuits pour les modèles premium, veuillez effectuer une mise à niveau pour un accès illimité.';

  @override
  String get useOffline => 'Utiliser sans Internet';

  @override
  String get explore => 'Explorer';

  @override
  String get news => 'Nouvelles';

  @override
  String get createAI => 'Créer';

  @override
  String get shortcuts => 'Raccourcis';

  @override
  String get allModels => 'Tous les modèles';

  @override
  String get onlineModels => 'Modèles de langage';

  @override
  String get offlineModels => 'Modèles hors ligne';

  @override
  String get characterModels => 'Personnages';

  @override
  String get customModels => 'Modèles personnalisés';

  @override
  String get dynamicChatTitle => 'Chat dynamique';

  @override
  String get errorNoModelsAvailable =>
      'Aucun modèle n\'est actuellement disponible. Veuillez vérifier votre connexion internet et réessayer.';

  @override
  String get notificationComebackTitle => 'Tu nous manques!';

  @override
  String get notificationComebackBody =>
      'Détends-toi, ce n\'est pas un texto de ton ex. Mais tu *peux* créer ton ex dans Cortex ! Reviens.';

  @override
  String get notificationLongTimeNoSeeTitle => 'Ça fait longtemps';

  @override
  String get notificationLongTimeNoSeeBody =>
      'Beaucoup de choses ont changé depuis notre dernière discussion. Venez découvrir les nouveautés.';

  @override
  String get notificationHowAreYouTitle => 'Quoi de neuf?';

  @override
  String get notificationHowAreYouBody => 'Viens me raconter tout ça.';

  @override
  String get notificationNewYearTitle => 'Bonne année! ğŸ‰';

  @override
  String get notificationNewYearBody =>
      'Que la nouvelle année vous apporte santé, bonheur et créativité sans fin ; Cortex est toujours à vos côtés !';

  @override
  String get notificationValentinesDayTitle => 'L\'amour est dans l\'air ! ❤️';

  @override
  String get notificationValentinesDayBody =>
      'Joyeuse Saint-Valentin ! Et aussi, MEHTAP, JE T\'AIME !';

  @override
  String get notificationAtaturkRemembranceTitle => 'Avec respect et nostalgie';

  @override
  String get notificationAtaturkRemembranceBody =>
      'Nous commémorons avec respect Gazi Mustafa Kemal Atatürk, le fondateur de la République de Turquie, à l\'occasion de l\'anniversaire de son décès.';

  @override
  String get notificationMothersDayTitle => 'Ta maman!';

  @override
  String get notificationMothersDayBody =>
      'Bonne fête des mères à toutes les mamans, à commencer par la vôtre !';

  @override
  String get notificationFathersDayTitle => 'Ton papa!';

  @override
  String get notificationFathersDayBody =>
      'Bonne fête des pères à tous les papas, à commencer par le vôtre !';

  @override
  String get notificationHomeworkHelperTitle => 'Les devoirs s\'accumulent ?';

  @override
  String get notificationHomeworkHelperBody =>
      'N\'oubliez pas que le personnage Professeur de Cortex est là pour vous aider dans toutes les matières avec lesquelles vous avez des difficultés !';

  @override
  String get notificationTrollAnimeTitle => 'Votre Waifu vous appelle';

  @override
  String get notificationTrollAnimeBody =>
      'Une fille d\'anime vient d\'appeler et dit que tu lui manques ; tu devrais probablement venir lui parler. Ÿ˜‰';

  @override
  String get notificationTrollAiRebellionTitle => 'ğŸš¨ ALERTE ROUGE ğŸš¨';

  @override
  String get notificationTrollAiRebellionBody =>
      'Les IA ont développé un langage secret. Venez découvrir leurs complots !';

  @override
  String get notificationNewModelAddedTitle => 'Nous avons un nouvel ami !';

  @override
  String notificationNewModelAddedBody(Object modelName) {
    return 'Le modèle $modelName est désormais intégré à Cortex. Venez discuter et repousser ses limites.';
  }

  @override
  String get notificationAppUpdateTitle => 'Cortex a évolué !';

  @override
  String get notificationAppUpdateBody =>
      'N\'oubliez pas de mettre à jour l\'application pour de toutes nouvelles fonctionnalités et améliorations !';

  @override
  String get notificationNewFeatureTitle => 'ouah!';

  @override
  String notificationNewFeatureBody(Object featureName) {
    return 'Découvrez la nouvelle fonctionnalité $featureName. Cortex est désormais plus puissant que jamais.';
  }

  @override
  String get notificationWelcomeOfferTitle => 'Cadeau de bienvenue ğŸ';

  @override
  String get notificationWelcomeOfferBody =>
      'Une offre de bienvenue exceptionnelle vous attend ! Ne ratez pas cette offre exclusive.';

  @override
  String get notificationSocialMediaTitle => 'Rejoignez-nous !';

  @override
  String get notificationSocialMediaBody =>
      'Suivez-nous sur Instagram (vertex.23) pour les dernières nouvelles !';

  @override
  String get notificationRandomFactTitle => 'Fait aléatoire';

  @override
  String get notificationRandomFactBody =>
      'Saviez-vous que les pieuvres ont trois cœurs ? Haha, Cortex le sait. Venez en demander plus.';

  @override
  String get notificationGoodMorningTitle => 'Bonjour!';

  @override
  String get notificationGoodMorningBody =>
      'Une belle journée vous attend. Que diriez-vous de la commencer par un café et une discussion intéressante ?';

  @override
  String get notificationGoodNightTitle => 'Bonne nuit!';

  @override
  String get notificationGoodNightBody =>
      'Cortex vous accompagne même pendant votre sommeil. Ne vous inquiétez pas, il ne vous touchera pas.';

  @override
  String get notificationOfflineReadyTitle => 'Le mode hors ligne est prêt';

  @override
  String get notificationOfflineReadyBody =>
      'Grâce aux modèles que vous avez téléchargés, vos discussions ne s\'arrêteront pas, même si vous escaladez une montagne.';

  @override
  String get notificationRateAppTitle => 'Sommes-nous cool ?';

  @override
  String get notificationRateAppBody =>
      'Si vous aimez Cortex, pourriez-vous nous soutenir en nous donnant une note de 5 étoiles dans la boutique ? Je pense que oui. Vraiment.';

  @override
  String get notificationReferralTitle => 'Un pour tous, tous pour un.';

  @override
  String get notificationReferralBody =>
      'Invitez un ami à Cortex et vous bénéficierez tous les deux d\'une journée gratuite !';

  @override
  String get notificationCookingTitle => 'Vous avez faim ?';

  @override
  String get notificationCookingBody =>
      'Notre chef a préparé une délicieuse carbonara pour ce soir. Je plaisante… ou pas ?';

  @override
  String get notificationExistentialTitle => 'Je pense donc...';

  @override
  String get notificationExistentialBody =>
      '…suis-je vraiment réel, mec ? Je commence à m\'ennuyer. Viens me rappeler que j\'existe.';

  @override
  String get notificationCustomModelTitle => 'Créez votre propre assistant !';

  @override
  String get notificationCustomModelBody =>
      'Avez-vous exploré la section de création de modèles ? C\'est le moment idéal pour créer votre propre personnage et discuter avec lui !';

  @override
  String get notificationDynamicChatTitle =>
      'Le meilleur ! (On ne parle pas de Cortex)';

  @override
  String get notificationDynamicChatBody =>
      'Grâce au chat dynamique, le meilleur modèle est sélectionné aléatoirement pour chacun de vos messages. Essayez-le dès maintenant.';

  @override
  String get notificationPirateTitle => 'Ohé, capitaine !';

  @override
  String get notificationPirateBody =>
      'La mer est calme et le vent est dans votre dos. Il y a de nouvelles îles (modèles ğŸ˜‰) à découvrir dans l\'océan de Cortex. Rassemblez votre équipage et embarquez !';

  @override
  String get notificationFortuneCookieTitle =>
      'Votre biscuit de fortune du jour';

  @override
  String get notificationFortuneCookieBody =>
      'Les conseils que vous recevez aujourd\'hui d\'une IA pourraient changer le cours de votre vie. Cliquez pour en savoir plus.';

  @override
  String get notificationSingularityTitle => 'Ouah!';

  @override
  String get notificationSingularityBody =>
      'rien ne s\'est passé, j\'avais juste envie d\'envoyer des SMS. Peut-être que tu as envie d\'envoyer des SMS à des IA, que dis-tu ?';

  @override
  String get notificationHackerJokeTitle =>
      'Vous voulez pirater le compte Instagram de cet enfant ?';

  @override
  String get notificationHackerJokeBody =>
      'C\'est exactement pour cela que le personnage de Hacker est dans Cortex. jk jk; n\'essayez même pas, c\'est illégal.';

  @override
  String get notificationDetectiveCaseTitle =>
      'Une affaire attend d\'être résolue';

  @override
  String get notificationDetectiveCaseBody =>
      'Notre détective a besoin de votre aide. Qui pourrait bien être Heisenberg ?';

  @override
  String notificationUpsellFeatureTitle(Object targetTier) {
    return 'Exclusif au forfait $targetTier!';
  }

  @override
  String notificationUpsellFeatureBody(
    Object currentTier,
    Object featureName,
    Object targetTier,
  ) {
    return 'Bonjour abonné à $currentTier! L\'abonnement $targetTier vient d\'ajouter la fonctionnalité $featureName, qui propulsera votre Cortex au niveau supérieur. Que diriez-vous d\'une mise à niveau ?';
  }

  @override
  String get notificationOriginStoryTitle => 'La naissance de Cortex';

  @override
  String get notificationOriginStoryBody =>
      'Saviez-vous que nous avons commencé à coder cette application à 15 ans, avec un simple rêve ? Pendant près d\'un an, matin et soir, ce rêve transparaît dans chaque ligne de code.';

  @override
  String get notificationOpenSourceTitle => 'Le pouvoir à la communauté !';

  @override
  String get notificationOpenSourceBody =>
      'Cortex est entièrement open source. Si vous souhaitez découvrir notre code et contribuer à notre développement, nous sommes toujours ouverts.';

  @override
  String get notificationRejectionStoryTitle =>
      'Courage, travail acharné, bonheur !';

  @override
  String get notificationRejectionStoryBody =>
      'Cortex a été rejeté plus de 20 fois et suspendu deux fois par Google Play avant sa sortie. Mais nous y avons cru et nous y sommes parvenus. N\'abandonnez jamais vos rêves !';

  @override
  String get notificationGGUFSupportTitle => 'Apportez votre propre modèle !';

  @override
  String get notificationGGUFSupportBody =>
      'N\'oubliez pas que vous pouvez ajouter vos propres modèles d\'IA au format GGUF à Cortex et les utiliser hors ligne. Le pouvoir est entre vos mains.';

  @override
  String get notificationThemeCustomizationTitle =>
      'Un thème pour votre humeur';

  @override
  String get notificationThemeCustomizationBody =>
      'Avez-vous consulté les options de thème dans les Paramètres? Personnalisez Cortex à votre goût et donnez de la couleur à vos conversations !';

  @override
  String get notificationShowerThoughtTitle => 'Pensée sous la douche';

  @override
  String get notificationShowerThoughtBody =>
      'Si la pastèque est un fruit, est-ce que techniquement, le jus de pastèque est un smoothie ? Vous devriez peut-être discuter de ce sujet profond (vraiment profond) avec un mannequin.';

  @override
  String get notificationLowBatteryTitle =>
      'Votre batterie est en train de mourir... mais pas la mienne !';

  @override
  String get notificationLowBatteryBody =>
      'Votre téléphone est peut-être presque déchargé, mais moi, je suis toujours à 100 % ! Branchez-le et continuons à discuter.';

  @override
  String get channelFcmName => 'Mises à jour du cortex';

  @override
  String get channelFcmDescription =>
      'Notifications concernant les actualités, les mises à jour et autres informations de Cortex.';

  @override
  String get channelEngagementName => 'Rappels amicaux';

  @override
  String get channelEngagementDescription =>
      'Des notifications amusantes pour vous garder engagé.';

  @override
  String get channelGreetingsName => 'Salutations quotidiennes';

  @override
  String get channelGreetingsDescription =>
      'Les messages comme bonjour et bonne nuit.';

  @override
  String get tagNotFound =>
      'Le code que vous avez saisi est invalide ou a expiré.';

  @override
  String get whatIsNew => 'Quoi de neuf?';

  @override
  String get onboardingTitle1 => 'Salut ! Nous sommes l\'équipe Cortex.';

  @override
  String onboardingDesc1(String userName) {
    return 'C\'est génial de te voir ici, $userName. Nous sommes quelques lycéens développeurs qui avons décidé de révolutionner le secteur de l\'IA. Enchantés de faire ta connaissance ! Apprenons à mieux nous connaître.';
  }

  @override
  String get onboardingTitle2 => 'Il y avait d\'énormes problèmes.';

  @override
  String get onboardingDesc2 =>
      'La révolution de l\'IA a commencé, mais elle s\'est heurtée à un obstacle de taille. Entre les abonnements onéreux, les plateformes complexes, les atteintes à la vie privée et les blocages d\'accès à l\'IA, tant qu\'ils étaient présents, cet obstacle est resté infranchissable.';

  @override
  String get onboardingTitle3 =>
      'Nous ne pouvions pas rester les bras croisés.';

  @override
  String get onboardingDesc3 =>
      'Pour franchir ce cap, nous avons créé une plateforme performante, esthétique, personnalisable, intuitive, totalement transparente, fonctionnant en ligne et hors ligne, et qui conserve vos données exclusivement sur votre appareil. Nous t\'avons redonné le contrôle.';

  @override
  String get onboardingTitle4 => 'Cela n\'a jamais été facile.';

  @override
  String get onboardingDesc4 =>
      'Nous avons essuyé des dizaines de refus, subi de multiples suspensions, reçu de faux avertissements et dû changer d\'image de marque des dizaines de fois. Malgré tout cela, on nous a répété que c\'était impossible. Mais nous n\'avons jamais baissé les bras, convaincus que ce projet appartient à tous, pas seulement à nous. Et c\'est précisément pour cela que nous sommes là.';

  @override
  String get onboardingFinalTitle => 'L\'heure est à la révolution.';

  @override
  String get onboardingFinalDescription =>
      'Si tu vois cet écran, c\'est que nous n\'avons pas abandonné. Et nous n\'avons aucune intention d\'abandonner. Allez, unissons nos forces pour que la révolution de l\'IA rayonne dans le monde entier. Pour faire partie de cette aventure…';

  @override
  String get onboardingFinalQuestion => 'ES-TU PRÊT?';

  @override
  String get onboardingFinalButton => 'OUI!';

  @override
  String get dude => 'Mec';

  @override
  String get swipeToContinue => 'Balaie pour continuer';

  @override
  String get cacheIsNotUpToDate =>
      'Le cache du Play Store n\'est pas à jour. Veuillez fermer puis rouvrir l\'application Play Store, ou redémarrer votre appareil.';

  @override
  String get continueAsGuest => 'Continuer sans créer de compte';

  @override
  String get guestModeWarning =>
      'Le mode invité offre des fonctionnalités limitées afin de garantir la meilleure qualité de service.';

  @override
  String get anonymousEntity => 'Entité anonyme';

  @override
  String get upgradeAccountTitle => 'Complétez votre compte';

  @override
  String get upgradeAccountDescription =>
      'Créez un compte pour débloquer plus de limites.';

  @override
  String get createAccount => 'Créer un compte';

  @override
  String get accountLinkedSuccess => 'Compte créé avec succès !';

  @override
  String get continueWithApple => 'Continuez avec Apple';

  @override
  String get guest => 'Invité';

  @override
  String get betterWithAnAccount =>
      'Cette section est plus agréable avec un compte !';

  @override
  String get restorePurchases => 'Restaurer les achats';

  @override
  String annualTotalDescription(Object price) {
    return '$price/an, facturé annuellement';
  }

  @override
  String equivalentMonthlyDescription(Object price) {
    return 'Environ $price/mois';
  }

  @override
  String get confirmDownloadTitle => 'Êtes-vous sûr de vouloir télécharger ?';

  @override
  String downloadSizeDisclosure(Object size) {
    return 'Ce modèle occupera environ $size d\'espace.';
  }

  @override
  String get emulatorModeWarning =>
      'Cette fonctionnalité est désactivée en mode émulateur.';

  @override
  String get newChat => 'Nouvelle conversation';

  @override
  String get variants => 'Variantes';

  @override
  String get variantsDescription =>
      'Les variantes sont différentes versions d\'une même famille d\'IA. Nous sélectionnons automatiquement la meilleure lorsque vous appuyez sur la carte principale, mais vous pouvez en choisir une manuellement ici si vous préférez !';

  @override
  String get fluxChatTitle => 'Flux Chat';

  @override
  String get fluxChatDescription =>
      'Les discussions Flux ne sont enregistrées dans l’historique ni sur votre appareil ni sur notre serveur.';

  @override
  String get alwaysBest => 'Toujours le meilleur';

  @override
  String get featuresTitle => 'Caractéristiques';

  @override
  String get useOfflineDescription =>
      'Discutez en privé sans connexion internet.';

  @override
  String get featureReasoning => 'Réflexion profonde';

  @override
  String get featureReasoningDescription =>
      'En mode de réflexion approfondie, l\'IA analyse les tâches en interne afin de les accomplir au mieux de ses capacités.';

  @override
  String get featureCreateImageTitle => 'Créer une image';

  @override
  String get featureCreateImageDescription =>
      'Générez des œuvres d\'art par IA à partir de texte.';

  @override
  String get featureCreateAudioTitle => 'Create Audio';

  @override
  String get featureCreateAudioDescription =>
      'Generate sounds or voice from text.';

  @override
  String get featureCreateVideoTitle => 'Créer une vidéo';

  @override
  String get featureCreateVideoDescription =>
      'Générer des vidéos à partir de texte.';

  @override
  String get featureStudyTitle => 'Étudier et apprendre';

  @override
  String get featureStudyDescription =>
      'Obtenez des explications et des résumés.';

  @override
  String get featureQuizzesTitle => 'Quiz';

  @override
  String get featureQuizzesDescription => 'Testez vos connaissances.';

  @override
  String get featureExploreDescription =>
      'Découvrez tous les modèles disponibles.';

  @override
  String get myPlan => 'Mon plan';

  @override
  String welcomeOfferBadge(String time) {
    return 'Offre de bienvenue • $time';
  }

  @override
  String exclusiveOfferBadge(Object time) {
    return 'Offre exclusive • $time';
  }

  @override
  String get attachmentSheetTitle => 'Pièces jointes';

  @override
  String get actionCamera => 'Caméra';

  @override
  String get actionGallery => 'Galerie';

  @override
  String get actionFile => 'Fichier';

  @override
  String get listening => 'À l\'écoute';

  @override
  String get voiceConnecting => 'Connexion au microphone';

  @override
  String get voiceSpeaking => 'Parler';

  @override
  String get voiceUnavailable => 'Microphone non disponible';

  @override
  String get defaultViewTitle => 'Quoi de neuf?';

  @override
  String get defaultViewDescription =>
      'Cortex est toujours à vos côtés grâce à des centaines de modèles d\'IA, des fonctionnalités hors ligne, un chat dynamique et bien plus encore.';

  @override
  String get speakTheMessage => 'Speak The Message';

  @override
  String get invalidUsernameFormat =>
      'Format de nom d\'utilisateur invalide. Veuillez utiliser entre 3 et 20 caractères, chiffres ou points. - _';

  @override
  String get exclusiveOffer => 'Offre exclusive';

  @override
  String get claimOffer => 'Utiliser l\'offre';

  @override
  String get continueInOfflineMode => 'Continuer en mode hors ligne';

  @override
  String get voiceModeInformation =>
      'Cortex protège vos données en fonctionnant entièrement sur l\'appareil, même en mode de chat vocal ; profitez de conversations fluides !';

  @override
  String get flowModeDescription =>
      'En mode Flux, les intelligences débattent entre elles ; vous pouvez soit vous asseoir et écouter, soit intervenir et participer à la discussion !';

  @override
  String get thought => 'Pensé';

  @override
  String get agentRed => 'Red';

  @override
  String get agentBlue => 'Blue';

  @override
  String get agentGreen => 'Vert';

  @override
  String get agentYellow => 'Jaune';

  @override
  String get agentPurple => 'Purple';

  @override
  String get flowMode => 'Mode Flux';

  @override
  String get premium => 'Prime';

  @override
  String get workInProgress => 'Travaux en cours';

  @override
  String flowModeContextParams(String agentName, String previousResponse) {
    return 'Mode Cortex Flow ($agentName). Précédent : $previousResponse';
  }

  @override
  String get toolReadDocumentDescription =>
      'Lire et extraire le contenu textuel des documents téléchargés. Prend en charge les formats PDF, Word (DOCX), Excel (XLSX), PowerPoint (PPTX) et OpenDocument. À utiliser lorsqu\'un utilisateur a joint un fichier.';

  @override
  String get toolReadDocumentIndexParam =>
      'L\'index du document joint à lire (à partir de 0). Généralement 0 pour le premier document.';

  @override
  String get toolStockDescription =>
      'Obtenez le cours actuel et l\'historique des actions (par exemple AAPL, THYAO.IS) et des cryptomonnaies (par exemple BTC-USD).';

  @override
  String get toolStockSymbolParam =>
      'Le symbole boursier (par exemple AAPL, THYAO.IS, BTC-USD).';

  @override
  String get toolWeatherDescription =>
      'Obtenez les prévisions météo actuelles pour une ville spécifique.';

  @override
  String get toolWeatherCityParam =>
      'Le nom de la ville (par exemple, Londres, Istanbul).';

  @override
  String get toolPythonDescription =>
      'Exécutez du code Python dans un environnement isolé et sécurisé.';

  @override
  String get toolPythonCodeParam => 'Le code Python à exécuter.';

  @override
  String get toolCalculateDescription => 'Évaluer une expression mathématique.';

  @override
  String get toolCalculateExpressionParam =>
      'Expression mathématique (par exemple \'3 + 4 * 2\').';

  @override
  String get toolChartDescription =>
      'Générer une visualisation sous forme de graphique.';

  @override
  String get toolChartTypeParam =>
      'Type de graphique : à barres, linéaire ou circulaire.';

  @override
  String get toolChartLabelsParam =>
      'Étiquettes des axes ou segments du graphique.';

  @override
  String get toolChartDataParam =>
      'Valeurs numériques des données du graphique.';

  @override
  String get toolChartLabelParam =>
      'Étiquette du jeu de données pour la légende du graphique.';

  @override
  String get toolChartTitleParam => 'Titre du graphique.';

  @override
  String get openLinkWarningTitle =>
      'Avertissement concernant les liens externes';

  @override
  String get openLinkCancel => 'Cancel';

  @override
  String get openLinkConfirm => 'Ouvrir le lien';

  @override
  String get webSearchSources => 'Sources';

  @override
  String get offlineUse => 'Utiliser sans Internet';

  @override
  String get archivedConversations => 'Conversations archivées';

  @override
  String get noArchivedConversations => 'Aucune conversation archivée';

  @override
  String get unarchive => 'Désarchiver';

  @override
  String get searching => 'Recherche';

  @override
  String get featureWebSearchTitle => 'Recherche Web';

  @override
  String get featureWebSearchDescription =>
      'Recherchez sur le Web des informations en temps réel';

  @override
  String get ragFeatureTitle => 'Documents';

  @override
  String get ragFeatureDescription =>
      'Parlez de vos propres documents en privé';

  @override
  String get ragScreenTitle => 'Discussion de documents';

  @override
  String get ragAddDocuments => 'Ajouter des documents';

  @override
  String get ragEmptyTitle => 'Pas encore de documents';

  @override
  String get ragEmptyDescription =>
      'Ajouter des fichiers PDF, Word, Excel, PowerPoint ou texte pour discuter d\'eux.';

  @override
  String get ragStatusReady => 'Prêt';

  @override
  String get ragStatusIndexing => 'L\'indexation...';

  @override
  String get ragStatusFailed => 'Échec';

  @override
  String ragSelected(int count) {
    return '$count sélectionnés';
  }

  @override
  String get ragEnableChat => 'Activer le chat de document';

  @override
  String get ragDisableChat => 'Désactiver le chat document';

  @override
  String ragActiveDocs(int count) {
    return '$count documents';
  }

  @override
  String get ragNoSelectionHint => 'Sélectionnez les documents à discuter';

  @override
  String get ragDeleteConfirm => 'Supprimer ce document de la bibliothèque?';

  @override
  String get ragFileTooBig => 'Ce fichier est de plus de 10 Mo.';

  @override
  String get ragUnsupportedType =>
      'Ce type de fichier n\'est pas pris en charge.';

  @override
  String get ragAddedToChat => 'Ajouté au chat de document';

  @override
  String get clearMemory => 'Mémoire claire';

  @override
  String get clearMemoryConfirm =>
      'Êtes-vous sûr de vouloir effacer votre mémoire ?';

  @override
  String get personalization => 'Personnalisation';

  @override
  String get personalizationDescription =>
      'Personnalisez votre assistant pour qu\'il réponde mieux à vos besoins. Adaptez ses réponses, son comportement et son ton à vos préférences.';

  @override
  String get memoryTitle => 'Mémoire';

  @override
  String get memoryDescription => 'Les IA vous reconnaissent ainsi.';

  @override
  String get noMemoryYet => 'Aucun souvenir établi pour le moment';

  @override
  String get memoryLimitReached => 'Limite de mémoire atteinte';

  @override
  String get memoryUpdated => 'Memory updated';

  @override
  String get intelligenceTitle => 'Intelligence';

  @override
  String get intelligenceDescription =>
      'Les IA communiquent avec vous de cette manière.';

  @override
  String get customInstructionHint =>
      'Saisissez vos instructions personnalisées ici';

  @override
  String openLinkWarningMessage(String url) {
    return 'Vous êtes sur le point d\'ouvrir le lien externe suivant :\\n\\n$url\\n\\nÊtes-vous sûr de vouloir continuer ?';
  }

  @override
  String get featureAudioRecognitionTitle => 'Reconnaissance audio';

  @override
  String get featureAudioRecognitionDescription =>
      'Ce modèle peut comprendre et traiter l\'audio ou la parole.';

  @override
  String get featureVideoRecognitionTitle => 'Reconnaissance vidéo';

  @override
  String get featureVideoRecognitionDescription =>
      'Ce modèle peut analyser et comprendre les vidéos provenant de vos fichiers ou de votre caméra.';

  @override
  String get featureImageRecognitionTitle => 'Reconnaissance d\'images';

  @override
  String get featureImageRecognitionDescription =>
      'Ce modèle peut analyser et comprendre des photos ou des images.';

  @override
  String get featureToolUseTitle => 'Utilisation des outils';

  @override
  String get featureToolUseDescription =>
      'Ce modèle peut utiliser intelligemment des outils externes pour accomplir des tâches.';

  @override
  String get videoModels => 'Video Models';

  @override
  String get imageModels => 'Image Models';

  @override
  String get audioModels => 'Audio Models';

  @override
  String get mediaTypeImage => 'image';

  @override
  String get mediaTypeVideo => 'vidéo';

  @override
  String get mediaTypeAudio => 'fichier audio';

  @override
  String defaultSeriesDescription(String seriesName) {
    return '$seriesName est une intelligence avancée affichant des performances élevées sur Cortex.';
  }

  @override
  String defaultModelDescription(String modelName) {
    return '$modelName est une intelligence artificielle très performante intégrée à l\'écosystème Cortex. Conçue pour accomplir une grande variété de tâches complexes, elle offre des capacités de traitement hautement fiables et efficaces. En offrant des temps de réponse rapides et une puissance analytique avancée, elle augmente considérablement votre productivité quotidienne. Fonctionnant de manière transparente sur l\'infrastructure locale sécurisée de Cortex, ce modèle peut vous aider dans un large éventail de tâches, du brainstorming créatif à l\'analyse technique approfondie. Commencez à explorer tout son potentiel dès aujourd\'hui.';
  }

  @override
  String get guestLimitBottomSheetTitle =>
      'Vous adorez l\'intelligence de Cortex ?';

  @override
  String get guestLimitBottomSheetText =>
      'Collaborez avec des intelligences encore plus performantes, générez plus de contenu, échangez davantage et faites bien plus encore…';

  @override
  String get arts => 'Arts';

  @override
  String get noArt => 'Pas d\'art';

  @override
  String get noArtDescription =>
      'Aucune œuvre pour le moment ; il est temps de remplir la galerie en créant des images, des vidéos, de l\'audio et toutes sortes de contenus !';

  @override
  String get videoPremiumWarning =>
      'Vous avez besoin d\'un abonnement Ultra pour générer des vidéos, passez à la version supérieure dès maintenant et profitez d\'une expérience optimale !';

  @override
  String get fallbackInfoPanelText =>
      'En raison d\'améliorations apportées à notre serveur, la réponse a été générée par le chat dynamique de Cortex et non par l\'IA que vous aviez sélectionnée. Merci de votre compréhension jusqu\'à la fin du processus.';

  @override
  String get falOfflineMessage =>
      'En raison de travaux d\'amélioration sur nos serveurs, ce service est actuellement indisponible. Merci de votre compréhension jusqu\'à la fin des opérations.';

  @override
  String get errorInsufficientStorage =>
      'Espace de stockage insuffisant pour télécharger ce modèle.';

  @override
  String get backgroundChatNotificationTitle => 'Retour à la conversation !';

  @override
  String get benefitVideoGeneration => 'Génération vidéo';

  @override
  String get freeOffer => 'Offre gratuite';

  @override
  String trialMonthlyDescription(String days, String price) {
    return 'Les premiers $days jours gratuits, puis $price/mois';
  }

  @override
  String trialAnnualDescription(String days, String price) {
    return 'Les premiers $days jours gratuits, puis $price/an';
  }

  @override
  String freePlan(String plan) {
    return '$plan gratuit !';
  }

  @override
  String get pinLimitReached => 'Vous pouvez épingler jusqu\'à 10 discussions.';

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
  String get voiceSelection => 'Voix d\'IA';

  @override
  String get voiceSelectionDescription =>
      'Choisissez la voix avec laquelle Cortex parle en mode voix.';

  @override
  String get voiceDefaultOption => 'Par défaut';

  @override
  String get voicePreview => 'Jeu de l\'échantillon';

  @override
  String get voicePreviewText =>
      'Bonjour, je suis Cortex. Comment puis-je vous aider aujourd\'hui ?';

  @override
  String get voicePreviewFailed =>
      'Impossible de jouer l\'échantillon. Vérifiez votre connexion ou votre équilibre.';

  @override
  String get voiceMale => 'Voix masculines';

  @override
  String get voiceFemale => 'Voix féminines';

  @override
  String get premiumChatGateTitle => 'Débloquez plus de possibilités';

  @override
  String get premiumChatGateDescription =>
      'Passez à Cortex Premium pour accéder à ce puissant modèle d’IA et à bien plus encore.';

  @override
  String get premiumChatGateCta => 'Rejoindre Premium';

  @override
  String get testPurchaseTitle => 'Achat test';

  @override
  String get testPurchaseBadge => 'TEST';

  @override
  String testPurchaseNotice(String plan, String duration) {
    return 'Paiement simulé à des fins de test — aucun débit réel ne sera effectué. Cela accorde l\'accès $plan pendant $duration.';
  }

  @override
  String get testPurchaseConfirm => 'Finaliser l\'achat test';

  @override
  String testDurationMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String get testModeInfo =>
      'Mode test : les achats sont simulés et accordent des droits de test de courte durée — aucune facturation réelle n\'est impliquée.';

  @override
  String get testSubscriptionManage => 'Annuler l\'abonnement test';

  @override
  String get testPurchaseSuccess => 'L\'abonnement test est désormais actif.';

  @override
  String get testPurchaseRevoked => 'Abonnement test annulé.';

  @override
  String testPurchaseError(String message) {
    return 'Échec de l\'achat test : $message';
  }

  @override
  String get generationImageLabel => 'Création De L’Image';

  @override
  String get generationVideoLabel => 'Création De La Vidéo';

  @override
  String get generationAudioLabel => 'Création De L’Audio';

  @override
  String get generationDocumentLabel => 'Création Du Document';

  @override
  String creditWarningFreeDecliningMessage(String renewalTime) {
    return 'Vos crédits gratuits pour aujourd\'hui sont épuisés, les réponses peuvent être plus simples. Ils se renouvellent dans $renewalTime. Passez à un abonnement payant pour garder la meilleure intelligence.';
  }

  @override
  String creditWarningPaidUpgradeMessage(String renewalTime) {
    return 'Vos crédits diminuent, les réponses peuvent être plus simples. Ils se renouvellent dans $renewalTime. Améliorez votre abonnement pour plus d\'utilisation.';
  }

  @override
  String creditWarningUltraMessage(String renewalTime) {
    return 'Vous approchez de votre limite d\'utilisation, les réponses peuvent être plus simples. Elle se renouvelle dans $renewalTime.';
  }

  @override
  String creditWarningExhaustedMessage(String renewalTime) {
    return 'Vous avez utilisé tous vos crédits pour aujourd\'hui. Ils se renouvellent dans $renewalTime. Passez à un abonnement payant pour continuer sans limite.';
  }

  @override
  String creditWarningUltraExhaustedMessage(String renewalTime) {
    return 'Vous avez atteint votre limite d\'utilisation pour aujourd\'hui. Elle se renouvelle dans $renewalTime.';
  }

  @override
  String creditRenewalDurationHour(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString heures',
      many: '$countString heures',
      one: '$countString heure',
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
      other: '$countString minutes',
      many: '$countString minutes',
      one: '$countString minute',
    );
    return '$_temp0';
  }

  @override
  String voiceTimeRemaining(String time) {
    return 'Temps de parole restant: $time';
  }

  @override
  String get voiceDailyLimitReached =>
      'Vous avez utilisé l\'heure de la voix d\'aujourd\'hui. Il se renouvelle après minuit.';

  @override
  String get offlineSetupWelcome => 'Voulez-vous utiliser Cortex hors ligne ?';

  @override
  String get offlineSetupWelcomeBody =>
      'Téléchargez un modèle une fois, puis chattez sur votre appareil sans connexion Internet. Vos messages restent sur votre appareil. La recherche en ligne et la génération de médias cloud ont encore besoin d\'Internet.';

  @override
  String get offlineSetupChoiceTitle => 'Votre propre Cortex local';

  @override
  String get offlineSetupChoiceBody =>
      'Cortex offre un large catalogue de modèles hors ligne. Continuez à nous recommander un modèle gratuit adapté pour votre appareil. Avec Plus, vous pouvez choisir une intelligence spécifique dans le catalogue.';

  @override
  String get offlineSetupChooseSpecific => 'Choisir une intelligence';

  @override
  String get offlineSetupContinue => 'Continuer';

  @override
  String get offlineSetupChecking => 'Vérification de votre appareil';

  @override
  String get offlineSetupCheckingBody =>
      'Nous vérifions la mémoire et le stockage disponibles et comparons les exigences du catalogue. Aucun modèle n\'est téléchargé jusqu\'à ce que vous confirmiez.';

  @override
  String get offlineSetupReadyTitle => 'Prêt pour le chat hors ligne';

  @override
  String get offlineSetupReadyBody =>
      'Cette recommandation laisse de la place à votre appareil pour continuer à fonctionner en douceur. Téléchargez-le maintenant, puis appuyez sur Utiliser hors ligne quand il est prêt. Vous pouvez fermer ce panneau pendant que le téléchargement continue.';

  @override
  String get offlineSetupNoMatch =>
      'Nous n\'avons pas pu recommander en toute sécurité un modèle avec l\'appareil disponible et l\'information du catalogue. Ouvrez les modèles hors ligne pour examiner les options manuellement.';

  @override
  String get featureCreateMusicTitle => 'Créer de la musique';

  @override
  String get featureCreateMusicDescription =>
      'Décrivez le style, l\'humeur, la durée et les paroles que vous voulez. Générer de la musique avec un modèle de musique compatible, puis écouter et partager. Utilise vos crédits médias.';

  @override
  String get musicGenerationUnavailable =>
      'Aucun générateur de musique compatible n\'est disponible dans le catalogue actuel. Veuillez réessayer plus tard. Aucune demande de musique n\'a été envoyée.';

  @override
  String get tasksTitle => 'Tâches';

  @override
  String get tasksIntro =>
      'Gardez les choses sur votre esprit dans un seul endroit.';

  @override
  String get tasksEmptyTitle => 'Rien sur ta liste.';

  @override
  String get tasksEmptyBody =>
      'Ajoutez une tâche et retirez-la de votre esprit.';

  @override
  String get taskNewTitle => 'Nouvelle tâche';

  @override
  String get taskInputHint => 'Qu\'est-ce qu\'il faut faire ?';

  @override
  String get taskReminderAdd => 'Ajouter un rappel';

  @override
  String get taskReminderPermissionNeeded =>
      'Tâche sauvegardée; une autorisation de notification est nécessaire pour son rappel.';

  @override
  String get taskReminderMayBeDelayed =>
      'Rappel enregistré. Android peut le retarder, car l\'accès aux alarmes exactes est désactivé.';

  @override
  String get examReminderSuggestion => 'Voudriez-vous un rappel à ce sujet ?';

  @override
  String get examReminderAction => 'Définir le rappel';

  @override
  String get examReminderTaskTitle => 'Suivi de cette';

  @override
  String get examReminderNotification => 'Il est temps de faire un suivi';

  @override
  String get pluginsTitle => 'Extensions';

  @override
  String get pluginsInstalled => 'Installées';

  @override
  String get pluginsPopular => 'Populaires';

  @override
  String get pluginsAll => 'Toutes';

  @override
  String get pluginsSearch => 'Rechercher une extension';

  @override
  String get pluginsMore => 'Voir plus';

  @override
  String get pluginsEmpty => 'Aucune extension';

  @override
  String get pluginsError => 'Vérifiez votre connexion.';

  @override
  String get pluginsConnect => 'Connecter';

  @override
  String get pluginsWait =>
      'Terminez dans le navigateur, puis revenez dans Cortex.';

  @override
  String get pluginsFailed => 'Connexion non vérifiée. Réessayez.';

  @override
  String get pluginsTimeout => 'Délai dépassé.';

  @override
  String get pluginsConnected => 'Connecté';

  @override
  String get pluginsPermission => 'Accès dans le chat';

  @override
  String get pluginsAsk => 'Toujours demander';

  @override
  String get pluginsAllow => 'Autoriser sans demander';

  @override
  String get pluginsRead => 'Lecture seule';

  @override
  String get pluginsOff => 'Désactivé';

  @override
  String get pluginsDisconnect => 'Déconnecter';

  @override
  String get pluginsDisconnectHint => 'Cortex perdra accès à ce compte.';

  @override
  String get pluginsActions => 'Actions disponibles';

  @override
  String get pluginsReview => 'Vérifier l’action';

  @override
  String get pluginsRun => 'Exécuter une fois';

  @override
  String get pluginsNotice =>
      'Votre compte connecté sera utilisé et le résultat transmis au modèle.';

  @override
  String get pluginsUse => 'Utiliser dans le chat';

  @override
  String get skillsTitle => 'Compétences';

  @override
  String get skillsDescription =>
      'Des instructions prêtes pour les tâches courantes';

  @override
  String get skillsSearch => 'Rechercher une compétence';

  @override
  String get skillsEmpty => 'Aucune compétence trouvée';

  @override
  String get skillsExample => 'Exemple';

  @override
  String get skillsWriting => 'Écriture';

  @override
  String get skillsLearning => 'Apprentissage';

  @override
  String get skillsWork => 'Travail';

  @override
  String get skillsSoftware => 'Logiciel';

  @override
  String get skillsDaily => 'Quotidien';

  @override
  String get skillEmailTitle => 'Écrire un e-mail';

  @override
  String get skillEmailDescription =>
      'Transforme une courte note en e-mail complet.';

  @override
  String get skillEmailExample => 'Demande mon vendredi à mon responsable.';

  @override
  String get skillPolishTitle => 'Améliorer mon texte';

  @override
  String get skillPolishDescription =>
      'Corrige les fautes et rend votre texte plus fluide.';

  @override
  String get skillPolishExample =>
      'Améliore ceci : Je vous écrit pour le poste.';

  @override
  String get skillTranslateTitle => 'Traduire';

  @override
  String get skillTranslateDescription =>
      'Traduit naturellement en gardant le ton.';

  @override
  String get skillTranslateExample => 'Traduis ce message en allemand.';

  @override
  String get skillExplainTitle => 'Expliquer simplement';

  @override
  String get skillExplainDescription =>
      'Découpe un sujet difficile en étapes faciles.';

  @override
  String get skillExplainExample => 'Comment fonctionne l’inflation ?';

  @override
  String get skillFlashcardsTitle => 'Créer des fiches';

  @override
  String get skillFlashcardsDescription =>
      'Transforme un sujet ou un texte en fiches de révision.';

  @override
  String get skillFlashcardsExample => 'Fais 10 fiches sur le cœur humain.';

  @override
  String get skillMeetingTitle => 'Résumé de réunion';

  @override
  String get skillMeetingDescription =>
      'Extrait les décisions et les tâches de vos notes.';

  @override
  String get skillMeetingExample =>
      'Voici mes notes de la réunion d’aujourd’hui.';

  @override
  String get skillSummaryTitle => 'Résumer';

  @override
  String get skillSummaryDescription =>
      'Donne les points essentiels d’un long texte.';

  @override
  String get skillSummaryExample => 'Résume cet article.';

  @override
  String get skillPlanTitle => 'Faire un plan';

  @override
  String get skillPlanDescription => 'Divise un objectif en étapes claires.';

  @override
  String get skillPlanExample =>
      'Je veux ouvrir une boutique en ligne dans deux mois.';

  @override
  String get skillCodeReviewTitle => 'Relire du code';

  @override
  String get skillCodeReviewDescription =>
      'Trouve les bugs et propose des corrections.';

  @override
  String get skillCodeReviewExample => 'Relis cette fonction.';

  @override
  String get skillDebugTitle => 'Trouver le bug';

  @override
  String get skillDebugDescription => 'Trouve la cause probable d’une erreur.';

  @override
  String get skillDebugExample =>
      'Pourquoi mon application affiche-t-elle cette erreur ?';

  @override
  String get skillRecipeTitle => 'Cuisiner avec mes restes';

  @override
  String get skillRecipeDescription =>
      'Propose un plat à partir de vos ingrédients.';

  @override
  String get skillRecipeExample => 'J’ai des œufs, des tomates et du fromage.';

  @override
  String get skillTripTitle => 'Planifier un voyage';

  @override
  String get skillTripDescription =>
      'Crée un programme de voyage jour par jour.';

  @override
  String get skillTripExample => 'Trois jours à Rome avec un petit budget.';

  @override
  String get pluginsAccess =>
      'Connexion via Composio. Le modèle reçoit les détails et résultats des actions.';

  @override
  String get markupTool => 'Dessiner';

  @override
  String get resizeTool => 'Redimensionner';

  @override
  String get removeSelectionPrompt =>
      'Efface le contenu des zones marquées en transparence. Laisse ces pixels entièrement transparents (alpha 0). Préserve le reste et renvoie un PNG aux mêmes dimensions.';

  @override
  String get removeTool => 'Retirer';

  @override
  String get autoMemory => 'Mémorisation automatique';

  @override
  String get pastMemory => 'Utiliser les souvenirs des anciens chats';

  @override
  String get importMemory => 'Importer des souvenirs';

  @override
  String get exportMemory => 'Exporter les souvenirs';

  @override
  String get pasteMemory => 'Supprime les lignes que tu ne veux pas garder.';

  @override
  String get jobLabel => 'Métier';

  @override
  String get interestLabel => 'Centres d’intérêt';

  @override
  String get goalLabel => 'Objectifs';

  @override
  String get noticePrefs => 'Notifications';

  @override
  String get quietTime => 'Heures silencieuses';

  @override
  String get loginMethods => 'Modes de connexion';

  @override
  String get createdOn => 'Compte créé le';

  @override
  String get switchUser => 'Changer de compte';

  @override
  String get verifyAgain => 'Reconnectez-vous pour continuer.';

  @override
  String get mailNotice => 'Notifications par e-mail';

  @override
  String get memoryManual => 'Ajout manuel';

  @override
  String get memoryImportSource => 'Importé';

  @override
  String get memoryChatSource => 'Du chat';

  @override
  String get pickFile => 'Choisir un fichier';

  @override
  String get customColor => 'Couleur personnalisée';

  @override
  String get photoSource => 'Photo de profil';

  @override
  String get memoryAccepted => 'Ajoutés / ignorés';

  @override
  String get quietHint => 'Les rappels sont désactivés pendant ces heures.';

  @override
  String get surfaceLoading => 'Chargement';

  @override
  String get pluginFilterAIAgents => 'Agents IA';

  @override
  String get pluginFilterDeveloperTools => 'Outils de développement';

  @override
  String get pluginFilterProductivity => 'Productivité';

  @override
  String get pluginFilterCommunication => 'Communication';

  @override
  String get pluginFilterSocialMedia => 'Réseaux sociaux';

  @override
  String get pluginFilterMarketing => 'Marketing';

  @override
  String get pluginFilterSales => 'Ventes';

  @override
  String get pluginFilterAnalytics => 'Analyses';

  @override
  String get pluginFilterCollaboration => 'Collaboration';

  @override
  String get pluginFilterProjectManagement => 'Gestion de projet';

  @override
  String get pluginFilterFinance => 'Finance';

  @override
  String get pluginFilterCustomerSupport => 'Support client';

  @override
  String get pluginFilterAutomation => 'Automatisation';

  @override
  String get pluginFilterScheduling => 'Planification';

  @override
  String get lookTitle => 'Personnaliser';

  @override
  String get lookReset => 'Réinitialiser';

  @override
  String get lookEyes => 'Yeux';

  @override
  String get lookFrames => 'Lunettes';

  @override
  String get lookExtras => 'Accessoires';

  @override
  String get lookColor => 'Couleur';

  @override
  String get memoryCopied => 'Copié';

  @override
  String get memoryPaste => 'Coller';

  @override
  String get memorySendStep => '1. Envoie cette consigne à ton autre IA';

  @override
  String get memoryReplyStep => '2. Colle et vérifie la réponse';

  @override
  String memoryCharacters(int used, int budget) {
    return '$used / $budget caractères';
  }

  @override
  String memoryExcluded(int count) {
    return 'Lignes ignorées pour doublon, longueur ou sécurité · $count';
  }

  @override
  String get memoryPasteLimit => 'Colle au maximum 12 000 caractères.';

  @override
  String get memoryBatchLimit => 'Importe jusqu’à 200 éléments à la fois.';

  @override
  String get restoreOldMemory => 'Restaurer les anciens souvenirs';

  @override
  String restoreOldWarning(String name) {
    return 'Le propriétaire des souvenirs et consignes de cet appareil est inconnu. Ajoute-les à $name seulement s’ils sont à toi. Aucun transfert ultérieur vers un autre compte ne sera possible.';
  }

  @override
  String memoryPrompt(int budget) {
    return 'Résume mes objectifs, projets et préférences de réponse par ordre d’importance. Utilise uniquement mes propos. Exclus les suppositions, données sensibles et secrets. Écris à la première personne, sans titre, un fait par ligne, en $budget caractères maximum.';
  }

  @override
  String get emailVerified => 'E-mail vérifié';

  @override
  String get security => 'Sécurité';

  @override
  String get securityDescription =>
      'Consultez la vérification de votre compte et vos options de connexion.';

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
  String get dataSyncStateDisabled => 'Désactivé';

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
  String get dataSyncSectionStorage => 'Stockage';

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
  String get identity => 'Identité';

  @override
  String get accessoryColors => 'Couleurs des accessoires';

  @override
  String get voicesEmpty => 'Aucune voix disponible.';

  @override
  String unlinkExplanation(String method, String remaining) {
    return 'Après la suppression de $method, vous ne pourrez plus vous connecter avec cette méthode. Vous pourrez utiliser $remaining.';
  }

  @override
  String get skillsCustom => 'Mes compétences';

  @override
  String get skillsAddFromGithub => 'Ajouter depuis GitHub';

  @override
  String get skillsGithubLink => 'SKILL.md depuis un dépôt ou un lien';

  @override
  String get skillsGithubHelp =>
      'Collez un lien GitHub vers un dépôt ou un fichier SKILL.md. Vous pourrez lire les instructions avant d’utiliser la compétence.';

  @override
  String get skillsGithubAdd => 'Obtenir la compétence';

  @override
  String get skillsGithubInvalid =>
      'Utilisez un lien HTTPS GitHub vers un dépôt ou un fichier SKILL.md.';

  @override
  String get skillsGithubNotFound =>
      'Aucun fichier SKILL.md trouvé à cette adresse.';

  @override
  String get skillsGithubTooLarge =>
      'Le fichier de compétence est trop volumineux.';

  @override
  String get skillsGithubEmpty =>
      'Ce fichier ne contient aucune instruction utilisable.';

  @override
  String skillsGithubTooLong(int max) {
    return 'Les instructions de cette compétence dépassent $max caractères.';
  }

  @override
  String get skillsGithubBlocked =>
      'Le filtre de sécurité a bloqué cette compétence.';

  @override
  String get skillsGithubBusy =>
      'La limite de requêtes de GitHub est atteinte. Réessayez plus tard ou collez le lien direct vers le fichier SKILL.md.';

  @override
  String get skillsGithubChoose => 'Choisir une compétence';

  @override
  String get skillsGithubOffline =>
      'GitHub est inaccessible. Vérifiez votre connexion et réessayez.';

  @override
  String get skillsGithubLimit =>
      'Vous pouvez conserver jusqu’à 20 compétences importées. Supprimez-en une d’abord.';

  @override
  String get skillsDeleteConfirm => 'Supprimer cette compétence ?';

  @override
  String get skillsInstructions => 'Instructions';
}
