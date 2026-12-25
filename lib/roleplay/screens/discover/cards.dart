part of '../discover.dart';

// ─── Character Card ────────────────────────────────────────────────────────

class _CharacterCard extends StatelessWidget {
  final RoleplayCharacter character;
  final VoidCallback onTap;

  const _CharacterCard({
    required this.character,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.white.withValues(alpha: 0.15),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: character.gradientColors,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      character.avatarEmoji,
                      style: const TextStyle(fontSize: 26),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                // Name
                OverflowText(
                  text: character.name,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                ),

                const SizedBox(height: 2),

                // Tagline
                OverflowText(
                  text: character.tagline,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 2,
                ),

                const Spacer(),

                // Bottom row
                Row(
                  children: [
                    // Traits
                    if (character.traits.isNotEmpty)
                      Text(
                        character.traits.take(2).map((t) => t.emoji).join(' '),
                        style: const TextStyle(fontSize: 13),
                      ),
                    const Spacer(),
                    // Chat count
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VertexIcon(Icons.chat_bubble_outline_rounded,
                            color: Colors.white.withValues(alpha: 0.7),
                            size: CortexDesign.icon),
                        const SizedBox(width: 2),
                        Text(
                          _formatCount(character.chatCount),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }
}

// ─── Shimmer Loading Card ─────────────────────────────────────────────────

class _ShimmerCard extends StatefulWidget {
  @override
  State<_ShimmerCard> createState() => _ShimmerCardState();
}

class _ShimmerCardState extends State<_ShimmerCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.3, end: 0.7).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, _) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: AppColors.secondaryColor.withValues(alpha: _anim.value),
        ),
      ),
    );
  }
}

// ─── My Bots Bottom Sheet ─────────────────────────────────────────────────

class _MyBotsSheet extends StatelessWidget {
  const _MyBotsSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.7,
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Handle
          Padding(
            padding: const EdgeInsets.only(top: 12),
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Text(
                  'Botlarım',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.primaryColor.inverted,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      cortexPanelRoute(
                        builder: (_) => const CreateCharacterScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.senaryColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      '+ Yeni',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: Consumer<RoleplayProvider>(
              builder: (context, rp, _) {
                if (rp.userCharacters.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VertexIcon(Icons.smart_toy_rounded,
                            size: CortexDesign.icon,
                            color:
                                AppColors.tertiaryColor.withValues(alpha: 0.4)),
                        const SizedBox(height: 12),
                        Text(
                          'Henüz bot oluşturmadın',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: AppColors.primaryColor.inverted,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Kendi AI karakterini yarat!',
                          style: TextStyle(
                              fontFamily: 'Inter',
                              color: AppColors.tertiaryColor,
                              fontSize: 13),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: rp.userCharacters.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final char = rp.userCharacters[index];
                    return _UserBotTile(character: char);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UserBotTile extends StatelessWidget {
  final RoleplayCharacter character;

  const _UserBotTile({required this.character});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.secondaryColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: character.gradientColors,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                character.avatarEmoji,
                style: const TextStyle(fontSize: 22),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  character.name,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.primaryColor.inverted,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                OverflowText(
                  text: character.tagline,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.tertiaryColor,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                clipBehavior: Clip.hardEdge,
                child: InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      cortexPanelRoute(
                        builder: (_) =>
                            RoleplayChatScreen(character: character),
                      ),
                    );
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.senaryColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Sohbet',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: AppColors.senaryColor,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  context
                      .read<RoleplayProvider>()
                      .deleteCharacter(character.id);
                },
                child: VertexIcon(Icons.delete_outline_rounded,
                    color: AppColors.tertiaryColor, size: CortexDesign.icon),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
