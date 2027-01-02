import 'package:cortex/plugins/model.dart';
import 'package:cortex/skills/library.dart';
import 'package:cortex/skills/scope.dart';
import 'package:cortex/skills/selection.dart';
import 'package:cortex/skills/skills.dart';
import 'conversation.dart';
// lib/chat/providers/input.dart

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart'
    show FileImage, ImageProvider, NetworkImage;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cortex/chat/messages/messages.dart';

// ignore: depend_on_referenced_packages
import 'package:cortex/security/media_vault.dart';
import 'package:path/path.dart' as p; // Useful for extension checking

// =================================================================************
// SECTION 0: DEFINITIONS & MODELS
// =================================================================************

enum ChatInputMode {
  none,
  study,
  quiz,
  offline,
  featureReasoning,
  imageGeneration,
  videoGeneration,
  audioGeneration,
  musicGeneration,
}

enum AttachmentType { image, document }

/// A simple wrapper class to categorize attachments for the UI.
class InputAttachment {
  final File file;
  final AttachmentType type;

  InputAttachment({required this.file, required this.type});

  /// Web attachments are `data:` URLs (see InputService): their path carries
  /// no file name, so name/extension are derived from the embedded MIME type
  /// there instead of the meaningless path tail.
  String get fileName {
    final path = file.path;
    if (path.startsWith('data:')) {
      final ext = _dataUrlExtension(path);
      return 'attachment.${ext.isEmpty ? 'bin' : ext}';
    }
    return MediaVault.label(path);
  }

  String get extension {
    final path = file.path;
    if (path.startsWith('data:')) return _dataUrlExtension(path);
    return p.extension(path).toLowerCase();
  }

  /// Display provider that works on every platform: on web the attachment
  /// "path" is a `data:` URL (dart:io File operations are unavailable in the
  /// browser), which the web image engine decodes natively.
  ///
  /// Cached: the provider is created once per attachment instead of on
  /// every build, so hot rebuilds (composer expansion, strip animations)
  /// stop re-allocating providers for multi-megabyte data: URLs.
  ImageProvider get displayImage {
    if (_displayImage != null) return _displayImage!;
    return _displayImage = kIsWeb
        ? NetworkImage(file.path) as ImageProvider
        : FileImage(file);
  }

  ImageProvider? _displayImage;

  static String _dataUrlExtension(String dataUrl) {
    // Tolerate parameter-less data URLs ("data:<mime>,...") as well.
    final end = dataUrl.contains(";")
        ? dataUrl.indexOf(";")
        : dataUrl.indexOf(",");
    if (end <= 5) return "";
    final header = dataUrl.substring(5, end);
    final subtype = header.split("/");
    if (subtype.length < 2) return "";
    return subtype[1].split("-").first.toLowerCase();
  }
}

/// A dedicated provider responsible for managing the transient state of the user input area.
abstract interface class DraftBackTarget {
  void previewDraftBack(double progress);
  void finishDraftBack(bool commit);
}

class InputProvider with ChangeNotifier {
  // Only the currently enlarged composer owns system back.
  DraftBackTarget? draftBack;

  bool collapseDraft() {
    final target = draftBack;
    if (target == null) return false;
    target.finishDraftBack(true);
    return true;
  }

  final pluginDraft = PluginDraft();
  final _skills = SkillSelection();
  final _library = SkillLibrary();
  // ===========================================================================
  // SECTION 1: PRIVATE STATE VARIABLES
  // ===========================================================================

  // --- Editing State ---
  bool _isEditingMode = false;
  int? _editingMessageIndex;
  String? _originalMessageText;

  // --- Attachment State (Universal System) ---
  final List<InputAttachment> _attachments = [];
  bool _isAttachmentLoading = false;

  // --- Voice & Features ---
  bool _isVoiceRecording = false;
  bool _isVoiceModeActive = false;
  bool _isVoiceOverlayExpanded = false;
  StreamSubscription? _authSub;
  ChatInputMode _featureMode = ChatInputMode.none;

  // --- Web Search ---
  bool _enableWebSearch = false;

