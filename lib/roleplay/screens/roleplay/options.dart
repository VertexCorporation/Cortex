part of '../roleplay.dart';

// ─── Typing dots animation ────────────────────────────────────────────────

class _TypingDots extends StatefulWidget {
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final delay = i / 3;
            final value = ((_ctrl.value - delay) % 1.0);
            final opacity = value < 0.5 ? value * 2 : (1 - value) * 2;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.tertiaryColor
                    .withValues(alpha: opacity.clamp(0.2, 1.0)),
              ),
            );
          }),
        );
      },
    );
  }
}

// ─── Options Sheet ─────────────────────────────────────────────────────────

class _OptionsSheet extends StatelessWidget {
  final RoleplayCharacter character;
  final VoidCallback onClearChat;
  final VoidCallback onViewProfile;

  const _OptionsSheet({
    required this.character,
    required this.onClearChat,
    required this.onViewProfile,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: character.gradientColors),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(character.avatarEmoji,
                        style: const TextStyle(fontSize: 22)),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(character.name,
                        style: TextStyle(
                            color: AppColors.primaryColor.inverted,
                            fontWeight: FontWeight.w700,
                            fontSize: 16)),
                    Text(character.tagline,
                        style: TextStyle(
                            color: AppColors.tertiaryColor, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          Divider(color: AppColors.border, height: 1),
          _OptionTile(
            icon: Icons.person_outline_rounded,
            label: 'Profili Görüntüle',
            onTap: onViewProfile,
          ),
          _OptionTile(
            icon: Icons.delete_sweep_outlined,
            label: 'Sohbeti Temizle',
            color: Colors.red,
            onTap: onClearChat,
          ),
          SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _OptionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.primaryColor.inverted;
    return ListTile(
      leading: VertexIcon(size: CortexDesign.icon, icon, color: c),
      title:
          Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w600)),
      onTap: onTap,
    );
  }
}

// ─── Mood Selector ─────────────────────────────────────────────────────────

class _MoodSelector extends StatelessWidget {
  final ValueChanged<String> onMoodSelected;

  const _MoodSelector({required this.onMoodSelected});

  static const _moods = [
    ('😊', 'Mutlu'),
    ('😢', 'Üzgün'),
    ('😠', 'Sinirli'),
    ('😍', 'Aşık'),
    ('😱', 'Şaşkın'),
    ('🤔', 'Düşünceli'),
    ('😂', 'Komik'),
    ('😰', 'Gergin'),
    ('🥰', 'Sevgi'),
    ('😎', 'Havalı'),
    ('🤗', 'Sıcak'),
    ('😴', 'Yorgun'),
  ];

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
            'Ruh hali ekle',
            style: TextStyle(
              color: AppColors.primaryColor.inverted,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 6,
              childAspectRatio: 1,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: _moods.length,
            itemBuilder: (context, index) {
              final mood = _moods[index];
              return GestureDetector(
                onTap: () => onMoodSelected(mood.$1),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.secondaryColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(mood.$1, style: const TextStyle(fontSize: 22)),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
