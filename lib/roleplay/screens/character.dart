import 'package:cortex/settings/widgets/panel.dart' show panelFieldDecoration;
import 'package:cortex/overflow.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/counted_field.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/design.dart';
// lib/roleplay/screens/create_character_screen.dart
//
// Full-featured bot / character creation screen.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:cortex/app.dart';
import '../../theme.dart';
import '../models/character.dart';
import '../provider.dart';

part 'character/dialogs.dart';
part 'character/identity.dart';
part 'character/prompt.dart';
part 'character/templates.dart';

const _uuid = Uuid();

class CreateCharacterScreen extends StatefulWidget {
  final RoleplayCharacter? editingCharacter;

  const CreateCharacterScreen({super.key, this.editingCharacter});

  @override
  State<CreateCharacterScreen> createState() => _CreateCharacterScreenState();
}

class _CreateCharacterScreenState extends State<CreateCharacterScreen>
    with TickerProviderStateMixin {
  late final TabController _stepController;

  // Form controllers
  final _nameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _systemPromptCtrl = TextEditingController();
  final _backgroundCtrl = TextEditingController();
  final _worldCtrl = TextEditingController();

  String _selectedEmoji = '🤖';
  CharacterCategory _selectedCategory = CharacterCategory.original;
  List<PersonalityTrait> _traits = [];
  List<String> _openers = [''];
  List<Color> _gradientColors = [
    const Color(0xFF6C63FF),
    const Color(0xFF3A3A8C),
  ];
  bool _isCreating = false;

  final _nameFormKey = GlobalKey<FormState>();

  static const _stepLabels = [
    'Kimlik',
    'Kişilik',
    'Prompt',
    'Önizleme',
  ];

  static const _presetGradients = [
    [Color(0xFF6C63FF), Color(0xFF3A3A8C)],
    [Color(0xFFFF6B9D), Color(0xFFFFB3CC)],
    [Color(0xFF00BCD4), Color(0xFF006064)],
    [Color(0xFF4CAF50), Color(0xFF1B5E20)],
    [Color(0xFFFF5722), Color(0xFFBF360C)],
    [Color(0xFF9C27B0), Color(0xFF4A148C)],
    [Color(0xFFFFEB3B), Color(0xFFF57F17)],
    [Color(0xFF2196F3), Color(0xFF0D47A1)],
    [Color(0xFFE91E63), Color(0xFF880E4F)],
    [Color(0xFF009688), Color(0xFF004D40)],
  ];

  @override
  void initState() {
    super.initState();
    _stepController = TabController(length: 4, vsync: this);

    // Populate if editing
    if (widget.editingCharacter != null) {
      final c = widget.editingCharacter!;
      _nameCtrl.text = c.name;
      _taglineCtrl.text = c.tagline;
      _descCtrl.text = c.description;
      _systemPromptCtrl.text = c.systemPrompt;
      _backgroundCtrl.text = c.backgroundStory;
      _worldCtrl.text = c.worldContext ?? '';
      _selectedEmoji = c.avatarEmoji;
      _selectedCategory = c.category;
      _traits = List.from(c.traits);
      _openers =
          c.exampleOpeners.isNotEmpty ? List.from(c.exampleOpeners) : [''];
      _gradientColors = List.from(c.gradientColors);
    }
  }

  @override
  void dispose() {
    _stepController.dispose();
    _nameCtrl.dispose();
    _taglineCtrl.dispose();
    _descCtrl.dispose();
    _systemPromptCtrl.dispose();
    _backgroundCtrl.dispose();
    _worldCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          _buildHeader(),
          _buildStepIndicator(),
          Expanded(
            child: TabBarView(
              controller: _stepController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildStep1Identity(),
                _buildStep2Personality(),
                _buildStep3Prompt(),
                _buildStep4Preview(),
              ],
            ),
          ),
          _buildBottomNav(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.paddingOf(context).top + 12, 20, 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: AnimatedBuilder(
        animation: _stepController,
        builder: (_, _) {
          final step = _stepController.index;
          return Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.secondaryColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: VertexIcon(Icons.close_rounded,
                      color: AppColors.primaryColor.inverted,
                      size: CortexDesign.icon),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.editingCharacter != null
                          ? 'Karakteri Düzenle'
                          : 'Bot Oluştur',
                      style: TextStyle(
                        color: AppColors.primaryColor.inverted,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _stepLabels[step],
                      style: TextStyle(
                        color: AppColors.tertiaryColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: _gradientColors),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${step + 1}/4',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStepIndicator() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: AnimatedBuilder(
        animation: _stepController,
        builder: (_, _) {
          return Row(
            children: List.generate(4, (index) {
              final isActive = _stepController.index == index;
              final isCompleted = _stepController.index > index;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index < 3 ? 6 : 0),
                  child: Column(
                    children: [
                      Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color:
                              isCompleted || isActive ? null : AppColors.border,
                          gradient: isCompleted || isActive
                              ? LinearGradient(colors: _gradientColors)
                              : null,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _stepLabels[index],
                        style: TextStyle(
                          color: isActive
                              ? AppColors.primaryColor.inverted
                              : AppColors.tertiaryColor,
                          fontSize: 10,
                          fontWeight:
                              isActive ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      padding: EdgeInsets.fromLTRB(
          20, 12, 20, MediaQuery.paddingOf(context).bottom + 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: AnimatedBuilder(
        animation: _stepController,
        builder: (_, _) {
          final step = _stepController.index;
          return Row(
            children: [
              if (step > 0)
                Expanded(
                  child: GestureDetector(
                    onTap: _prevStep,
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: AppColors.secondaryColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            VertexIcon(Icons.arrow_back_rounded,
                                size: CortexDesign.icon,
                                color: AppColors.primaryColor.inverted),
                            const SizedBox(width: 4),
                            Text(
                              'Geri',
                              style: TextStyle(
                                  color: AppColors.primaryColor.inverted,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (step > 0) const SizedBox(width: 12),
              if (step < 3)
                Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap: _nextStep,
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: _gradientColors),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: _gradientColors.last.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Devam',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const VertexIcon(Icons.arrow_forward_rounded,
                                color: Colors.white, size: CortexDesign.icon),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  void _nextStep() {
    if (_stepController.index == 0) {
      if (!(_nameFormKey.currentState?.validate() ?? true)) return;
    }
    if (_stepController.index < 3) {
      _stepController.animateTo(_stepController.index + 1);
    }
  }

  void _prevStep() {
    if (_stepController.index > 0) {
      _stepController.animateTo(_stepController.index - 1);
    }
  }

  void _pickEmoji() {
    showCortexSheet(
      context: context,
      builder: (_) => _EmojiPicker(
        selected: _selectedEmoji,
        onSelected: (e) {
          setState(() => _selectedEmoji = e);
          Navigator.pop(context);
        },
      ),
    );
  }

  void _addTrait() {
    showCortexSheet(
      context: context,
      builder: (_) => _TraitAddSheet(
        usedEmojis: _traits.map((t) => t.emoji).toList(),
        onAdd: (trait) {
          setState(() => _traits.add(trait));
          Navigator.pop(context);
        },
      ),
    );
  }


  void _updateView(void Function() change) => setState(change);
}