  // --- RAG (Document Chat) ---
  bool _ragEnabled = false;
  final List<String> _ragDocumentIds = [];

  // Keep unsent text in process memory only. A null key is the new chat.
  final _drafts = <String?, String>{};
  String? _draftId;
  final ConversationProvider? _conversations;
  void _onChatChanged() {
    final chat = _conversations!;
    if (chat.conversationID == null && chat.isLoadingMessages) return;
    switchDraft(chat.conversationID);
  }

  void switchDraft(String? id) {
    if (id == _draftId) return;
    if (_globalDraft.isNotEmpty) _drafts[_draftId] = _globalDraft;
    _draftId = id;
    _globalDraft = _drafts.remove(id) ?? '';
    pluginDraft.clear();
    notifyListeners();
  }

  String _globalDraft = '';

  // ===========================================================================
  // SECTION 1.5: INITIALIZATION
  // ===========================================================================

  InputProvider([this._conversations]) {
    _draftId = _conversations?.conversationID;
    _conversations?.addListener(_onChatChanged);
    try {
      var sessionUid = FirebaseAuth.instance.currentUser?.uid;
      _authSub = FirebaseAuth.instance.authStateChanges().listen((User? user) {
        final previousUid = sessionUid;
        sessionUid = user?.uid;
        if (user == null || (previousUid != null && previousUid != sessionUid)) {
          resetForLogout();
        }
        if (user != null) _restoreSkills(user.uid);
      });
    } catch (_) {
      // Ignore during testing
    }
  }

  bool _disposed = false;

  Future<void> _restoreSkills(String uid) async {
    await _library.load(uid);
    await _skills.load(uid, _library.items);
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _conversations?.removeListener(_onChatChanged);
    _authSub?.cancel();
    super.dispose();
  }

  // ===========================================================================
  // SECTION 2: PUBLIC GETTERS
  // ===========================================================================

  String get globalDraft => _globalDraft;

  ChatInputMode get featureMode => _featureMode;

  // Editing
  bool get isEditingMode => _isEditingMode;

  int? get editingMessageIndex => _editingMessageIndex;

  String? get originalMessageText => _originalMessageText;

  // Attachments
  List<InputAttachment> get attachments => List.unmodifiable(_attachments);

  bool get hasAttachments => _attachments.isNotEmpty;

  bool get isAttachmentLoading => _isAttachmentLoading;

  int get attachmentCount => _attachments.length;

  // Voice
  bool get isVoiceRecording => _isVoiceRecording;

  bool get isVoiceModeActive => _isVoiceModeActive;

  /// Presentation only: compact and expanded both keep Flow/X and hide input.
  /// Voice activation owns the composer morph; only exit restores text input.
  bool get isVoiceOverlayExpanded => _isVoiceOverlayExpanded;

  // Web Search
  bool get enableWebSearch => _enableWebSearch;

  // RAG (Document Chat)
  bool get ragEnabled => _ragEnabled;

  /// Document ids selected for toggle-mode retrieval.
  List<String> get ragDocumentIds => List.unmodifiable(_ragDocumentIds);

  // ===========================================================================
  // SECTION 3: STATE MUTATION METHODS (ACTIONS)
  // ===========================================================================

  // -------------------- Skills --------------------

  /// The skill turned on in the open chat.
  Skill? get skill => _skills.of(_draftId);

  Skill? skillFor(String? chat) => _skills.of(chat);

  /// Skills imported from GitHub for this account.
  List<Skill> get customSkills => _library.items;

  Future<void> addCustomSkill(Skill skill) async {
    await _library.add(skill);
    _skills.replaceSkill(skill);
    notifyListeners();
  }

  Future<void> removeCustomSkill(Skill skill) async {
    await _library.remove(skill.id);
    _skills.removeSkill(skill.id);
    notifyListeners();
  }

  void selectSkill(Skill? skill) {
    _skills.select(_draftId, skill);
    if (skill != null && !skillsFitMode(_featureMode)) {
      _featureMode = ChatInputMode.none;
    }
    notifyListeners();
  }

