part of '../character.dart';

// ── Supporting Widgets ─────────────────────────────────────────────────────

class _TemplateChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _TemplateChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.secondaryColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
              color: AppColors.primaryColor.inverted,
              fontSize: 13,
              fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          VertexIcon(Icons.circle_rounded,
              size: CortexDesign.icon, color: AppColors.tertiaryColor),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(color: AppColors.tertiaryColor, fontSize: 13)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.quaternaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(value,
                style: TextStyle(
                    color: AppColors.primaryColor.inverted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _EmojiPicker extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;

  static const _emojis = [
    '🤖',
    '🧙‍♀️',
    '🕵️',
    '⚔️',
    '🌸',
    '🔭',
    '⚡',
    '🌙',
    '🌿',
    '👾',
    '🦊',
    '🐉',
    '🧝',
    '👸',
    '🤠',
    '🦸',
    '🧟',
    '👻',
    '🎭',
    '🌺',
    '🦋',
    '🌊',
    '🔥',
    '❄️',
    '🌟',
    '💎',
    '🗡️',
    '🎸',
    '🎨',
    '📖',
    '🎪',
    '🦄',
    '🐺',
    '🦁',
    '🐻',
    '🦅',
    '🦉',
    '🐬',
    '🦈',
    '🌙',
    '☠️',
    '🧛',
    '🧜',
    '🧚',
    '🏴‍☠️',
    '🥷',
    '🕶️',
    '👩‍🚀',
    '👨‍🔬',
    '🧑‍🎨',
  ];

  const _EmojiPicker({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 16),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
                childAspectRatio: 1,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: _emojis.length,
              itemBuilder: (context, index) {
                final e = _emojis[index];
                return GestureDetector(
                  onTap: () => onSelected(e),
                  child: Container(
                    decoration: BoxDecoration(
                      color: e == selected
                          ? AppColors.senaryColor.withValues(alpha: 0.2)
                          : AppColors.secondaryColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: e == selected
                            ? AppColors.senaryColor
                            : AppColors.border,
                      ),
                    ),
                    child: Center(
                      child: Text(e, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
        ],
      ),
    );
  }
}

class _TraitAddSheet extends StatefulWidget {
  final List<String> usedEmojis;
  final ValueChanged<PersonalityTrait> onAdd;

  const _TraitAddSheet({required this.usedEmojis, required this.onAdd});

  @override
  State<_TraitAddSheet> createState() => _TraitAddSheetState();
}

class _TraitAddSheetState extends State<_TraitAddSheet> {
  final _nameCtrl = TextEditingController();
  String _selectedEmoji = '✨';

  static const _emojis = [
    '✨',
    '💪',
    '🧠',
    '💜',
    '🔥',
    '❄️',
    '⚡',
    '🌟',
    '🦁',
    '🐺',
    '⚖️',
    '🛡️',
    '🎭',
    '📜',
    '🌿',
    '💎',
    '🎵',
    '🔮',
    '🌊',
    '☀️',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, MediaQuery.paddingOf(context).bottom + 16),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'Özellik Ekle',
            style: TextStyle(
                color: AppColors.primaryColor.inverted,
                fontSize: 18,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),

          // Emoji row
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _emojis.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final e = _emojis[index];
                final isSelected = e == _selectedEmoji;
                return GestureDetector(
                  onTap: () => setState(() => _selectedEmoji = e),
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.senaryColor.withValues(alpha: 0.2)
                          : AppColors.secondaryColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.senaryColor
                            : AppColors.border,
                      ),
                    ),
                    child: Center(
                      child: Text(e, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _nameCtrl,
            style: TextStyle(color: AppColors.primaryColor.inverted),
            decoration: InputDecoration(
              hintText: 'Özellik adı (ör: Cesur, Bilge, Gizemli)',
              hintStyle: TextStyle(color: AppColors.tertiaryColor),
              filled: true,
              fillColor: Theme.of(context).inputDecorationTheme.fillColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.senaryColor),
              ),
            ),
          ),
          const SizedBox(height: 16),

          GestureDetector(
            onTap: () {
              if (_nameCtrl.text.trim().isEmpty) return;
              widget.onAdd(PersonalityTrait(
                name: _nameCtrl.text.trim(),
                emoji: _selectedEmoji,
              ));
            },
            child: Container(
              width: double.infinity,
              height: 50,
              decoration: BoxDecoration(
                color: AppColors.senaryColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(
                child: Text(
                  'Ekle',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
