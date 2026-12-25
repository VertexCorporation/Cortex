import 'package:cortex/overflow.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/design.dart';
// lib/rag/screens/document_library_screen.dart
//
// Full-screen document library for RAG ("Document Chat"):
// - Lists indexed documents with status (ready / indexing / failed).
// - Adds new documents via the system file picker and indexes them on-device.
// - Lets the user select documents for toggle-mode chat and enable/disable
//   document chat, syncing the choice into [InputProvider].

import 'dart:io';

import 'package:cortex/app.dart';
import 'package:cortex/appbar.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/rag/chat.dart';
import 'package:cortex/rag/models.dart';
import 'package:cortex/rag/provider.dart';
import 'package:cortex/theme.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

part 'documents/studio.dart';
part 'documents/tiles.dart';

class DocumentLibraryScreen extends StatelessWidget {
  const DocumentLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _DocumentLibraryScreenView();
  }
}

class _DocumentLibraryScreenView extends StatefulWidget {
  const _DocumentLibraryScreenView();

  @override
  State<_DocumentLibraryScreenView> createState() =>
      _DocumentLibraryScreenViewState();
}

class _DocumentLibraryScreenViewState
    extends State<_DocumentLibraryScreenView> {
  static const int _maxFileSizeBytes = 10 * 1024 * 1024; // 10 MB

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ragProvider = context.read<RagProvider>();
      final inputProvider = context.read<InputProvider>();
      // Reflect the currently active document chat selection (if any).
      if (inputProvider.ragEnabled && inputProvider.ragDocumentIds.isNotEmpty) {
        ragProvider.setSelection(inputProvider.ragDocumentIds.toSet());
      }
      ragProvider.loadDocuments();
    });
  }

  void _onToggleSelection(String id) {
    final ragProvider = context.read<RagProvider>();
    ragProvider.toggleSelection(id);
    // Keep InputProvider in sync so live changes apply immediately while
    // document chat is already enabled.
    final inputProvider = context.read<InputProvider>();
    if (inputProvider.ragEnabled) {
      inputProvider.setRagDocuments(ragProvider.selectedDocumentIds.toList());
    }
  }

  // ---------------------------------------------------------------------
  // Adding documents
  // ---------------------------------------------------------------------

  Future<void> _addDocuments() async {
    final ragProvider = context.read<RagProvider>();
    final l10n = AppLocalizations.of(context)!;

    FilePickerResult? result;
    try {
      result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: kRagDocumentExtensions.toList(),
        allowMultiple: true,
      );
    } catch (e) {
      debugPrint('[RagLibrary] pick failed: $e');
      return;
    }

    if (result == null || result.files.isEmpty) return;

    for (final picked in result.files) {
      final path = picked.path;
      if (path == null || path.isEmpty) continue;

      final ext = _extensionOf(path);
      if (!kRagDocumentExtensions.contains(ext)) {
        _showToast(l10n.ragUnsupportedType);
        continue;
      }

      final size = await File(path).length();
      if (size > _maxFileSizeBytes) {
        _showToast(l10n.ragFileTooBig);
        continue;
      }

      final doc = await ragProvider.indexFile(
        filePath: path,
        title: _stripExtension(picked.name),
      );
      if (doc == null) {
        _showToast(l10n.ragStatusFailed);
        continue;
      }

      // Auto-select freshly indexed documents so toggle mode is immediately
      // useful without an extra tap.
      if (!ragProvider.selectedDocumentIds.contains(doc.id)) {
        _onToggleSelection(doc.id);
      }
      _showToast(l10n.ragAddedToChat);
    }
  }

  // ---------------------------------------------------------------------
  // Deleting / re-indexing
  // ---------------------------------------------------------------------

  Future<void> _confirmDelete(RagDocument doc) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showCortexDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
          shape: CortexGlass.shape, backgroundColor: CortexGlass.dialog,
        title: Text(
          l10n.ragDeleteConfirm,
          style: TextStyle(color: AppColors.primaryColor.inverted),
        ),
        content: Text(
          doc.title,
          style: TextStyle(
            color: AppColors.primaryColor.inverted.withValues(alpha: 0.8),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              l10n.cancel,
              style: TextStyle(color: AppColors.primaryColor.inverted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              l10n.delete,
              style: const TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final ragProvider = context.read<RagProvider>();
    final inputProvider = context.read<InputProvider>();
    await ragProvider.removeDocument(doc.id);
    // Drop the deleted document from the active document chat selection.
    if (inputProvider.ragEnabled) {
      inputProvider.setRagDocuments(ragProvider.selectedDocumentIds.toList());
    }
  }

  void _reindex(RagDocument doc) {
    context.read<RagProvider>().indexFile(
      filePath: doc.filePath,
      title: doc.title,
    );
  }

  // ---------------------------------------------------------------------
  // Enable / disable chat
  // ---------------------------------------------------------------------

  void _applySelection() {
    final ragProvider = context.read<RagProvider>();
    final inputProvider = context.read<InputProvider>();
    final selected = ragProvider.selectedDocumentIds.toList();

    if (selected.isEmpty) return;

    inputProvider.setRagDocuments(selected);
    inputProvider.setRagEnabled(true);
    Navigator.of(context).pop();
  }

  void _startStudyOutput(_StudyOutput output) {
    final ragProvider = context.read<RagProvider>();
    final inputProvider = context.read<InputProvider>();
    final selected = ragProvider.documents
        .where(
          (doc) =>
              ragProvider.selectedDocumentIds.contains(doc.id) &&
              doc.status == RagDocumentStatus.indexed,
        )
        .map((doc) => doc.id)
        .toList(growable: false);
    if (selected.isEmpty) return;

    final isTurkish = Localizations.localeOf(context).languageCode == 'tr';
    final prompt = switch (output) {
      _StudyOutput.audioLesson =>
        isTurkish
            ? 'Seçili kaynak belgelerime dayanarak yaklaşık 5 dakikalık, doğal anlatımlı bir sesli ders metni hazırla. Konuyu merak uyandıran kısa bir girişle aç; temel fikirleri örneklerle açıkla; sonunda kısa tekrar ve üç kontrol sorusu ekle. Yalnızca kaynaklarda olan bilgileri kullan, her bölümün sonunda kaynak belge ve sayfa/bölüm bilgisini belirt; kaynakta olmayan noktaları açıkça söyle. Metni Cortex’te sesli dinlemeye uygun, akıcı biçimde yaz.'
            : 'Using only my selected source documents, write a natural, roughly five-minute audio lesson. Open with a short hook, explain the key ideas with examples, and end with a recap and three check questions. Cite the source document and page/section for each part, and clearly flag anything the sources do not establish. Make the script easy to listen to with Cortex read-aloud.',
      _StudyOutput.podcast =>
        isTurkish
            ? 'Seçili kaynakları kullanarak iki sunuculu, yaklaşık 6 dakikalık öğretici bir podcast diyaloğu yaz. Konuşma doğal ve eğlenceli olsun; sunucular birbirine soru sorsun, örnek ve kısa tekrarlar kullansın. Kaynak dışı bilgi ekleme; ilgili noktalarda belge ve sayfa/bölüm adını söyle. Sonda dinleyiciye üç kısa soru sor.'
            : 'Create a roughly six-minute educational podcast dialogue between two hosts using only my selected sources. Make it conversational and lively, with questions, examples, and short recaps. Do not add unsupported facts; mention the source document and page/section for each key claim. End with three quick listener questions. Format it for Cortex read-aloud.',
      _StudyOutput.presentation =>
        isTurkish
            ? 'Seçili kaynakları kullanarak 8 slaytlık, öğretici ve görsel hiyerarşisi net bir sunum hazırla. Önce ana mesajı belirle; her slaytta kısa başlık, en fazla 4 madde ve konuşmacı notları olsun. Kaynak belge ve sayfa/bölüm bilgisini notlarda göster; kaynakta olmayan bilgi ekleme. create_document aracı mevcutsa sunumu .pptx olarak oluştur ve ekle; değilse slaytları düzenli bir taslak halinde ver.'
            : 'Create a clear, teachable eight-slide presentation from my selected sources. Establish one main takeaway; give every slide a concise title, at most four bullets, and speaker notes. Cite source document and page/section in the notes; do not add unsupported facts. If create_document is available, create and attach a polished .pptx; otherwise provide the complete slide outline.',
    };

    inputProvider.setRagDocuments(selected);
    inputProvider.setRagEnabled(true);
    inputProvider.setGlobalDraftFromAction(prompt);
    Navigator.of(context).pop();
  }

  void _disableChat() {
    context.read<InputProvider>().clearRag();
    Navigator.of(context).pop();
  }

  // ---------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ragProvider = context.watch<RagProvider>();
    final inputProvider = context.watch<InputProvider>();
    final documents = ragProvider.documents;
    final selectedIds = ragProvider.selectedDocumentIds;
    final isEnabled = inputProvider.ragEnabled;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CortexAppBar(
        leadingMode: CortexLeadingMode.axon,
        titleText: l10n.ragScreenTitle,
        actions: [
          IconButton(
            onPressed: _addDocuments,
            tooltip: l10n.ragAddDocuments,
            icon: SvgPicture.asset(
              'assets/icons/plus.svg',
              width: CortexDesign.icon,
              height: CortexDesign.icon,
              colorFilter: ColorFilter.mode(
                AppColors.primaryColor.inverted,
                BlendMode.srcIn,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child:CortexSwap(child: ragProvider.isLoading && documents.isEmpty
                ? const CortexSkeleton(LoadingLayout.files)
                : documents.isEmpty
                ? _EmptyState(
                    icon: SvgPicture.asset(
                      'assets/icons/attachment.svg',
                      width: 56,
                      height: 56,
                      colorFilter: ColorFilter.mode(
                        AppColors.primaryColor.inverted.withValues(alpha: 0.2),
                        BlendMode.srcIn,
                      ),
                    ),
                    title: l10n.ragEmptyTitle,
                    description: l10n.ragEmptyDescription,
                    actionLabel: l10n.ragAddDocuments,
                    onAction: _addDocuments,
                  )
                : ListView(
                    padding: EdgeInsets.fromLTRB(
                      CortexDesign.readingInset(
                        MediaQuery.sizeOf(context).width,
                      ),
                      8,
                      CortexDesign.readingInset(
                        MediaQuery.sizeOf(context).width,
                      ),
                      24,
                    ),
                    children: [
                      _LearningStudioCard(
                        selectedCount: documents
                            .where(
                              (doc) =>
                                  selectedIds.contains(doc.id) &&
                                  doc.status == RagDocumentStatus.indexed,
                            )
                            .length,
                        onChoose: _startStudyOutput,
                      ),
                      const SizedBox(height: 12),
                      for (final doc in documents)
                        _DocumentTile(
                          document: doc,
                          isSelected:
                              selectedIds.contains(doc.id) &&
                              doc.status == RagDocumentStatus.indexed,
                          isIndexing: ragProvider.isIndexing(doc.filePath),
                          onTap: () {
                            if (doc.status != RagDocumentStatus.indexed) {
                              _reindex(doc);
                            } else {
                              _onToggleSelection(doc.id);
                            }
                          },
                          onDelete: () => _confirmDelete(doc),
                        ),
                    ],
                  ),),
          ),
          if (documents.isNotEmpty)
            _BottomBar(
              selectedCount: selectedIds.length,
              isEnabled: isEnabled,
              onApply: _applySelection,
              onDisable: _disableChat,
            ),
        ],
      ),
    );
  }

  String _extensionOf(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return '';
    return path.substring(dot + 1).toLowerCase();
  }

  String _stripExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    return dot > 0 ? fileName.substring(0, dot) : fileName;
  }

  void _showToast(String message) {
    if (!mounted) return;
    IntrovertNotificationService.show(
      context,
      message,
      type: NotificationType.neutral,
    );
  }
}