  /// Keeps the skill picked before the first message on the chat it created.
  /// Call before the conversation id changes.
  void adoptSkill(String chat) => _skills.adopt(chat);

  // -------------------- Feature & Voice Modes --------------------

  void setFeatureMode(ChatInputMode mode) {
    _featureMode = mode;
    if (mode != ChatInputMode.none) {
      _enableWebSearch = false;
    }
    notifyListeners();
  }

  /// Clears feature mode only if it's offline mode.
  /// Non-offline features (like reasoning) persist across chat switches.
  void clearFeatureModeIfOffline() {
    if (_featureMode == ChatInputMode.offline) {
      _featureMode = ChatInputMode.none;
      notifyListeners();
    }
  }

  /// Force clears any feature mode (use for full reset).
  void clearFeatureMode() {
    _featureMode = ChatInputMode.none;
    notifyListeners();
  }

  void setVoiceRecording(bool value) {
    _isVoiceRecording = value;
    notifyListeners();
  }

  void setVoiceModeActive(bool isActive) {
    if (_isVoiceModeActive == isActive) return;
    _isVoiceModeActive = isActive;
    if (!isActive) {
      // Leaving Voice Mode always collapses the orb state: the composer must
      // never come back with a phantom "expanded" morph applied.
      _isVoiceOverlayExpanded = false;
    }
    notifyListeners();
  }

  /// Expands/collapses the Voice Mode orb overlay. Only meaningful while
  /// Voice Mode is active; the overlay owns the actual transition animation.
  void setVoiceOverlayExpanded(bool expanded) {
    if (_isVoiceOverlayExpanded == expanded) return;
    if (_isVoiceModeActive && !expanded) {
      // Stays consistent only inside an active voice mode.
      _isVoiceOverlayExpanded = false;
      notifyListeners();
      return;
    }
    if (!_isVoiceModeActive) return;
    _isVoiceOverlayExpanded = expanded;
    notifyListeners();
  }

  void toggleWebSearch() {
    _enableWebSearch = !_enableWebSearch;
    if (_enableWebSearch && _featureMode != ChatInputMode.none) {
      _featureMode = ChatInputMode.none;
    }
    notifyListeners();
  }

  void clearWebSearch() {
    if (_enableWebSearch) {
      _enableWebSearch = false;
      notifyListeners();
    }
  }

  // -------------------- RAG (Document Chat) State --------------------

  void toggleRag() {
    _ragEnabled = !_ragEnabled;
    if (_ragEnabled && _featureMode != ChatInputMode.none) {
      _featureMode = ChatInputMode.none;
    }
    notifyListeners();
  }

  void setRagEnabled(bool enabled) {
    if (_ragEnabled == enabled) return;
    _ragEnabled = enabled;
    notifyListeners();
  }

  void setRagDocuments(List<String> documentIds) {
    _ragDocumentIds
      ..clear()
      ..addAll(documentIds);
    if (_ragDocumentIds.isEmpty) {
      _ragEnabled = false;
    }
    notifyListeners();
  }

  void clearRag() {
    _ragEnabled = false;
    _ragDocumentIds.clear();
    notifyListeners();
  }

  // -------------------- Attachment Management --------------------

  void addAttachment(File file, {required bool isImage}) {
    if (_attachments.length >= 9) {
      debugPrint("InputProvider: Attachment limit reached. Ignoring.");
      return;
    }

    _attachments.add(
      InputAttachment(
        file: file,
        type: isImage ? AttachmentType.image : AttachmentType.document,
      ),
    );
    notifyListeners();
  }

  void removeAttachmentAt(int index) {
    if (index >= 0 && index < _attachments.length) {
      _attachments.removeAt(index);
      notifyListeners();
    }
  }

  void clearAttachments() {
    if (_attachments.isNotEmpty) {
      _attachments.clear();
      notifyListeners();
    }
  }

  void setAttachmentLoading(bool isLoading) {
    if (_isAttachmentLoading != isLoading) {
      _isAttachmentLoading = isLoading;
      notifyListeners();
    }
  }

