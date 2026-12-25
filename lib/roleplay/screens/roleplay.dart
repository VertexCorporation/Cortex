import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// lib/roleplay/screens/roleplay_chat_screen.dart
//
// The immersive roleplay chat screen — full RP experience.

import 'package:cortex/app.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/firewall.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../theme.dart';
import '../models/character.dart';
import '../provider.dart';
import '../service.dart';
import 'screen.dart';

part 'roleplay/options.dart';
part 'roleplay/messages.dart';

class RoleplayChatScreen extends StatefulWidget {
  final RoleplayCharacter character;

  const RoleplayChatScreen({super.key, required this.character});

  @override
  State<RoleplayChatScreen> createState() => _RoleplayChatScreenState();
}

class _RoleplayChatScreenState extends State<RoleplayChatScreen>
    with TickerProviderStateMixin {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocus = FocusNode();
  final RoleplayService _service = RoleplayService();

  late AnimationController _sendBtnCtrl;
  bool _showOpeners = true;
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _sendBtnCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _inputController.addListener(() {
      if (_inputController.text.isNotEmpty) {
        _sendBtnCtrl.forward();
      } else {
        _sendBtnCtrl.reverse();
      }
    });
    _initSession();
  }

  Future<void> _initSession() async {
    final rp = context.read<RoleplayProvider>();
    final session = await rp.startSession(widget.character);
    if (mounted) {
      setState(() {
        _showOpeners = session.messages.isEmpty;
        _isInitializing = false;
      });
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _inputFocus.dispose();
    _sendBtnCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final char = widget.character;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          _buildAppBar(char),
          Expanded(
            child:CortexSwap(child: _isInitializing
                ? const CortexSkeleton(LoadingLayout.rows)
                : _buildMessageArea(char),),
          ),
          _buildInputBar(char),
        ],
      ),
    );
  }

  Widget _buildAppBar(RoleplayCharacter char) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.paddingOf(context).top + 10, 16, 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          // Back button
          GestureDetector(
            onTap: () {
              CortexHaptics.lightImpact();
              Navigator.pop(context);
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.secondaryColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: VertexIcon(Icons.arrow_back_ios_new_rounded,
                  color: AppColors.primaryColor.inverted,
                  size: CortexDesign.icon),
            ),
          ),
          const SizedBox(width: 12),

          // Character avatar
          GestureDetector(
            onTap: _openProfile,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: char.gradientColors),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(char.avatarEmoji,
                    style: const TextStyle(fontSize: 20)),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Name + status
          Expanded(
            child: GestureDetector(
              onTap: _openProfile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    char.name,
                    style: TextStyle(
                      color: AppColors.primaryColor.inverted,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Consumer<RoleplayProvider>(
                    builder: (context, rp, _) => Text(
                      rp.isSendingMessage ? 'yazıyor...' : char.tagline,
                      style: TextStyle(
                        color: rp.isSendingMessage
                            ? AppColors.senaryColor
                            : AppColors.tertiaryColor,
                        fontSize: 12,
                        fontStyle: rp.isSendingMessage
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Options
          GestureDetector(
            onTap: _showOptions,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.secondaryColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: VertexIcon(Icons.more_vert_rounded,
                  color: AppColors.primaryColor.inverted,
                  size: CortexDesign.icon),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar(RoleplayCharacter char) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 10, 16, MediaQuery.paddingOf(context).bottom + 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          // Mood/emotion selector
          GestureDetector(
            onTap: _showMoodSelector,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.secondaryColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: const Center(
                child: Text('😊', style: TextStyle(fontSize: 18)),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Text input
          Expanded(
            child: Container(
              constraints: const BoxConstraints(maxHeight: 120),
              decoration: BoxDecoration(
                color: AppColors.secondaryColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: TextField(
                controller: _inputController,
                focusNode: _inputFocus,
                maxLines: null,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(
                    color: AppColors.primaryColor.inverted, fontSize: 15),
                decoration: InputDecoration(
                  hintText: '${char.name}\'a yaz...',
                  hintStyle:
                      TextStyle(color: AppColors.tertiaryColor, fontSize: 15),
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Send button
          Consumer<RoleplayProvider>(
            builder: (context, rp, _) {
              final canSend = !rp.isSendingMessage &&
                  _inputController.text.trim().isNotEmpty;
              return GestureDetector(
                onTap: canSend ? _sendMessage : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: canSend
                        ? LinearGradient(colors: char.gradientColors)
                        : null,
                    color: canSend ? null : AppColors.secondaryColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: canSend ? Colors.transparent : AppColors.border,
                    ),
                  ),
                  child: rp.isSendingMessage
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: ActionShimmer(color: AppColors.tertiaryColor),
                          ),
                        )
                      : VertexIcon(
                          Icons.send_rounded,
                          color:
                              canSend ? Colors.white : AppColors.tertiaryColor,
                          size: CortexDesign.icon,
                        ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();
    setState(() => _showOpeners = false);
    CortexHaptics.lightImpact();

    final sessionProvider = context.read<ChatSessionProvider>();
    final selectedModel = sessionProvider.selectedModel;
    final dio = context.read<Dio>();
    final flaggedText = AppLocalizations.of(context)!.errorPromptFlagged;

    await context.read<RoleplayProvider>().sendMessage(
          text: text,
          aiResponseFn: (history, character) async {
            if (selectedModel == null) {
              return '⚠️ Lütfen bir model seç.';
            }
            try {
              return await _service.generateResponse(
                history: history,
                character: character,
                model: selectedModel,
                dio: dio,
              );
            } on PromptFirewallBlockedException {
              return '⛔ $flaggedText';
            }
          },
        );
  }

  void _sendOpener(String opener) {
    // Show the opener as if user sent it
    _inputController.text = opener;
    _sendMessage();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _copyMessage(String text) {
    Clipboard.setData(ClipboardData(text: Preferences.copyText(text)));
    CortexHaptics.mediumImpact();
    IntrovertNotificationService.show(
      context,
      'Kopyalandı',
      type: NotificationType.success,
    );
  }

  void _openProfile() {
    Navigator.push(
      context,
      cortexPanelRoute(
        builder: (_) => CharacterProfileScreen(character: widget.character),
      ),
    );
  }

  void _showOptions() {
    showCortexSheet(
      context: context,
      builder: (_) => _OptionsSheet(
        character: widget.character,
        onClearChat: () {
          Navigator.pop(context);
          _clearChat();
        },
        onViewProfile: () {
          Navigator.pop(context);
          _openProfile();
        },
      ),
    );
  }

  void _clearChat() async {
    final rp = context.read<RoleplayProvider>();
    if (rp.activeSession != null) {
      await rp.deleteSession(rp.activeSession!.id);
      await rp.startSession(widget.character);
    }
    setState(() {
      _showOpeners = true;
    });
  }

  void _showMoodSelector() {
    showCortexSheet(
      context: context,
      builder: (_) => _MoodSelector(
        onMoodSelected: (mood) {
          Navigator.pop(context);
          _inputController.text = _inputController.text + mood;
        },
      ),
    );
  }
}
