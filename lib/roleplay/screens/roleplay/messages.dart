part of '../roleplay.dart';

extension _RoleplayChatScreenStateMessages on _RoleplayChatScreenState {
  Widget _buildMessageArea(RoleplayCharacter char) {
    return Consumer<RoleplayProvider>(
      builder: (context, rp, _) {
        final session = rp.activeSession;
        if (session == null) return const SizedBox();

        final messages = session.messages;

        if (messages.isEmpty && _showOpeners) {
          return _buildWelcomeView(char);
        }

        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final msg = messages[index];
            return _buildMessageBubble(msg, char);
          },
        );
      },
    );
  }

  Widget _buildWelcomeView(RoleplayCharacter char) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 20),

          // Avatar
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: char.gradientColors),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: char.gradientColors.last.withValues(alpha: 0.4),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Center(
              child:
                  Text(char.avatarEmoji, style: const TextStyle(fontSize: 46)),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            char.name,
            style: TextStyle(
              color: AppColors.primaryColor.inverted,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            char.tagline,
            style: TextStyle(color: AppColors.tertiaryColor, fontSize: 14),
          ),
          const SizedBox(height: 24),

          // Description card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.secondaryColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              char.description,
              style: TextStyle(
                color: AppColors.tertiaryColor,
                fontSize: 14,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),

          // Opener suggestions
          if (char.exampleOpeners.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Sohbete başla:',
                style: TextStyle(
                  color: AppColors.primaryColor.inverted,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 10),
            ...char.exampleOpeners.take(3).map(
                  (opener) => GestureDetector(
                    onTap: () => _sendOpener(opener),
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Text(char.avatarEmoji,
                              style: const TextStyle(fontSize: 16)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              opener,
                              style: TextStyle(
                                color: AppColors.tertiaryColor,
                                fontSize: 13,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                          VertexIcon(Icons.send_rounded,
                              color: AppColors.senaryColor,
                              size: CortexDesign.icon),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _buildMessageBubble(RoleplayMessage msg, RoleplayCharacter char) {
    final isUser = msg.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            // Character avatar
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.only(right: 8, bottom: 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: char.gradientColors),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(char.avatarEmoji,
                    style: const TextStyle(fontSize: 16)),
              ),
            ),
          ],

          // Bubble
          Flexible(
            child: GestureDetector(
              onLongPress: () => _copyMessage(msg.text),
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.72,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  gradient: isUser
                      ? LinearGradient(colors: char.gradientColors)
                      : null,
                  color: isUser ? null : AppColors.secondaryColor,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isUser ? 18 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 18),
                  ),
                  border: isUser ? null : Border.all(color: AppColors.border),
                ),
                child: msg.isLoading
                    ? _buildLoadingDots()
                    : SelectableText(
                        msg.text,
                        style: TextStyle(
                          color: isUser
                              ? Colors.white
                              : AppColors.primaryColor.inverted,
                          fontSize: 15,
                          height: 1.4,
                        ),
                      ),
              ),
            ),
          ),

          if (isUser) const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildLoadingDots() {
    return _TypingDots();
  }
}
