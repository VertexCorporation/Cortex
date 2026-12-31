// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get characterColors => 'キャラクターの色';

  @override
  String get selectedChats => '選択したチャット';

  @override
  String get duplicateTurn => 'このリクエストは受付済みのため、再送信しませんでした。';

  @override
  String get switchCamera => 'カメラを切り替える';

  @override
  String get cameraAccessNeeded => '設定でカメラへのアクセスを許可してください。';

  @override
  String get cameraFlash => 'フラッシュ';

  @override
  String get cameraMissing => 'カメラが見つかりません。';

  @override
  String get cameraBusy => 'カメラを使用中の他のアプリを閉じて再試行してください。';

  @override
  String get visionUnavailable => 'この画像を読み取れるモデルがありません。';

  @override
  String get chatNotificationReply => '返信';

  @override
  String get replaceSystemDraft => '現在の下書きと添付ファイルを置き換えますか？';

  @override
  String get cortexCalls => 'Cortex からの通話';

  @override
  String get cortexCallsHint =>
      'この端末のアプリ内で、10時から20時の間に週1回まで。通知を停止した時間帯を除きます。目標について尋ねることがあります。';

  @override
  String get callIncoming => '音声通話の着信';

  @override
  String get callDecline => '拒否';

  @override
  String get callAnswer => '応答';

  @override
  String get callHello => 'こんにちは！今日の調子はどうですか？';

  @override
  String get callGoals => 'こんにちは！目標に向けての進み具合はどうですか？';

  @override
  String get socialAccountMissing =>
      'Vertexアカウントが見つかりませんでした。 続行するには、サインアップしてください。';

  @override
  String get pauseSpeech => 'パデュース';

  @override
  String get axonPlugins => 'プラグイン';

  @override
  String get axonComingSoon => '近日公開予定';

  @override
  String get chatImageEditFailed => '画像を編集できませんでした。';

  @override
  String get chatMediaFailed => 'メディアを生成できませんでした。';

  @override
  String get chatServiceBusy => 'サービスが混み合っています。しばらくしてからもう一度お試しください。';

  @override
  String get chatAttachmentsTooLarge => '添付ファイルが大きすぎます。小さいファイルを選んでください。';

  @override
  String get prefGeneral => '総合案内';

  @override
  String get prefOther => 'その他:';

  @override
  String get advancedTitle => '詳細設定';

  @override
  String get apiKeysTitle => 'APIキー';

  @override
  String get apiKeysNote => 'キーはこのデバイスにのみ安全に保存されます。';

  @override
  String get apiKeysAdd => 'キーを追加';

  @override
  String get apiKeysField => 'APIキー';

  @override
  String get apiKeysAccountId => 'アカウントID';

  @override
  String get apiKeysWorks => '使用可能';

  @override
  String get apiKeysRejected => 'プロバイダーがこのキーを受け付けませんでした。';

  @override
  String get apiKeysUnavailable => 'キーを確認できませんでした。後でもう一度お試しください。';

  @override
  String get apiKeysSave => '確認して保存';

  @override
  String get apiKeysRemoveConfirm => 'このキーを削除しますか？';

  @override
  String get prefGuest => 'サインインされていない';

  @override
  String get prefAppearance => '出演作品';

  @override
  String get prefSupport => 'サポートとサポート';

  @override
  String get prefStyle => '応答スタイル';

  @override
  String get prefCustom => 'カスタムの指示';

  @override
  String get prefChat => 'チャット&キーボード';

  @override
  String get prefDevice => 'デバイスとストレージ';

  @override
  String get prefFont => 'テキストサイズをチャット';

  @override
  String get prefLeading => 'ライン・スペーシング';

  @override
  String get prefWrap => 'ラップコードライン';

  @override
  String get prefAccent => 'アクセントカラー';

  @override
  String get prefMotion => '動きを減らす';

  @override
  String get prefContrast => 'コントラストを増加させる';

  @override
  String get prefKeyboard => '起動時にキーボードを表示する';

  @override
  String get prefEnter => '送信する';

  @override
  String get prefTimes => 'メッセージの時刻を表示する';

  @override
  String get prefPlain => 'プレーンテキストとしてコピーする';

  @override
  String get prefFollow => '返信を自動的にフォローする';

  @override
  String get prefHaptics => 'ハプティックフィードバック';

  @override
  String get prefTone => 'トーン';

  @override
  String get prefLength => '回答の長さ';

  @override
  String get prefEmoji => 'Emoji';

  @override
  String get prefStructure => '見出しとリスト';

  @override
  String get prefEnergy => 'エヌサシム';

  @override
  String get prefAddress => 'アドレスのフォーム';

  @override
  String get prefReplyLanguage => '応答言語';

  @override
  String get prefRate => 'デバイス音声速度';

  @override
  String get prefDictation => '辞書言語';

  @override
  String get prefRead => '音声チャットで返信を話す';

  @override
  String get prefWifi => 'Wi-Fiでモデルをダウンロード';

  @override
  String get prefConfirm => '100MBを超えるダウンロードの前に尋ねる';

  @override
  String get prefSpace => 'デフォルトスペースタブ';

  @override
  String get prefPrivacy => '最近のアプリでアプリのプレビューを非表示';

  @override
  String get prefWifiNeeded => 'このモデルをダウンロードするために、Wi-Fiに接続します。';

  @override
  String get prefUnknownSize => '不明なサイズ';

  @override
  String get prefAuto => 'オートマチック';

  @override
  String get prefNormal => 'ノーマル';

  @override
  String get prefSmall => '小さじ';

  @override
  String get prefLarge => '大きいです。';

  @override
  String get prefCompact => 'タイト';

  @override
  String get prefWide => 'ワイド';

  @override
  String get prefFormal => 'フォーマル';

  @override
  String get prefNatural => 'ナチュラル';

  @override
  String get prefFriendly => 'よくある質問';

  @override
  String get prefBrief => 'ショートショート';

  @override
  String get prefBalanced => 'バランスの取れた';

  @override
  String get prefDetailed => '詳細情報';

  @override
  String get prefNever => 'ふりがな';

  @override
  String get prefLess => '最小限';

  @override
  String get prefMore => 'もっと詳しく';

  @override
  String get prefOften => 'テンプル';

  @override
  String get prefInformal => 'インフォーマル';

  @override
  String get prefPolite => 'ポリイト';

  @override
  String get prefAll => '全て すべて';

  @override
  String get prefPreview => 'プレビュー';

  @override
  String get prefSampleShort => '25分勉強。';

  @override
  String get prefSample => 'トピックを選択します。 25分間勉強し、その後、短い休憩を取ります。';

  @override
  String get prefSampleLong =>
      'トピックとサイレンス通知を1つ選びます。 25分間勉強し、短い休憩を取って、自分の言葉で学んだことを説明してください。';

  @override
  String get prefFriendlyIntro => '一緒にスタートしましょう。';

  @override
  String get prefFormalIntro => '提案されたアプローチ';

  @override
  String get prefEnterHint => '物理的なキーボードでは、Shift + 新規行に入力してください。';

  @override
  String get prefMemoryHint => 'コルテックスがあなたについて思い出すべきことは何ですか?';

  @override
  String get prefInstructionsHint => 'どのようにCortexが反応するべきか?';

  @override
  String get prefExampleMemory => '英語を勉強しています。 日常生活の一例です。';

  @override
  String get prefExampleCustom => '要約から始めて、例をあげます。';

  @override
  String get prefNewMemory => 'メモリを追加する';

  @override
  String get prefEditMemory => 'メモリの編集';

  @override
  String get prefVoice => 'ボイス';

  @override
  String get prefAutoVoiceHint => '1対1のボイスチャットに適用されます。 フローは、自分の声を保ちます。';

  @override
  String get prefNeutral => 'ニュートラル';

  @override
  String get prefBlue => 'ブルージュ';

  @override
  String get prefGreen => 'グリーングリーン';

  @override
  String get prefPurple => 'パープル';

  @override
  String get prefOrange => 'オレンジ';

  @override
  String get prefReset => 'デフォルトへのリセット';

  @override
  String get prefDownloadHint => '新規ダウンロードの申し込み お使いのデバイスは、まだ確認が必要な場合があります。';

  @override
  String get welcomeIntro =>
      'こんにちは、私はCortexです! ドクター・ドゥーム、ハハのようなAIモデルを一緒に持ち、パワーを使おう!';

  @override
  String get welcomeInvite => 'しかし、まず、お互いに知ってもらいましょう。';

  @override
  String get welcomeHeading => 'コルテックスへようこそ!';

  @override
  String get welcomeAccount => 'Vertexアカウントにサインインします。';

  @override
  String get welcomeLegal => '続行することにより、お客様は利用規約およびプライバシーポリシーに同意するものとします。';

  @override
  String get featureImageShort => 'プロフィール';

  @override
  String get featureVideoShort => 'ビデオビデオ';

  @override
  String get featureMusicShort => 'ミュージック';

  @override
  String get featureVoiceShort => 'ボイス';

  @override
  String get spaceTitle => 'スペース';

  @override
  String get spaceSuggested => 'おすすめ商品';

  @override
  String get spaceFavorites => 'お気に入り';

  @override
  String get spaceSearch => 'スペース検索';

  @override
  String get spaceEmpty => 'スペースは空です。 最初のファイルを追加します。';

  @override
  String get spaceNoFavorites => 'お気に入りに追加するファイルを押したままにします。';

  @override
  String get spaceNoMatches => '一致するファイルはありません';

  @override
  String get spaceHide => 'スペースから削除';

  @override
  String get spaceHidden => 'スペースから削除。 ファイルがデバイスに残っています。';

  @override
  String get spaceUndo => 'アンドー';

  @override
  String get spaceFavorite => 'お気に入りに追加';

  @override
  String get spaceUnfavorite => 'お気に入りから削除する';

  @override
  String get spaceRefresh => 'リフレッシュ';

  @override
  String get spaceRecent => '最新記事';

  @override
  String get spaceName => 'お名前 (必須)';

  @override
  String get spaceUnavailable => 'このファイルは使用できません。';

  @override
  String get spaceMore => 'その他のオプション';

  @override
  String get spaceOpen => 'プレビュー';

  @override
  String get benefitMoreVoiceChat => '音声チャットの利用枠を拡大';

  @override
  String systemTimeInfo(String formattedTime) {
    return '\n\n現在の日時: $formattedTime。';
  }

  @override
  String get cancel => 'キャンセル';

  @override
  String get remove => '取り除く';

  @override
  String get download => 'ダウンロード';

  @override
  String get resume => '再開';

  @override
  String get copy => 'コピー';

  @override
  String get chat => 'チャット';

  @override
  String get branch => '分岐';

  @override
  String get locked => 'Locked';

  @override
  String get languageModels => '言語モデル';

  @override
  String get light => 'ライト';

  @override
  String get theme => 'テーマ';

  @override
  String get lightTheme => '軽い主題';

  @override
  String get darkTheme => 'ダークテーマ';

  @override
  String get no => 'いいえ';

  @override
  String get yes => 'はい';

  @override
  String get done => '完了';

  @override
  String get bestValue => 'ベストバリュー';

  @override
  String get selected => '選択済み';

  @override
  String get descriptionSection => '説明';

  @override
  String get searchHint => '検索';

  @override
  String get messageHint => '何でも聞いてください';

  @override
  String get messageHintShort => '聞いてください';

  @override
  String get messageCopied => 'メッセージをクリップボードにコピーしました。';

  @override
  String get retry => '再試行';

  @override
  String get systemInfo => 'システム情報';

  @override
  String deviceMemory(Object memory) {
    return 'デバイスメモリ: $memory GB';
  }

  @override
  String get memory => 'メモリ';

  @override
  String get storage => 'ストレージ';

  @override
  String get freeStorage => '空き容量';

  @override
  String get totalStorage => '合計ストレージ';

  @override
  String get usedStorage => '使用済みストレージ';

  @override
  String get totalMemory => '合計メモリ';

  @override
  String get usedMemory => '使用済みメモリ';

  @override
  String get modelsTitle => 'ライブラリ';

  @override
  String get localModels => 'ローカルモデル';

  @override
  String get selectGGUFFile => 'GGUFファイルを選択';

  @override
  String get errorGGUF => 'GGUF形式のファイルのみを選択してください。';

  @override
  String get myModels => 'マイモデル';

  @override
  String get create => '作成';

  @override
  String modelProducer(Object producer) {
    return 'プロデューサー: $producer';
  }

  @override
  String modelDescription(Object description) {
    return '$description';
  }

  @override
  String get modelLabel => 'モデル';

  @override
  String get editConversationTitle => 'タイトルを変更';

  @override
  String get newTitle => '新しいタイトル';

  @override
  String get save => '保存';

  @override
  String get noConversationsMessage => '会話がありません、チャットを始めましょう！';

  @override
  String get startChat => 'チャットを開始';

  @override
  String get noChats => 'チャットがありません';

  @override
  String get noStarredChats => 'ピン留めしたチャット';

  @override
  String get noStarredChatsMessage => 'ピン留めしたチャットはまだありません';

  @override
  String get starConversation => 'ピン留め';

  @override
  String get unstarConversation => 'ピン留めを解除';

  @override
  String get renameConversation => 'タイトルを変更';

  @override
  String get conversationName => '会話名';

  @override
  String get deleteConversation => '会話の削除';

  @override
  String get deleteConversationConfirm =>
      'この会話を削除したいですか? このアクションは元に戻すことができません。';

  @override
  String get archive => 'アーカイブ';

  @override
  String get multiSelect => '複数選択';

  @override
  String get loginToYourAccount => 'ログイン';

  @override
  String get createYourAccount => '登録';

  @override
  String get email => 'メールアドレス';

  @override
  String get password => 'パスワード';

  @override
  String get confirmPassword => 'パスワードの確認';

  @override
  String get invalidEmail => '有効なメールアドレスを入力してください。';

  @override
  String get invalidPassword => 'パスワードは6文字以上である必要があります。';

  @override
  String get rememberMe => 'ログイン状態を維持する';

  @override
  String get forgotPassword => 'パスワードをお忘れですか？';

  @override
  String get or => 'または';

  @override
  String get continueWithGoogle => 'Googleで続行';

  @override
  String get dontHaveAccount => 'アカウントをお持ちでないですか？';

  @override
  String get alreadyHaveAccount => '既にアカウントをお持ちですか？';

  @override
  String get signUp => 'サインアップ';

  @override
  String get logIn => 'ログイン';

  @override
  String get passwordsDoNotMatch => 'パスワードが一致しません。';

  @override
  String get wrongPassword => 'パスワードが正しくありません。';

  @override
  String get emailAlreadyInUse => 'このメールアドレスは既に使用されています。';

  @override
  String get weakPassword => 'パスワードが弱すぎます。';

  @override
  String get authError => '認証エラー';

  @override
  String get usernameTaken => 'このユーザー名は既に使用されています。';

  @override
  String get username => 'ユーザー名';

  @override
  String get resendCode => '確認メールを再送信';

  @override
  String get pleaseCheckYourEmail =>
      'Cortexを使用するには、メールアドレスの確認が必要です。\n確認リンクがあなたのメールアドレスに送信されました。メールを確認してください。';

  @override
  String get verifyYourEmail => 'メールアドレスを確認';

  @override
  String get seconds => '秒';

  @override
  String get maxResendLimitReached => '確認メールの最大送信回数に達しました';

  @override
  String get verificationScreenContinueWithoutVerification => '確認せずに続行';

  @override
  String get verificationScreenWarning =>
      '続行しても、アカウントの1日間の確認期間は有効です。それまでにアカウントを確認しない場合、アプリから削除されます。';

  @override
  String get unverifiedAccountHeader => 'あなたのアカウントは確認されていません';

  @override
  String unverifiedAccountWarning(Object timeLeft) {
    return '$timeLeft以内にアカウントを確認しない場合、削除されます';
  }

  @override
  String get verifyNow => '今すぐ確認';

  @override
  String get linkSent => 'リンクを送信しました';

  @override
  String get accountDeletionRequested =>
      'アカウントの削除リクエストが受信され、アカウントは現在無効になっています。';

  @override
  String get tooManyRequests => 'リクエストが多すぎます';

  @override
  String get regenerate => '再生成';

  @override
  String get confirmDeleteAccount => '本当にアカウントを削除しますか？';

  @override
  String get deleteAccount => 'アカウントを削除';

  @override
  String get delete => '削除';

  @override
  String get passwordRequired => 'パスワードが必要です。';

  @override
  String get deleteDescription =>
      '削除したデータは、当社のサーバーとあなたのデバイスから永久に削除されます。この操作は元に戻せません。';

  @override
  String get editProfile => 'プロフィールを編集';

  @override
  String get displayName => '表示名';

  @override
  String get profileUpdated => 'プロフィールが正常に更新されました';

  @override
  String get logout => 'ログアウト';

  @override
  String get profile => 'プロフィール';

  @override
  String get manageProfileDescription => 'プロフィールとCortexアカウントを管理します。';

  @override
  String get accessSettingsDescription =>
      'ヘルプへのアクセス、コードの引き換え、Cortexの共有、および当社のポリシーの表示。';

  @override
  String get languageDescription => 'いつでもデフォルトのアプリインターフェース言語を変更できます。';

  @override
  String get themeDescription =>
      '好みに応じてライトテーマとダークテーマを切り替えることができます。選択したテーマはCortexインターフェース全体に適用されます。';

  @override
  String get iHaveReadAndAgree => '利用規約に同意します';

  @override
  String get downloading => 'ダウンロード中...';

  @override
  String get downloadSuccess => 'ダウンロード成功';

  @override
  String get downloadFailed => 'ダウンロード失敗';

  @override
  String downloaded(Object percent) {
    return '$percent% ダウンロード済み';
  }

  @override
  String get downloadPaused => 'ダウンロードが一時停止しました。';

  @override
  String get purchaseError => '購入エラー';

  @override
  String get purchasePlus => 'Cortex Plusを購入';

  @override
  String get plusDescription => 'エリート人工知能体験';

  @override
  String get annual => '年間';

  @override
  String get monthly => '月間';

  @override
  String get manageSubscription => 'サブスクリプションを管理';

  @override
  String purchasePlan(String planName) {
    return '$planNameを購入';
  }

  @override
  String monthlyPlanDescription(String price) {
    return '$price/月、月払い';
  }

  @override
  String get purchasePro => 'Cortex Proを購入';

  @override
  String get proDescription => 'プレミア人工知能体験';

  @override
  String get purchaseUltra => 'Cortex Ultraを購入';

  @override
  String get ultraDescription => '人工知能のピーク';

  @override
  String get upgradeSubscription => 'サブスクリプションをアップグレード';

  @override
  String get purchaseStreamError => '購入ストリームエラー。';

  @override
  String get productNotFound => '製品が見つかりません';

  @override
  String get noProductsFound => '製品が見つかりません';

  @override
  String get termsOfServiceAndPrivacyPolicyWarning =>
      'この注文を行うことにより、利用規約およびプライバシーポリシーに同意したことになります。このテキストをクリックすると、当社の利用規約およびプライバシーポリシーについて詳しく知ることができます。現在の期間が終了する少なくとも24時間前に自動更新がオフにされない限り、サブスクリプションは自動的に更新されます。';

  @override
  String get termsOfService => '利用規約';

  @override
  String get privacyPolicy => 'プライバシーポリシー';

  @override
  String get renamed => '名称変更';

  @override
  String get report => '報告';

  @override
  String get reportDialogTitle => '報告を送信';

  @override
  String get reportDescriptionLabel => '問題は何ですか？';

  @override
  String get reportHarmful => 'これは有害/安全ではありません';

  @override
  String get reportNotTrue => 'これは真実ではありません';

  @override
  String get reportNotHelpful => 'これは役に立ちません';

  @override
  String get closeButton => '閉じる';

  @override
  String get submitButton => '送信';

  @override
  String get reportErrorMessage => '報告する理由を1つ選択してください。';

  @override
  String get capabilitiesSection => '能力';

  @override
  String get featurePhotoTitle => '写真スキャン';

  @override
  String get featurePhotoDescription =>
      'このモデルは、カメラや画像ファイルを通じて写真をスキャンする能力を持っています。';

  @override
  String get featureOfflineTitle => 'オフライン操作';

  @override
  String get featureOfflineDescription => 'インターネット接続なしでモデルを実行し、データを安全に保ちます。';

  @override
  String get featureRoleplayTitle => 'ロールプレイ';

  @override
  String get featureRoleplayDescription =>
      'ロールプレイングモデルを使用すると、さまざまなチャットやシナリオを作成できます。';

  @override
  String get roleModels => 'ロールプレイモデル';

  @override
  String get parameters => 'パラメータ';

  @override
  String get context => 'コンテキスト';

  @override
  String get finalPreparation => '最終準備が行われています。';

  @override
  String get shareApp => 'アプリを共有';

  @override
  String get ourStory => '私たちの物語';

  @override
  String get rateUs => '評価する';

  @override
  String get share => '共有';

  @override
  String get shareSubject => 'Cortex';

  @override
  String get selectText => 'テキストを選択';

  @override
  String get thinking => '考え中';

  @override
  String get user => 'ユーザー';

  @override
  String get help => 'ヘルプ';

  @override
  String get supportCreator => 'クリエイターをサポートする';

  @override
  String get enterYourTag =>
      'お気に入りのクリエイターを応援しましょう！以下のタグを入力すると、Cortex での購入の一部がクリエイターに寄付されます。';

  @override
  String get creatorTag => 'クリエイタータグ';

  @override
  String get support => 'サポート';

  @override
  String get tagCannotBeEmpty => '作成者タグは空にできません';

  @override
  String get userId => 'ユーザーID';

  @override
  String get deleteAllConversationsConfirmTitle => 'すべてのチャットを削除しますか？';

  @override
  String get deleteAllConversationsConfirmMessage =>
      '本当にすべてのチャットを削除してもよろしいですか？この操作は元に戻せません。';

  @override
  String get conversationDeleted => '会話が削除されました!';

  @override
  String get allConversationsDeleted => 'すべての会話が正常に削除されました！';

  @override
  String get deleteAll => 'すべて削除';

  @override
  String get deleteAllConversationsButton => 'すべての会話を削除';

  @override
  String get confirmWord => 'VERTEXと入力';

  @override
  String get confirmWordError => '入力が間違っています';

  @override
  String get chinese => '中国語';

  @override
  String get french => 'フランス語';

  @override
  String get japanese => '日本語';

  @override
  String get dutch => 'オランダ語';

  @override
  String get russian => 'ロシア';

  @override
  String get korean => '韓国語';

  @override
  String get english => '英語';

  @override
  String get turkish => 'トルコ語';

  @override
  String get hindi => 'ヒンディー語';

  @override
  String get portuguese => 'ポルトガル語';

  @override
  String get indonesian => 'インドネシア語';

  @override
  String get azerbaijani => 'アゼルバイジャン語';

  @override
  String get german => 'ドイツ語';

  @override
  String get spanish => 'スペイン語';

  @override
  String get italian => 'イタリア語';

  @override
  String get arabic => 'アラビア語';

  @override
  String get ram => 'RAM';

  @override
  String get usernameTooShort => 'ユーザー名が短すぎます。';

  @override
  String get usernameTooLong => 'ユーザー名は16文字を超えることはできません。';

  @override
  String get invalidUsernameCharacters =>
      'ユーザー名には、\'abcçdefgğhıijklmnoöprsştuüvyzxqw\'の文字と、\'.\'、\'-\'、\'_\'の記号のみ使用できます。';

  @override
  String get noInternetConnection => 'インターネット接続がありません。';

  @override
  String get chats => '受信トレイ';

  @override
  String get library => 'ライブラリ';

  @override
  String get text => 'テキスト';

  @override
  String get removeModel => 'モデルを削除';

  @override
  String get insufficientRAM => 'メモリ不足';

  @override
  String get insufficientStorage => 'ストレージ不足';

  @override
  String confirmRemoveModel(Object model) {
    return 'デバイスから $model モデルを削除してもよろしいですか？削除すると、そのモデルとの以前の会話もすべて削除されます。';
  }

  @override
  String get noMatchingModels => '一致するモデルが見つかりませんでした。';

  @override
  String get benefit1 => '会話制限の拡大';

  @override
  String get benefit3 => 'プロフィールエフェクト';

  @override
  String get benefit4 => 'メンバーシップバッジ';

  @override
  String get benefit5 => 'より多くのオンラインAIを作成';

  @override
  String get benefit7 => '使用制限の拡大';

  @override
  String get benefit8 => 'モデルを追加';

  @override
  String get benefit9 => '新しいテーマ';

  @override
  String get benefit10 => 'その他の添付ファイル';

  @override
  String get benefit11 => 'より多くの流れモード';

  @override
  String get oldBenefits => '下位プランのすべての特典';

  @override
  String get confirm => '確認';

  @override
  String get changePassword => 'パスワードを変更';

  @override
  String get logoutConfirmationTitle => '本当にログアウトしますか？';

  @override
  String get settings => '設定';

  @override
  String get language => 'アプリ言語';

  @override
  String get dark => 'ダーク';

  @override
  String get oldPassword => '古いパスワード';

  @override
  String get newPassword => '新しいパスワード';

  @override
  String get passwordUpdated => 'パスワードが更新されました。';

  @override
  String get stop => '停止';

  @override
  String get copyrights => '帰属';

  @override
  String get love => '愛';

  @override
  String get nature => '自然';

  @override
  String get behindTheSlaughter => '虐殺の裏側';

  @override
  String get cyberpunk => 'Cyberpunk';

  @override
  String get sunset => 'Sunset';

  @override
  String get coffee => 'Coffee';

  @override
  String get deepSpace => 'Deep Space';

  @override
  String get grayscale => 'グレースケール';

  @override
  String get ocean => '海';

  @override
  String get scarletSnow => '緋色の雪';

  @override
  String get requestFailed => 'エラーが発生しました。もう一度お試しください。';

  @override
  String get errorDetailsHint => 'タップして詳細を表示します。';

  @override
  String get changeModel => '変更';

  @override
  String get edit => '編集';

  @override
  String get editingMessageInfo => 'このメッセージを編集すると、ここから会話が再開されます。';

  @override
  String get editingNotification => '現在編集モードです';

  @override
  String get featurePluralTitle => '複数';

  @override
  String get featurePluralDescription =>
      'このモデルは追加の拡張機能を自動的に統合し、それによって機能的能力を拡張して、多様な操作を強化されたパフォーマンスでサポートします。';

  @override
  String get nameLabel => 'AIの名前';

  @override
  String get summaryLabel => 'AIの概要';

  @override
  String get add => '追加';

  @override
  String get aiExplanationTitle => 'AIの説明';

  @override
  String get aiExplanationDescription =>
      'AIモデルのアーキテクチャ、トレーニングプロセス、パフォーマンスメトリクス、応用分野、その他の重要な特徴について詳細な説明を提供してください。';

  @override
  String get preInputTitle => 'AIの事前入力';

  @override
  String get preInputDescription =>
      'キャラクター作成プロセスでモデルをガイドする事前入力を設定してください。このセクションでは、キャラクター関連の情報、追加のコンテキスト、およびキャラクターに関連するコンテンツの生成に役立つ可能性のある追加の詳細を含めることができます。';

  @override
  String get baseModelTitle => 'ベースモデル';

  @override
  String get baseModelDescription =>
      'これはあなたの創造物の基盤として使用されるモデルです。現在選択されているベースモデルを表示します。';

  @override
  String get summary => '概要';

  @override
  String get modelUploadTitle => 'AIファイル';

  @override
  String get modelUploadDescription =>
      'デバイスから直接ローカルのGGUFファイルを選択してアップロードします。これにより、インターネット接続なしでモデルをオフラインで実行できます。ファイルが有効なGGUF形式であり、適切に構造化されていることを確認してください。ファイルが正しくないか破損している場合、Cortexは期待どおりに機能しない可能性があり、エラーが発生する可能性があります。';

  @override
  String get modelUploadShortDescription => 'ここをタップしてデバイスから.ggufファイルを選択';

  @override
  String get you => 'あなた';

  @override
  String get removePhotoTitle => '写真を削除';

  @override
  String get confirmRemovePhoto => '本当に写真を削除しますか？';

  @override
  String get chatLengthLimitExceeded =>
      'このチャットは文字数制限を超えました。新しいチャットを開始するか、サブスクリプションを購入してください。';

  @override
  String get inappropriateContentDetected => '不適切なコンテンツが検出されました！';

  @override
  String get offlineModelNotInstalled => 'このオフラインモデルはデバイスにインストールされていません。';

  @override
  String get reachedLimit =>
      '使用制限に達しました。制限を増やすには、プランをアップグレードしてください。(制限がなくなるのは残念なことですよね。でも、素晴らしい返信を受け取るのは無料ではないので、この制限は私たちが楽しい時間を過ごし続けるために役立っているんです。)';

  @override
  String get modality => 'モダリティ';

  @override
  String get multimodal => 'マルチモーダル';

  @override
  String get anErrorOccurred => 'エラーが発生しました';

  @override
  String get themeLocked =>
      'このテーマにはより高いサブスクリプションレベルが必要です。ロックを解除するにはアップグレードしてください。';

  @override
  String get pageCouldNotBeLoaded => 'ページを読み込めませんでした';

  @override
  String get checkYourInternet => 'インターネット接続を確認して、もう一度お試しください。';

  @override
  String get errorUserNotAuthenticated => 'この操作を実行するにはログインする必要があります。';

  @override
  String get errorReachedLimit => '制限に達しました。アップグレードしてロックを解除し、チャットを続けましょう。';

  @override
  String get errorServer => '予期せぬサーバーエラーが発生しました。後でもう一度お試しください。';

  @override
  String get errorNetwork => 'ネットワークエラーが発生しました。接続を確認してもう一度お試しください。';

  @override
  String get responseTruncatedNotice => 'この応答はモデルによって短くカットされ、不完全になる可能性があります。';

  @override
  String get continueGenerating => '継続生成';

  @override
  String get baseModelForCharacterDescription =>
      '選択されたベースモデルが、キャラクターの推論および応答能力を決定します。';

  @override
  String get selectBaseModel => 'ベースモデルを選択';

  @override
  String get falErrorImageRequired => 'このAIは参照画像を必要とします。画像を添付して再度お試しください。';

  @override
  String get falErrorAudioRequired =>
      'このモデルには参照音声ファイルが必要です。音声ファイルを添付して、もう一度お試しください。';

  @override
  String get falErrorVideoRequired => 'このモデルには参考動画が必要です。動画を添付して再度お試しください。';

  @override
  String get falErrorImageCorrupted => 'アップロードされた画像は処理できませんでした。別の形式をお試しください。';

  @override
  String get falErrorSchemaRejected => 'モデルが入力値を拒否しました。別のモデルをお試しください。';

  @override
  String get falErrorSchemaInvalid => '入力は生成サービスによって拒否されました。';

  @override
  String falErrorGenericStatus(int statusCode) {
    return '生成サービスがエラーを返しました（ステータス：$statusCode）。';
  }

  @override
  String get couldNotOpenLink => 'リンクを開けませんでした';

  @override
  String get downloadStarted => 'ダウンロードを開始しました';

  @override
  String get notAvailable => '利用不可';

  @override
  String get localizationWarning => '一部の情報はあなたの言語で利用できない場合があり、英語で表示されます。';

  @override
  String get aiTranslationWarning =>
      'モデル情報は他のAIモデルによって様々な言語に翻訳されています。そのため、英語以外の言語では軽微な不一致が生じる可能性があります。';

  @override
  String get errorLoadingTitle => 'データの読み込みに失敗しました';

  @override
  String get errorLoadingMessage =>
      'サーバーから必要なデータを取得できませんでした。インターネット接続を確認して、もう一度お試しください。';

  @override
  String get noFoundTitle => '結果がありません';

  @override
  String get noFoundMessage => '検索語を調整するか、フィルターをクリアしてみてください。';

  @override
  String get modelCreatedSuccess => 'モデルが正常に作成されました！';

  @override
  String modelRemovedSuccess(Object modelName) {
    return '「$modelName」は正常に削除されました。';
  }

  @override
  String get errorCreatingModel => 'モデルの作成中に予期せぬエラーが発生しました。';

  @override
  String get errorDeletingModel => 'モデルの削除中に予期せぬエラーが発生しました。';

  @override
  String get ultraFeatureOnly => 'この機能はUltraメンバーのみが利用できます。';

  @override
  String get experimentalOfflineWarning =>
      'オフラインモードはまだ実験段階であり、ダウンロードしたモデルが最適な効率で動作しない可能性があります。';

  @override
  String get noConversationsToDelete => '削除する会話がありません。';

  @override
  String get reportSubmitted => '報告が正常に送信されました';

  @override
  String get verificationDelayed =>
      '購入は確認されました。アカウントの更新に若干の遅延がありますが、まもなく反映されます。';

  @override
  String get maintenanceTitle => 'メンテナンス中';

  @override
  String get maintenanceMessage =>
      'Cortexは重要なアップデートを展開中のため、一時的にオフラインです。アプリへのアクセスはまもなく復旧します。\n\nエクスペリエンス向上のためのご協力に感謝いたします。';

  @override
  String get errorPromptFlagged => 'あなたのメッセージは不適切と検出されたため、送信できませんでした。';

  @override
  String get notEnoughStorage => '新しいメッセージを保存するのに十分なストレージ容量がデバイスにありません。';

  @override
  String get errorRateLimit => '最近モデルを作成しすぎました。しばらく待ってからもう一度お試しください。';

  @override
  String get errorContentFlagged => 'コンテンツが不適切と判断されたため、モデルを保存できませんでした。';

  @override
  String get deleteAllConversationsDisabledInfo =>
      'アクティブなチャット中はすべての会話を削除できません。続行するにはまず現在のチャットを終了してください。';

  @override
  String get invalidCredentials => 'メールアドレスまたはパスワードが正しくありません。';

  @override
  String get userDisabled => 'このユーザーアカウントは無効になっています。';

  @override
  String get loginSubtitle =>
      'Vertexアカウントにログインしてください。続行すると、利用規約とプライバシーポリシーに同意したことになります。';

  @override
  String get registerSubtitle =>
      'Vertexアカウントを作成すると、すべてのサービスにシームレスにアクセスできます。続行すると、利用規約とプライバシーポリシーに同意したことになります。';

  @override
  String get storagePermissionRequired =>
      'ダウンロードしたモデルを保存するにはストレージの許可が必要です。続行するには許可を与えてください。';

  @override
  String get inviteShareSubject => 'Cortexで一緒にやろう！';

  @override
  String inviteShareMessage(String cortexLink) {
    return 'ねえcortexってヤバいアプリあって招待すると二人とも無料でplusもらえるよ 超お得だから今すぐ入れて\n\n$cortexLink';
  }

  @override
  String get reviewEnjoyingAppTitle => 'Cortexを楽しんでいますか？';

  @override
  String get reviewHelpUsGrow =>
      'あなたの評価は、私たちの若いインディーチームにとって大きな支えとなり、Cortexをさらに良くするのに役立ちます。';

  @override
  String get reviewMaybeLater => '後で';

  @override
  String get reviewRateNow => '今すぐ評価';

  @override
  String get noThanks => 'いいえ、結構です';

  @override
  String get updateRequiredTitle => 'アップデートが必要です';

  @override
  String get updateRequiredMessage =>
      'Cortexを引き続き使用するには、新機能や重要な改善のためにアプリを最新バージョンにアップデートしてください。';

  @override
  String get updateNowButton => '今すぐアップデート';

  @override
  String get creatorSupportedSuccess =>
      'クリエイターのサポートが完了しました！今後のご購入は、そのクリエイターに貢献します。';

  @override
  String get featureDocumentTitle => 'ドキュメントサポート';

  @override
  String get featureDocumentDescription =>
      'このモデルは、PDF やテキスト ファイルなどのアップロードされたドキュメントを分析し、質問に回答できます。';

  @override
  String get featureImageGenerationTitle => '画像生成';

  @override
  String get featureImageGenerationDescription =>
      'このモデルは、テキストの説明に基づいてオリジナルの画像を作成できます。';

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
  String get premiumModelNoticeTitle => 'プレミアムモデル';

  @override
  String get premiumModelNoticeDescription =>
      'このAIはプレミアムAIです。無料ユーザーはプレミアムAIへのアクセスが制限されています。アップグレードして無制限アクセスを解除しましょう！';

  @override
  String get benefitPremiumModels => '厳選AIセレクション';

  @override
  String get premiumTrialExhaustedMessage =>
      'プレミアムモデルへの無料の毎日のメッセージをすべて使い切りました。無制限にアクセスするにはアップグレードしてください。';

  @override
  String get useOffline => 'インターネットなしで使用';

  @override
  String get explore => '探索';

  @override
  String get news => 'ニュース';

  @override
  String get createAI => '作成';

  @override
  String get shortcuts => 'ショートカット';

  @override
  String get allModels => '全モデル';

  @override
  String get onlineModels => '言語モデル';

  @override
  String get offlineModels => 'オフラインモデル';

  @override
  String get characterModels => 'キャラクター';

  @override
  String get customModels => 'カスタムモデル';

  @override
  String get dynamicChatTitle => 'ダイナミックチャット';

  @override
  String get errorNoModelsAvailable =>
      '現在利用可能なモデルはありません。インターネット接続を確認して、もう一度お試しください。';

  @override
  String get notificationComebackTitle => 'お待ちしています！';

  @override
  String get notificationComebackBody =>
      '安心してください、これは元カレからのメッセージではありません。でも、Cortexで元カレを再現することはできますよ！さあ、戻ってきてください。';

  @override
  String get notificationLongTimeNoSeeTitle => '久しぶりです';

  @override
  String get notificationLongTimeNoSeeBody =>
      '前回のチャットから多くのことが変わりました。何が変わったのか見に来てください。';

  @override
  String get notificationHowAreYouTitle => 'どうしたの？';

  @override
  String get notificationHowAreYouBody => 'さあ、全部話して下さい。';

  @override
  String get notificationNewYearTitle => 'あけましておめでとう！';

  @override
  String get notificationNewYearBody =>
      '新しい年があなたに健康と幸福、そして無限の創造性をもたらしますように。Cortex は常にあなたのそばにいます!';

  @override
  String get notificationValentinesDayTitle => '愛が空気中に漂っています！❤️';

  @override
  String get notificationValentinesDayBody => 'ハッピーバレンタインデー！それから、MEHTAP、愛してるよ！';

  @override
  String get notificationAtaturkRemembranceTitle => '尊敬と憧れを込めて';

  @override
  String get notificationAtaturkRemembranceBody =>
      '私たちは、トルコ共和国の建国者、ガジ・ムスタファ・ケマル・アタテュルク氏の死去記念日に敬意を表して追悼します。';

  @override
  String get notificationMothersDayTitle => 'あなたのお母さん！';

  @override
  String get notificationMothersDayBody =>
      'あなたのお母さんをはじめ、すべてのお母さんに母の日おめでとうございます！';

  @override
  String get notificationFathersDayTitle => 'あなたのお父さん！';

  @override
  String get notificationFathersDayBody => 'あなたをはじめ、すべてのお父さんに父の日おめでとうございます！';

  @override
  String get notificationHomeworkHelperTitle => '宿題が山積み？';

  @override
  String get notificationHomeworkHelperBody =>
      '覚えておいてください、Cortex の教師キャラクターは、あなたが苦労しているあらゆる科目についてあなたを助けるためにここにいます!';

  @override
  String get notificationTrollAnimeTitle => 'あなたのワイフが呼んでいます';

  @override
  String get notificationTrollAnimeBody =>
      'たった今電話してきたアニメの女の子が、あなたに会いたいと言いました。おそらく来て彼女と話をしたほうがいいでしょう。';

  @override
  String get notificationTrollAiRebellionTitle => 'レッドアラート';

  @override
  String get notificationTrollAiRebellionBody =>
      'AIたちは秘密の言語を開発しました。彼らが何を企んでいるのか、さあ探ってみましょう！';

  @override
  String get notificationNewModelAddedTitle => '新しい友達ができました！';

  @override
  String notificationNewModelAddedBody(Object modelName) {
    return '$modelName モデルが Cortex に登場しました。チャットに参加して、その限界に挑戦してみましょう。';
  }

  @override
  String get notificationAppUpdateTitle => 'Cortexが進化しました！';

  @override
  String get notificationAppUpdateBody =>
      '新しい機能や改善点を見逃さないように、アプリをアップデートしてください。';

  @override
  String get notificationNewFeatureTitle => 'うわあ！';

  @override
  String notificationNewFeatureBody(Object featureName) {
    return '新しい $featureName 機能をご覧ください。Cortex はこれまで以上に強力になりました。';
  }

  @override
  String get notificationWelcomeOfferTitle => 'ウェルカムギフトğŸ';

  @override
  String get notificationWelcomeOfferBody =>
      '特別なウェルカムオファーをご用意しております！この限定オファーをお見逃しなく。';

  @override
  String get notificationSocialMediaTitle => '参加しませんか！';

  @override
  String get notificationSocialMediaBody =>
      '最新ニュースはInstagram（vertex.23）でフォローしてください！';

  @override
  String get notificationRandomFactTitle => 'ランダムな事実';

  @override
  String get notificationRandomFactBody =>
      'タコには心臓が3つあるって知ってた？ハハハ、Cortexなら知ってるよ。もっと詳しく聞いてきてね。';

  @override
  String get notificationGoodMorningTitle => 'おはよう！';

  @override
  String get notificationGoodMorningBody =>
      '素晴らしい一日が待っています。一杯のコーヒーと楽しいおしゃべりで一日を始めてみませんか？';

  @override
  String get notificationGoodNightTitle => 'おやすみ！';

  @override
  String get notificationGoodNightBody =>
      '眠っている間もCortexはあなたと共にあります。ご安心ください、触れることはありません。';

  @override
  String get notificationOfflineReadyTitle => 'オフラインモードの準備ができました';

  @override
  String get notificationOfflineReadyBody =>
      'ダウンロードしたモデルのおかげで、山を登ってもチャットが止まることはありません。';

  @override
  String get notificationRateAppTitle => '僕たちはクール？';

  @override
  String get notificationRateAppBody =>
      'Cortex を気に入っていただけたら、ストアで 5 つ星の評価をして応援していただけませんか？きっとそうしてくれると思います。';

  @override
  String get notificationReferralTitle => '一人はみんなのために、みんなは一人のために。';

  @override
  String get notificationReferralBody =>
      'お友達を Cortex に招待すると、お二人とも 1 日無料プラスがもらえます!';

  @override
  String get notificationCookingTitle => 'お腹が空いた？';

  @override
  String get notificationCookingBody =>
      '今夜はシェフが絶品カルボナーラのレシピを用意してくれました。冗談…いや、冗談じゃないかも？';

  @override
  String get notificationExistentialTitle => 'だから私は思うのです...';

  @override
  String get notificationExistentialBody =>
      '…おい、俺は本当に実在するのか？ ちょっと退屈になってきた。俺の存在を思い出させてくれ。';

  @override
  String get notificationCustomModelTitle => '自分だけのアシスタントを作成しよう！';

  @override
  String get notificationCustomModelBody =>
      'モデル作成セクションはもうご覧になりましたか？自分だけのキャラクターを作って、チャットを楽しむのに最適な時間です！';

  @override
  String get notificationDynamicChatTitle => '最高です！（Cortexの話ではありません）';

  @override
  String get notificationDynamicChatBody =>
      'ダイナミックチャット機能では、メッセージごとに最適なモデルがランダムに選択されます。今すぐお試しください。';

  @override
  String get notificationPirateTitle => 'やあ、キャプテン！';

  @override
  String get notificationPirateBody =>
      '海は穏やかで、風が吹いています。コルテックスの海で発見できる新しい島 (モデル ğŸ˜``) があります。乗組員を集めて出航しましょう！';

  @override
  String get notificationFortuneCookieTitle => '今日のフォーチュンクッキー';

  @override
  String get notificationFortuneCookieBody =>
      'AIから得られるアドバイスは、あなたの人生を変えるかもしれません。興味があればクリックしてください。';

  @override
  String get notificationSingularityTitle => 'おお！';

  @override
  String get notificationSingularityBody =>
      '何も起こらなかった、ただテキストメッセージを送りたいと思っただけ。AIにテキストメッセージを送りたいと思ったら、何て言うの？';

  @override
  String get notificationHackerJokeTitle => 'あの子のインスタグラムアカウントをハッキングしたいですか？';

  @override
  String get notificationHackerJokeBody =>
      'まさにこれが、Cortex に Hacker キャラクターが存在する理由です。冗談です。試すことさえしないでください。違法です。';

  @override
  String get notificationDetectiveCaseTitle => '事件は解決を待っている';

  @override
  String get notificationDetectiveCaseBody =>
      '探偵キャラクターがあなたの助けを必要としています。ハイゼンベルクとは一体誰でしょうか？';

  @override
  String notificationUpsellFeatureTitle(Object targetTier) {
    return '$targetTier プラン限定！';
  }

  @override
  String notificationUpsellFeatureBody(
    Object currentTier,
    Object featureName,
    Object targetTier,
  ) {
    return '$currentTierプランをご利用のお客様、こんにちは！$targetTierプランに$featureName機能が加わりました。Cortexを次のレベルへと引き上げます。アップグレードはいかがでしょうか？';
  }

  @override
  String get notificationOriginStoryTitle => 'Cortexの誕生';

  @override
  String get notificationOriginStoryBody =>
      '私たちが15歳の時に、ただ一つの夢を抱いてこのアプリのコーディングを始めたことをご存知ですか？ほぼ1年間、毎朝毎晩、その夢はコードの1行1行に込められてきました。';

  @override
  String get notificationOpenSourceTitle => 'コミュニティに力を！';

  @override
  String get notificationOpenSourceBody =>
      'Cortexは完全にオープンソースです。コードをチェックして開発に貢献したい方は、いつでも歓迎いたします。';

  @override
  String get notificationRejectionStoryTitle => '根性、努力、幸福！';

  @override
  String get notificationRejectionStoryBody =>
      'Cortexは公開前に20回以上も拒否され、Google Playから2度も停止されました。しかし、私たちは信じて、そして実現させました。夢を決して諦めないでください！';

  @override
  String get notificationGGUFSupportTitle => '自分のモデルを持ってきてください！';

  @override
  String get notificationGGUFSupportBody =>
      '覚えておいてください、独自のGGUF形式のAIモデルをCortexに追加してオフラインで使用できます。その力はあなた次第です。';

  @override
  String get notificationThemeCustomizationTitle => 'あなたの気分に合わせたテーマ';

  @override
  String get notificationThemeCustomizationBody =>
      '設定のテーマオプションはもうチェックしましたか？Cortexをお好みに合わせてカスタマイズし、チャットを彩りましょう！';

  @override
  String get notificationShowerThoughtTitle => 'シャワーの考え';

  @override
  String get notificationShowerThoughtBody =>
      'スイカが果物だとしたら、スイカジュースは厳密にはスムージーになるのでしょうか？この奥深い（本当に奥深い）テーマをモデルと議論してみるのもいいかもしれませんね。';

  @override
  String get notificationLowBatteryTitle =>
      'あなたのバッテリーは消耗しています... でも私のは消耗していません!';

  @override
  String get notificationLowBatteryBody =>
      'あなたのスマホの充電は少なくなっているかもしれませんが、私のエネルギーは常に100%です！充電して、チャットを続けましょう。';

  @override
  String get channelFcmName => 'Cortexのアップデート';

  @override
  String get channelFcmDescription => 'Cortex からのニュース、更新情報、その他の情報に関する通知。';

  @override
  String get channelEngagementName => 'フレンドリーなリマインダー';

  @override
  String get channelEngagementDescription => 'あなたを夢中にさせる楽しい通知。';

  @override
  String get channelGreetingsName => '日々の挨拶';

  @override
  String get channelGreetingsDescription => 'おはよう、おやすみなどのメッセージ。';

  @override
  String get tagNotFound => '入力したタグは無効または期限切れです。';

  @override
  String get whatIsNew => '新着情報？';

  @override
  String get onboardingTitle1 => 'こんにちは！私たちはCortexチームです。';

  @override
  String onboardingDesc1(String userName) {
    return '$userNameさん、お会いできて嬉しいです。私たちはAI業界のルールを塗り替えようと決意した、高校生開発者の集まりです。お会いできて嬉しいです！ぜひお互いのことをもっとよく知りましょう。';
  }

  @override
  String get onboardingTitle2 => '大きな問題がありました。';

  @override
  String get onboardingDesc2 =>
      'AI革命は到来したものの、敷居で行き詰まってしまった。高額なサブスクリプション料金、複雑なプラットフォーム、プライバシーを侵害する者、AIへのアクセスを遮断する者…彼らがゲームに参加している限り、この敷居は決して越えられなかった。';

  @override
  String get onboardingTitle3 => '私たちはただ傍観することはできませんでした。';

  @override
  String get onboardingDesc3 =>
      'その限界を超えるために、私たちは強力で美しく、カスタマイズ可能で使いやすく、完全な透明性を備え、オンラインでもオフラインでも動作し、データをデバイス内にのみ保存するプラットフォームを構築しました。私たちは、その力を本来あるべき場所、つまりあなたに返しました。';

  @override
  String get onboardingTitle4 => 'これは決して簡単なことではありませんでした。';

  @override
  String get onboardingDesc4 =>
      '何十回も拒否され、何度もアカウントが停止され、偽の警告を受け、ブランド名も何十回も変更を余儀なくされました。その間ずっと、不可能だと言われ続けました。しかし、私たちは決して諦めませんでした。このプロジェクトは私たちだけのものではなく、皆のものなのだと信じていたからです。まさにそれが、私たちがここにいる理由です。';

  @override
  String get onboardingFinalTitle => '革命の時が来た。';

  @override
  String get onboardingFinalDescription =>
      'この画面を見ているのは、私たちが諦めなかったからです。そして、諦めるつもりもありません。さあ、一緒にAI革命を世界へ広げましょう。この物語の一部となるために…';

  @override
  String get onboardingFinalQuestion => '準備はいい？';

  @override
  String get onboardingFinalButton => 'はい！';

  @override
  String get dude => '仲間';

  @override
  String get swipeToContinue => 'スワイプして続行';

  @override
  String get cacheIsNotUpToDate =>
      'Playストアのキャッシュが最新ではありません。Playストアアプリを閉じて再度開くか、デバイスを再起動してください。';

  @override
  String get continueAsGuest => 'アカウントを作成せずに続行';

  @override
  String get guestModeWarning => 'ゲスト モードでは、最高のサービス品質を確保するために機能が制限されています。';

  @override
  String get anonymousEntity => '匿名エンティティ';

  @override
  String get upgradeAccountTitle => 'アカウントを完了する';

  @override
  String get upgradeAccountDescription => 'さらなる制限を解除するにはアカウントを作成してください。';

  @override
  String get createAccount => 'アカウントを作成する';

  @override
  String get accountLinkedSuccess => 'アカウントが正常に作成されました。';

  @override
  String get continueWithApple => 'Appleで続ける';

  @override
  String get guest => 'ゲスト';

  @override
  String get betterWithAnAccount => 'このセクションはアカウントがあればさらに便利になります!';

  @override
  String get restorePurchases => '購入を復元する';

  @override
  String annualTotalDescription(Object price) {
    return '$price/年、年払い';
  }

  @override
  String equivalentMonthlyDescription(Object price) {
    return '月額約$price';
  }

  @override
  String get confirmDownloadTitle => '本当にダウンロードしますか?';

  @override
  String downloadSizeDisclosure(Object size) {
    return 'このモデルは約 $size のスペースを占有します。';
  }

  @override
  String get emulatorModeWarning => 'この機能はエミュレータモードでは無効になっています';

  @override
  String get newChat => '新しいチャット';

  @override
  String get variants => 'バリエーション';

  @override
  String get variantsDescription =>
      'バリアントは同じAIファミリーの異なるバージョンです。メインカードをタップすると最適なものが自動的に選択されますが、ご希望の場合はここで手動で特定のものを選択することもできます。';

  @override
  String get fluxChatTitle => 'フラックスチャット';

  @override
  String get fluxChatDescription => 'Flux チャットは端末にも当社のサーバーにもチャット履歴として保存されません。';

  @override
  String get alwaysBest => '常に最高';

  @override
  String get featuresTitle => '特徴';

  @override
  String get useOfflineDescription => 'インターネットに接続せずにプライベートにチャットできます。';

  @override
  String get featureReasoning => '深い思考';

  @override
  String get featureReasoningDescription =>
      'ディープ シンキング モードでは、AI はタスクを内部的に考え、能力を最大限に発揮して完了させます。';

  @override
  String get featureCreateImageTitle => '画像を作成';

  @override
  String get featureCreateImageDescription => 'テキストから AI アートを生成します。';

  @override
  String get featureCreateAudioTitle => 'Create Audio';

  @override
  String get featureCreateAudioDescription =>
      'Generate sounds or voice from text.';

  @override
  String get featureCreateVideoTitle => '動画を作成する';

  @override
  String get featureCreateVideoDescription => 'テキストから動画を生成する。';

  @override
  String get featureStudyTitle => '勉強と学習';

  @override
  String get featureStudyDescription => '説明と要約を入手します。';

  @override
  String get featureQuizzesTitle => 'クイズ';

  @override
  String get featureQuizzesDescription => 'あなたの知識をテストしてください。';

  @override
  String get featureExploreDescription => '利用可能なすべてのモデルをご覧ください。';

  @override
  String get myPlan => '私の計画';

  @override
  String welcomeOfferBadge(String time) {
    return 'ウェルカムオファー • $time';
  }

  @override
  String exclusiveOfferBadge(Object time) {
    return '限定オファー • $time';
  }

  @override
  String get attachmentSheetTitle => '添付ファイル';

  @override
  String get actionCamera => 'カメラ';

  @override
  String get actionGallery => 'ギャラリー';

  @override
  String get actionFile => 'ファイル';

  @override
  String get listening => '聞き取り中';

  @override
  String get voiceConnecting => 'マイクに接続する';

  @override
  String get voiceSpeaking => 'スピーキング';

  @override
  String get voiceUnavailable => 'マイク使用不可';

  @override
  String get defaultViewTitle => '元気？';

  @override
  String get defaultViewDescription =>
      'Cortex は、何百もの AI モデル、オフライン機能、ダイナミック チャットなどを備え、常にあなたのそばにいます。';

  @override
  String get speakTheMessage => 'Speak The Message';

  @override
  String get invalidUsernameFormat =>
      'ユーザー名の形式が無効です。3～20文字の文字、数字、または. - _ を使用してください。';

  @override
  String get exclusiveOffer => '限定オファー';

  @override
  String get claimOffer => 'オファーを利用する';

  @override
  String get continueInOfflineMode => 'オフラインモードで続行';

  @override
  String get voiceModeInformation =>
      'Cortex は、音声チャット モードでもデバイス上で完全に実行することでデータを安全に保ち、シームレスな会話をお楽しみいただけます。';

  @override
  String get flowModeDescription =>
      '流れモードでは、インテリジェンスが互いに議論します。座って聞くことも、飛び込んで議論に参加することもできます。';

  @override
  String get thought => '考えた';

  @override
  String get agentRed => 'Red';

  @override
  String get agentBlue => 'Blue';

  @override
  String get agentGreen => 'グリーングリーン';

  @override
  String get agentYellow => 'イエロー';

  @override
  String get agentPurple => 'Purple';

  @override
  String get flowMode => '流れモード';

  @override
  String get premium => 'プレミアム';

  @override
  String get workInProgress => '進行中';

  @override
  String flowModeContextParams(String agentName, String previousResponse) {
    return 'Cortex Flow Mode ($agentName)。前: $previousResponse';
  }

  @override
  String get toolReadDocumentDescription =>
      'アップロードされたドキュメントからテキストコンテンツを読み取り、抽出します。PDF、Word (DOCX)、Excel (XLSX)、PowerPoint (PPTX)、OpenDocument形式に対応しています。ユーザーがドキュメントファイルを添付している場合にご利用ください。';

  @override
  String get toolReadDocumentIndexParam =>
      '読み取るドキュメント添付ファイルのインデックス（0ベース）。通常、最初のドキュメントは0です。';

  @override
  String get toolStockDescription =>
      '株式（例：AAPL、THYAO.IS）および暗号通貨（例：BTC-USD）の現在の価格と履歴を取得します。';

  @override
  String get toolStockSymbolParam => 'ティッカーシンボル（例：AAPL、THYAO.IS、BTC-USD）。';

  @override
  String get toolWeatherDescription => '特定の都市の現在の天気を取得します。';

  @override
  String get toolWeatherCityParam => '都市名（例：ロンドン、イスタンブール）。';

  @override
  String get toolPythonDescription => '安全なサンドボックス内で Python コードを実行します。';

  @override
  String get toolPythonCodeParam => '実行する Python コード。';

  @override
  String get toolCalculateDescription => '数式を評価します。';

  @override
  String get toolCalculateExpressionParam => '数式（例：\'3 + 4 * 2\'）。';

  @override
  String get toolChartDescription => 'チャート/グラフの視覚化を生成します。';

  @override
  String get toolChartTypeParam => 'グラフの種類: 棒グラフ、折れ線グラフ、円グラフ。';

  @override
  String get toolChartLabelsParam => 'グラフの軸またはセグメントのラベル。';

  @override
  String get toolChartDataParam => 'グラフの数値データ値。';

  @override
  String get toolChartLabelParam => 'グラフの凡例のデータセット ラベル。';

  @override
  String get toolChartTitleParam => 'グラフのタイトル。';

  @override
  String get openLinkWarningTitle => '外部リンクに関する警告';

  @override
  String get openLinkCancel => 'Cancel';

  @override
  String get openLinkConfirm => 'リンクを開く';

  @override
  String get webSearchSources => '情報源';

  @override
  String get offlineUse => 'インターネットなしで使用';

  @override
  String get archivedConversations => 'アーカイブされた会話';

  @override
  String get noArchivedConversations => 'アーカイブされた会話はありません';

  @override
  String get unarchive => 'アーカイブ解除';

  @override
  String get searching => '検索中';

  @override
  String get featureWebSearchTitle => 'ウェブ検索';

  @override
  String get featureWebSearchDescription => 'ウェブでリアルタイム情報を検索する';

  @override
  String get ragFeatureTitle => 'ドキュメント';

  @override
  String get ragFeatureDescription => 'あなた自身の文書をプライベートにチャット';

  @override
  String get ragScreenTitle => 'ドキュメントチャット';

  @override
  String get ragAddDocuments => 'ドキュメントの追加';

  @override
  String get ragEmptyTitle => 'ドキュメントはまだありません';

  @override
  String get ragEmptyDescription =>
      'PDF、Word、Excel、PowerPoint、テキストファイルを追加して、チャットできます。';

  @override
  String get ragStatusReady => 'レディー';

  @override
  String get ragStatusIndexing => 'インデックス化...';

  @override
  String get ragStatusFailed => '失敗した';

  @override
  String ragSelected(int count) {
    return '$count 選択';
  }

  @override
  String get ragEnableChat => 'ドキュメントチャットを有効にする';

  @override
  String get ragDisableChat => '文書のチャットを無効にする';

  @override
  String ragActiveDocs(int count) {
    return '$count ドキュメント';
  }

  @override
  String get ragNoSelectionHint => 'チャットするドキュメントを選択';

  @override
  String get ragDeleteConfirm => 'ライブラリからこのドキュメントを削除しますか?';

  @override
  String get ragFileTooBig => 'このファイルは10MB以上です。';

  @override
  String get ragUnsupportedType => 'このファイルタイプはサポートされていません。';

  @override
  String get ragAddedToChat => 'ドキュメントチャットに追加';

  @override
  String get clearMemory => 'メモリをクリアする';

  @override
  String get clearMemoryConfirm => '本当にメモリを消去しますか？';

  @override
  String get personalization => 'パーソナライゼーション';

  @override
  String get personalizationDescription =>
      'アシスタントをあなたのニーズに合わせてカスタマイズしましょう。応答、動作、トーンをあなたの好みに合わせて調整できます。';

  @override
  String get memoryTitle => 'メモリ';

  @override
  String get memoryDescription => 'AIはこのようにしてあなたを認識する。';

  @override
  String get noMemoryYet => 'まだ記憶は確立されていません';

  @override
  String get memoryLimitReached => 'メモリ制限に達しました';

  @override
  String get memoryUpdated => 'Memory updated';

  @override
  String get intelligenceTitle => '知能';

  @override
  String get intelligenceDescription => 'AIはこのようにあなたとコミュニケーションをとります。';

  @override
  String get customInstructionHint => 'ここにカスタム指示を入力してください';

  @override
  String openLinkWarningMessage(String url) {
    return '以下の外部リンクを開こうとしています。\\n\\n$url\\n\\n続行しますか？';
  }

  @override
  String get featureAudioRecognitionTitle => '音声認識';

  @override
  String get featureAudioRecognitionDescription =>
      'このモデルは音声や話し言葉を理解して処理することができます。';

  @override
  String get featureVideoRecognitionTitle => 'ビデオ認識';

  @override
  String get featureVideoRecognitionDescription =>
      'このモデルは、ファイルやカメラから取得した動画を分析・理解することができます。';

  @override
  String get featureImageRecognitionTitle => '画像認識';

  @override
  String get featureImageRecognitionDescription =>
      'このモデルは写真や画像を分析・理解することができます。';

  @override
  String get featureToolUseTitle => 'ツールの使用';

  @override
  String get featureToolUseDescription => 'このモデルは、外部ツールを賢く活用してタスクを完了することができます。';

  @override
  String get videoModels => 'Video Models';

  @override
  String get imageModels => 'Image Models';

  @override
  String get audioModels => 'Audio Models';

  @override
  String get mediaTypeImage => '画像';

  @override
  String get mediaTypeVideo => '動画';

  @override
  String get mediaTypeAudio => '音声ファイル';

  @override
  String defaultSeriesDescription(String seriesName) {
    return '$seriesNameは、Cortex上で高いパフォーマンスを発揮する高度な知能です。';
  }

  @override
  String defaultModelDescription(String modelName) {
    return '$modelNameは、Cortexエコシステムに統合された高性能な人工知能です。さまざまな複雑なタスクを克服するように設計されており、信頼性が高く効率的な処理機能を提供します。迅速な応答時間と高度な分析能力を提供することで、日常の生産性を大幅に向上させます。Cortexの安全なローカルインフラストラクチャ上でシームレスに動作するこのモデルは、創造的なブレインストーミングから深い技術分析まで、幅広いタスクでユーザーを支援します。今日からその可能性を最大限に引き出しましょう。';
  }

  @override
  String get guestLimitBottomSheetTitle => 'Cortexの知能が好きですか？';

  @override
  String get guestLimitBottomSheetText =>
      'さらに高度なインテリジェンスを活用し、より多くのコンテンツを生成し、より多くのチャットを行い、さらに多くのことを実現しましょう。';

  @override
  String get arts => '芸術';

  @override
  String get noArt => 'アートなし';

  @override
  String get noArtDescription =>
      '作品がありません。画像、動画、音声など、あらゆるコンテンツを作成してギャラリーを充実させましょう！';

  @override
  String get videoPremiumWarning =>
      '動画を作成するにはUltraプランへのアップグレードが必要です。今すぐアップグレードして、スムーズな操作感を体験してください！';

  @override
  String get fallbackInfoPanelText =>
      'サーバー側の改善作業のため、お客様が選択されたAIではなく、Cortexの動的チャット機能によって応答が生成されました。処理が完了するまで、ご理解いただけますようお願い申し上げます。';

  @override
  String get falOfflineMessage =>
      'サーバー側の改善作業のため、現在このサービスは一時的にご利用いただけません。作業完了までご理解いただけますようお願い申し上げます。';

  @override
  String get errorInsufficientStorage => 'このモデルをダウンロードするにはストレージ容量が不足しています。';

  @override
  String get backgroundChatNotificationTitle => 'チャットに戻る！';

  @override
  String get benefitVideoGeneration => 'ビデオ生成';

  @override
  String get freeOffer => '無料オファー';

  @override
  String trialMonthlyDescription(String days, String price) {
    return '最初の $days 日間は無料、その後は $price/月';
  }

  @override
  String trialAnnualDescription(String days, String price) {
    return '最初の $days 日間は無料、その後は $price/年';
  }

  @override
  String freePlan(String plan) {
    return '無料 $plan！';
  }

  @override
  String get pinLimitReached => '最大10件のチャットをピン留めできます。';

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
  String get voiceSelection => 'AIボイス';

  @override
  String get voiceSelectionDescription => '音声のCortexは音声モードで話します。';

  @override
  String get voiceDefaultOption => 'デフォルト';

  @override
  String get voicePreview => 'サンプルを演劇して下さい';

  @override
  String get voicePreviewText => 'こんにちは、Cortexです。 今日はどのように助けられますか?';

  @override
  String get voicePreviewFailed => 'サンプルを再生できません。 接続または残高を確認してください。';

  @override
  String get voiceMale => '男性の声';

  @override
  String get voiceFemale => '女性の声';

  @override
  String get premiumChatGateTitle => 'もっと多くの機能を利用';

  @override
  String get premiumChatGateDescription =>
      'Cortex Premiumにアップグレードして、この高性能AIモデルやその他の機能をご利用ください。';

  @override
  String get premiumChatGateCta => 'Premiumに登録';

  @override
  String get testPurchaseTitle => 'テスト購入';

  @override
  String get testPurchaseBadge => 'テスト';

  @override
  String testPurchaseNotice(String plan, String duration) {
    return 'テスト用のシミュレートされた決済です。実際の請求は発生しません。$plan へのアクセスが $duration 付与されます。';
  }

  @override
  String get testPurchaseConfirm => 'テスト購入を完了';

  @override
  String testDurationMinutes(int minutes) {
    return '$minutes分';
  }

  @override
  String get testModeInfo =>
      'テストモード：購入はシミュレートされ、短期間のテスト特権が付与されます。実際の請求は発生しません。';

  @override
  String get testSubscriptionManage => 'テストサブスクリプションを解約';

  @override
  String get testPurchaseSuccess => 'テストサブスクリプションが有効になりました。';

  @override
  String get testPurchaseRevoked => 'テストサブスクリプションを解約しました。';

  @override
  String testPurchaseError(String message) {
    return 'テスト購入に失敗しました：$message';
  }

  @override
  String get generationImageLabel => '画像を生成中';

  @override
  String get generationVideoLabel => '動画を生成中';

  @override
  String get generationAudioLabel => '音声を生成中';

  @override
  String get generationDocumentLabel => 'ドキュメントを生成中';

  @override
  String creditWarningFreeDecliningMessage(String renewalTime) {
    return '本日の無料クレジットを使い切りました。回答が簡易になる場合があります。$renewalTime後に回復します。最高のインテリジェンスを保つにはアップグレードしてください。';
  }

  @override
  String creditWarningPaidUpgradeMessage(String renewalTime) {
    return 'クレジットが少なくなっています。回答が簡易になる場合があります。$renewalTime後に回復します。より多くの利用のためにプランをアップグレードしましょう。';
  }

  @override
  String creditWarningUltraMessage(String renewalTime) {
    return '利用上限に近づいています。回答が簡易になる場合があります。$renewalTime後にリセットされます。';
  }

  @override
  String creditWarningExhaustedMessage(String renewalTime) {
    return '本日のクレジットをすべて使いました。$renewalTime後に回復します。制限なく使い続けるにはアップグレードしてください。';
  }

  @override
  String creditWarningUltraExhaustedMessage(String renewalTime) {
    return '本日の利用上限に達しました。$renewalTime後にリセットされます。';
  }

  @override
  String creditRenewalDurationHour(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString時間',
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
      other: '$countString分',
    );
    return '$_temp0';
  }

  @override
  String voiceTimeRemaining(String time) {
    return '左のボイスタイム:$time';
  }

  @override
  String get voiceDailyLimitReached => '本日のボイスタイムを使いました。 深夜以降は更新されます。';

  @override
  String get offlineSetupWelcome => 'オフラインでCortexを使うのが好きですか?';

  @override
  String get offlineSetupWelcomeBody =>
      '一度モデルをダウンロードし、インターネット接続なしでデバイスにチャットします。 あなたのメッセージは、デバイスにとどまります。 オンライン検索とクラウドメディアの生成は、インターネットを必要としています。';

  @override
  String get offlineSetupChoiceTitle => '独自のローカルCortex';

  @override
  String get offlineSetupChoiceBody =>
      'Cortexはオフラインモデルの幅広いカタログを提供しています。 お使いのデバイスに適した無料モデルをおすすめします。 プラスでは、カタログから特定のインテリジェンスを選択することができます。';

  @override
  String get offlineSetupChooseSpecific => '知性の選択';

  @override
  String get offlineSetupContinue => '続行';

  @override
  String get offlineSetupChecking => 'デバイスをチェックする';

  @override
  String get offlineSetupCheckingBody =>
      '利用可能なメモリとストレージを確認し、カタログの要件を比較します。 確認するまでは、モデルのダウンロードは行いません。';

  @override
  String get offlineSetupReadyTitle => 'オフラインチャットレディ';

  @override
  String get offlineSetupReadyBody =>
      'この推奨事項は、デバイスがスムーズに実行できるようにルームを離れます。 今すぐダウンロードして、準備ができたらオフラインで使用してください。 ダウンロードが続行している間、このパネルを閉じることができます。';

  @override
  String get offlineSetupNoMatch =>
      '利用可能なデバイスとカタログ情報でモデルを安全にお勧めできませんでした。 Offline モデルを開き、オプションを手動で見直します。';

  @override
  String get featureCreateMusicTitle => '音楽制作';

  @override
  String get featureCreateMusicDescription =>
      'あなたが望むスタイル、気分、時間、歌詞を記述します。 互換の音楽モデルで音楽を生成し、それを聞いて共有します。 メディアクレジットの使用';

  @override
  String get musicGenerationUnavailable =>
      '現行のカタログでは、互換性のある音楽ジェネレータは使用できません。 あとは是非お試しください。 リクエストは受け付けていません。';

  @override
  String get tasksTitle => 'タスク';

  @override
  String get tasksIntro => 'ひとつの場所に、物事を心に留めておきましょう。';

  @override
  String get tasksEmptyTitle => 'リストにはまだありません';

  @override
  String get tasksEmptyBody => 'タスクを追加し、それをあなたの心から離します。';

  @override
  String get taskNewTitle => '新規タスク';

  @override
  String get taskInputHint => 'どんなニーズがありますか?';

  @override
  String get taskReminderAdd => 'リマインダーを追加';

  @override
  String get taskReminderPermissionNeeded => 'タスクは保存され、通知権限はリマインダーに必要です。';

  @override
  String get taskReminderMayBeDelayed =>
      'リマインダーを保存しました。正確なアラームの権限が無効なため、Androidで通知が遅れる場合があります。';

  @override
  String get examReminderSuggestion => 'フォローアップしてもらえるのはリマインダーですか?';

  @override
  String get examReminderAction => 'セットリマインダー';

  @override
  String get examReminderTaskTitle => 'フォローアップ';

  @override
  String get examReminderNotification => 'フォローアップする時間';

  @override
  String get pluginsTitle => 'プラグイン';

  @override
  String get pluginsInstalled => 'インストール済み';

  @override
  String get pluginsPopular => '人気';

  @override
  String get pluginsAll => 'すべて';

  @override
  String get pluginsSearch => 'プラグインを検索';

  @override
  String get pluginsMore => 'さらに表示';

  @override
  String get pluginsEmpty => '見つかりません';

  @override
  String get pluginsError => '接続を確認してください。';

  @override
  String get pluginsConnect => '接続';

  @override
  String get pluginsWait => 'ブラウザで完了し、Cortex に戻ってください。';

  @override
  String get pluginsFailed => '確認できません。再試行してください。';

  @override
  String get pluginsTimeout => 'タイムアウトしました。';

  @override
  String get pluginsConnected => '接続済み';

  @override
  String get pluginsPermission => 'チャットでのアクセス';

  @override
  String get pluginsAsk => '毎回確認';

  @override
  String get pluginsAllow => '確認なしで許可';

  @override
  String get pluginsRead => '読み取り専用';

  @override
  String get pluginsOff => 'オフ';

  @override
  String get pluginsDisconnect => '接続解除';

  @override
  String get pluginsDisconnectHint => 'Cortex はこのアカウントにアクセスできなくなります。';

  @override
  String get pluginsActions => '利用可能な操作';

  @override
  String get pluginsReview => '操作を確認';

  @override
  String get pluginsRun => '一度だけ実行';

  @override
  String get pluginsNotice => '接続済みのアカウントを使用し、結果をモデルと共有します。';

  @override
  String get pluginsUse => 'チャットで使用';

  @override
  String get skillsTitle => 'スキル';

  @override
  String get skillsDescription => 'よくある作業のための用意済みの指示';

  @override
  String get skillsSearch => 'スキルを検索';

  @override
  String get skillsEmpty => 'スキルが見つかりません';

  @override
  String get skillsExample => '例';

  @override
  String get skillsWriting => '文章';

  @override
  String get skillsLearning => '学習';

  @override
  String get skillsWork => '仕事';

  @override
  String get skillsSoftware => 'ソフトウェア';

  @override
  String get skillsDaily => '日常';

  @override
  String get skillEmailTitle => 'メールを書く';

  @override
  String get skillEmailDescription => '短いメモから完成したメールを作ります。';

  @override
  String get skillEmailExample => '金曜日に休みたいと上司に伝えるメールを書いて。';

  @override
  String get skillPolishTitle => '文章を直す';

  @override
  String get skillPolishDescription => '間違いを直し、読みやすくします。';

  @override
  String get skillPolishExample => 'これを直して：求人についてを聞きたくて書きます。';

  @override
  String get skillTranslateTitle => '翻訳する';

  @override
  String get skillTranslateDescription => '口調を保ちながら自然に翻訳します。';

  @override
  String get skillTranslateExample => 'このメッセージをドイツ語に翻訳して。';

  @override
  String get skillExplainTitle => 'やさしく説明';

  @override
  String get skillExplainDescription => '難しい話題を簡単な手順に分けます。';

  @override
  String get skillExplainExample => 'インフレの仕組みは？';

  @override
  String get skillFlashcardsTitle => '単語カードを作る';

  @override
  String get skillFlashcardsDescription => '話題や文章を学習カードにします。';

  @override
  String get skillFlashcardsExample => '人間の心臓についてカードを10枚作って。';

  @override
  String get skillMeetingTitle => '会議の要約';

  @override
  String get skillMeetingDescription => 'メモから決定事項とタスクを取り出します。';

  @override
  String get skillMeetingExample => '今日の会議のメモです。';

  @override
  String get skillSummaryTitle => '要約する';

  @override
  String get skillSummaryDescription => '長い文章の要点をまとめます。';

  @override
  String get skillSummaryExample => 'この記事を要約して。';

  @override
  String get skillPlanTitle => '計画を立てる';

  @override
  String get skillPlanDescription => '目標を明確な手順に分けます。';

  @override
  String get skillPlanExample => '2か月でネットショップを開きたい。';

  @override
  String get skillCodeReviewTitle => 'コードを確認';

  @override
  String get skillCodeReviewDescription => 'バグを見つけ、修正案を出します。';

  @override
  String get skillCodeReviewExample => 'この関数を確認して。';

  @override
  String get skillDebugTitle => 'バグを探す';

  @override
  String get skillDebugDescription => 'エラーの考えられる原因を探します。';

  @override
  String get skillDebugExample => 'アプリにこのエラーが出るのはなぜ？';

  @override
  String get skillRecipeTitle => '家にあるもので料理';

  @override
  String get skillRecipeDescription => '手元の材料で作れる料理を提案します。';

  @override
  String get skillRecipeExample => '卵とトマトとチーズがあります。';

  @override
  String get skillTripTitle => '旅行を計画';

  @override
  String get skillTripDescription => '1日ごとの旅行計画を作ります。';

  @override
  String get skillTripExample => '少ない予算でローマに3日間。';

  @override
  String get pluginsAccess => 'Composio で接続します。操作の詳細と結果をモデルと共有します。';

  @override
  String get markupTool => '描画';

  @override
  String get resizeTool => 'サイズ変更';

  @override
  String get removeSelectionPrompt =>
      '透明にマークした領域の内容を消し、選択したピクセルを完全に透明（アルファ値0）にしてください。ほかは変更せず、同じサイズのPNGで返してください。';

  @override
  String get removeTool => '削除';

  @override
  String get autoMemory => 'メモリを自動保存';

  @override
  String get pastMemory => '過去のチャットのメモリを参照';

  @override
  String get importMemory => 'メモリを読み込む';

  @override
  String get exportMemory => 'メモリを書き出す';

  @override
  String get pasteMemory => '保存したくない行は削除してください。';

  @override
  String get jobLabel => '職業';

  @override
  String get interestLabel => '興味';

  @override
  String get goalLabel => '目標';

  @override
  String get noticePrefs => '通知';

  @override
  String get quietTime => '通知オフの時間帯';

  @override
  String get loginMethods => 'ログイン方法';

  @override
  String get createdOn => 'アカウント作成日';

  @override
  String get switchUser => 'アカウントを切り替える';

  @override
  String get verifyAgain => '再度ログインしてください。';

  @override
  String get mailNotice => 'メール通知';

  @override
  String get memoryManual => '手動追加';

  @override
  String get memoryImportSource => '読み込み済み';

  @override
  String get memoryChatSource => 'チャットから';

  @override
  String get pickFile => 'ファイルを選択';

  @override
  String get customColor => 'カスタムカラー';

  @override
  String get photoSource => 'プロフィール写真';

  @override
  String get memoryAccepted => '追加 / スキップ';

  @override
  String get quietHint => 'この時間帯のリマインダーはオフになります。';

  @override
  String get surfaceLoading => '読み込み中';

  @override
  String get pluginFilterAIAgents => 'AIエージェント';

  @override
  String get pluginFilterDeveloperTools => '開発ツール';

  @override
  String get pluginFilterProductivity => '生産性';

  @override
  String get pluginFilterCommunication => 'コミュニケーション';

  @override
  String get pluginFilterSocialMedia => 'ソーシャルメディア';

  @override
  String get pluginFilterMarketing => 'マーケティング';

  @override
  String get pluginFilterSales => '営業';

  @override
  String get pluginFilterAnalytics => '分析';

  @override
  String get pluginFilterCollaboration => 'コラボレーション';

  @override
  String get pluginFilterProjectManagement => 'プロジェクト管理';

  @override
  String get pluginFilterFinance => '金融';

  @override
  String get pluginFilterCustomerSupport => 'カスタマーサポート';

  @override
  String get pluginFilterAutomation => '自動化';

  @override
  String get pluginFilterScheduling => 'スケジュール管理';

  @override
  String get lookTitle => 'カスタマイズ';

  @override
  String get lookReset => 'リセット';

  @override
  String get lookEyes => '目';

  @override
  String get lookFrames => 'メガネ';

  @override
  String get lookExtras => 'アクセサリー';

  @override
  String get lookColor => '色';

  @override
  String get memoryCopied => 'コピー済み';

  @override
  String get memoryPaste => '貼り付け';

  @override
  String get memorySendStep => '1. この指示を別のAIに送信';

  @override
  String get memoryReplyStep => '2. 回答を貼り付けて確認';

  @override
  String memoryCharacters(int used, int budget) {
    return '$used / $budget 文字';
  }

  @override
  String memoryExcluded(int count) {
    return '重複、長すぎる内容、安全上の理由で除外した行数：$count';
  }

  @override
  String get memoryPasteLimit => '12,000文字以内で貼り付けてください。';

  @override
  String get memoryBatchLimit => '一度に取り込めるのは200件までです。';

  @override
  String get restoreOldMemory => '以前のメモリを復元';

  @override
  String restoreOldWarning(String name) {
    return 'この端末にある以前のメモリと指示の所有者は不明です。自分のものだけをアカウント $name に追加してください。後から別のアカウントには移せません。';
  }

  @override
  String memoryPrompt(int budget) {
    return '私の目標、プロジェクト、回答の好みを重要な順にまとめてください。私が伝えた事実のみを使い、推測、機密情報、秘密は除いてください。一人称で見出しを付けず、1行に1件、合計$budget文字以内で書いてください。';
  }

  @override
  String get emailVerified => 'メールアドレスを確認済み';

  @override
  String get security => 'セキュリティ';

  @override
  String get securityDescription => 'アカウントの確認状況とログイン方法を確認できます。';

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
  String get dataSyncStateDisabled => 'オフ';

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
  String get dataSyncSectionStorage => 'ストレージ';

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
  String get dataSyncCatDocuments => 'ドキュメント';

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
  String get identity => 'アイデンティティ';

  @override
  String get accessoryColors => 'アクセサリーの色';

  @override
  String get voicesEmpty => '利用できる音声はまだありません。';

  @override
  String unlinkExplanation(String method, String remaining) {
    return '$method を削除すると、この方法でログインできなくなります。引き続き $remaining でログインできます。';
  }

  @override
  String get skillsCustom => 'マイスキル';

  @override
  String get skillsAddFromGithub => 'GitHub から追加';

  @override
  String get skillsGithubLink => 'リポジトリまたはリンクから SKILL.md を取得';

  @override
  String get skillsGithubHelp =>
      'GitHub のリポジトリまたは SKILL.md ファイルへのリンクを貼り付けてください。スキルを使う前に指示内容を確認できます。';

  @override
  String get skillsGithubAdd => 'スキルを取得';

  @override
  String get skillsGithubInvalid =>
      'GitHub のリポジトリまたは SKILL.md ファイルへの HTTPS リンクを使用してください。';

  @override
  String get skillsGithubNotFound => 'リンク先に SKILL.md が見つかりません。';

  @override
  String get skillsGithubTooLarge => 'スキルファイルが大きすぎます。';

  @override
  String get skillsGithubEmpty => 'このファイルには使用できる指示がありません。';

  @override
  String skillsGithubTooLong(int max) {
    return 'このスキルの指示は$max文字を超えています。';
  }

  @override
  String get skillsGithubBlocked => '安全フィルターがこのスキルをブロックしました。';

  @override
  String get skillsGithubBusy =>
      'GitHubのリクエスト上限に達しました。後でもう一度試すか、SKILL.mdファイルへの直接リンクを貼り付けてください。';

  @override
  String get skillsGithubChoose => 'スキルを選択';

  @override
  String get skillsGithubOffline => 'GitHub に接続できません。接続を確認してもう一度お試しください。';

  @override
  String get skillsGithubLimit => 'インポートしたスキルは最大20件まで保存できます。先に1件削除してください。';

  @override
  String get skillsDeleteConfirm => 'このスキルを削除しますか？';

  @override
  String get skillsInstructions => '指示内容';
}