  // -------------------- Editing Mode Actions --------------------

  /// Activates message editing mode.
  /// Populates the input field and attachment list from the existing message.
  void startEditing(int index, Message messageToEdit) {
    pluginDraft.clear();
    _isEditingMode = true;
    _editingMessageIndex = index;
    _originalMessageText = messageToEdit.text;

    // Clear current attachments to avoid mixing new uploads with the edited message's old files
    _attachments.clear();

    // --- RECONSTRUCTION LOGIC ---
    // The Message class handles migration internally.
    // Even old messages with 'photoPath' in the DB will have that path inside
    // 'attachmentPaths' when loaded into memory.
    if (messageToEdit.attachmentPaths.isNotEmpty) {
      for (final path in messageToEdit.attachmentPaths) {
        final file = File(path);
        // Only add if the file still exists on the device
        if (file.existsSync()) {
          final isImage = _isImageFile(path);
          _attachments.add(
            InputAttachment(
              file: file,
              type: isImage ? AttachmentType.image : AttachmentType.document,
            ),
          );
        }
      }
    }

    notifyListeners();
  }

  /// Deactivates editing mode and discards changes.
  void cancelEditing() {
    _resetEditState();
    notifyListeners();
  }

  /// Completes the editing process.
  void finishEditing() {
    _resetEditState();
    notifyListeners();
  }

  /// Helper to reset purely editing-related state variables.
  void _resetEditState() {
    _isEditingMode = false;
    _editingMessageIndex = null;
    _originalMessageText = null;
    _attachments.clear();
  }

  // -------------------- Global Draft Management --------------------

  void updateGlobalDraft(String text) {
    if (_isEditingMode) return;
    pluginDraft.retain(text);
    if (_globalDraft != text) {
      _globalDraft = text;
    }
  }

  /// Replaces the composer draft from an external flow such as a document
  /// study template. Unlike keystroke updates this notifies the composer so
  /// an already-mounted input field reflects the change immediately.
  void setGlobalDraftFromAction(String text) {
    pluginDraft.clear();
    if (_globalDraft == text) return;
    _globalDraft = text;
    notifyListeners();
  }

  // -------------------- Global Reset --------------------

  void resetInputState() {
    pluginDraft.clear();
    _isEditingMode = false;
    _editingMessageIndex = null;
    _originalMessageText = null;
    _attachments.clear();
    _isVoiceRecording = false;
    _isAttachmentLoading = false;
    _featureMode = ChatInputMode.none;
    _enableWebSearch = false;
    _ragEnabled = false;
    _ragDocumentIds.clear();
    // NOTE: We do NOT clear _globalDraft here.
    // This allows maintaining text when switching chats.
    notifyListeners();
  }

  /// Strictly resets everything including the global draft for a complete sign-out,
  /// ensuring no drafts leak into another user's account.
  void resetForLogout() {
    _drafts.clear();
    _skills.clear();
    _library.clear();
    _draftId = null;
    _globalDraft = '';
    resetInputState();
  }

  /// Clears everything including the draft. Called after successful send.
  void clearAllInput() {
    _globalDraft = '';
    resetInputState();
  }

  /// Clears text, draft, and attachments after a send, but PERSISTS feature toggles
  /// (e.g. Web Search, Reasoning) so the user doesn't have to re-enable them per message.
  void clearAfterSend() {
    pluginDraft.clear();
    _globalDraft = '';
    _isEditingMode = false;
    _editingMessageIndex = null;
    _originalMessageText = null;
    _attachments.clear();
    _isVoiceRecording = false;
    _isAttachmentLoading = false;
    // Note: We deliberately KEEP _featureMode and _enableWebSearch intact!
    notifyListeners();
  }

  // -------------------- Helpers --------------------

  bool _isImageFile(String path) {
    final ext = p.extension(path).toLowerCase().replaceAll('.', '');
    return [
      'jpg',
      'jpeg',
      'png',
      'webp',
      'gif',
      'bmp',
      'heic',
      'heif',
    ].contains(ext);
  }
}
