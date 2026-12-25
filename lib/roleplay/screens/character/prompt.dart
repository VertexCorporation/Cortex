part of '../character.dart';

extension _CreateCharacterScreenStatePrompt on _CreateCharacterScreenState {
  // ── Step 3: System Prompt ─────────────────────────────────────────────────

  Widget _buildStep3Prompt() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepTitle('Sistem Promptu', 'AI\'ya talimatları ver'),
          const SizedBox(height: 8),

          // Tips card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.senaryColor.withValues(alpha: 0.08),
                  AppColors.quaternaryColor.withValues(alpha: 0.05),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: AppColors.senaryColor.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: AppColors.senaryColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Center(
                          child: Text('💡', style: TextStyle(fontSize: 14))),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'İpuçları',
                      style: TextStyle(
                          color: AppColors.senaryColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...[
                  'Sen [İsim]\'sin — kim olduğunu ve rolünü açıkla',
                  'KİŞİLİK: özelliklerini maddeler halinde yaz',
                  'KONUŞMA TARZI: nasıl konuştuğunu belirt',
                  'KARAKTERİ KOR — son satırda karakteri koru',
                ].map((tip) => Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 5),
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.tertiaryColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tip,
                              style: TextStyle(
                                  color: AppColors.tertiaryColor,
                                  fontSize: 12,
                                  height: 1.3),
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Template picker
          _sectionLabel('Şablon ile Başla'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _TemplateChip(
                label: '🧙 Fantezi',
                onTap: () => _applyTemplate('fantasy'),
              ),
              _TemplateChip(
                label: '🤗 Arkadaş',
                onTap: () => _applyTemplate('friend'),
              ),
              _TemplateChip(
                label: '🏛️ Tarihi',
                onTap: () => _applyTemplate('historical'),
              ),
              _TemplateChip(
                label: '🚀 Bilim Kurgu',
                onTap: () => _applyTemplate('scifi'),
              ),
              _TemplateChip(
                label: '📚 Eğitici',
                onTap: () => _applyTemplate('educational'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // System prompt textarea
          Container(
            decoration: BoxDecoration(
              color: AppColors.secondaryColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                  child: Row(
                    children: [
                      Text(
                        'Sistem Promptu',
                        style: TextStyle(
                            color: AppColors.tertiaryColor, fontSize: 12),
                      ),
                      const Spacer(),
                      AnimatedBuilder(
                        animation: _systemPromptCtrl,
                        builder: (_, _) {
                          final remaining =
                              3000 - _systemPromptCtrl.text.length;
                          final isWarning = remaining < 200;
                          return Text(
                            '$remaining karakter',
                            style: TextStyle(
                              color: isWarning
                                  ? AppColors.premium
                                  : AppColors.tertiaryColor,
                              fontSize: 11,
                              fontWeight:
                                  isWarning ? FontWeight.w600 : FontWeight.w400,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                TextField(
                  controller: _systemPromptCtrl,
                  maxLines: 14,
                  style: TextStyle(
                      color: AppColors.primaryColor.inverted,
                      fontSize: 14,
                      height: 1.5),
                  decoration: InputDecoration(
                    hintText:
                        'Sen [isim]\'sin...\n\nKİŞİLİK:\n- ...\n\nKONUŞMA TARZI:\n- ...',
                    hintStyle: TextStyle(
                        color: AppColors.tertiaryColor.withValues(alpha: 0.5),
                        fontSize: 13),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(14),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Step 4: Preview ───────────────────────────────────────────────────────

  Widget _buildStep4Preview() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepTitle('Önizleme', 'Karakterini onaylamaya hazır mısın?'),
          const SizedBox(height: 24),

          // Preview card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _gradientColors,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: _gradientColors.last.withValues(alpha: 0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Center(
                        child: Text(_selectedEmoji,
                            style: const TextStyle(fontSize: 32)),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nameCtrl.text.isEmpty
                                ? 'Karakter Adı'
                                : _nameCtrl.text,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _taglineCtrl.text.isEmpty
                                ? 'Tagline...'
                                : _taglineCtrl.text,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_descCtrl.text.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  OverflowText(
                    text: _descCtrl.text,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                      height: 1.4,
                    ),
                    maxLines: 3,
                  ),
                ],
                if (_traits.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    children: _traits.map((t) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${t.emoji} ${t.name}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Summary
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.secondaryColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _SummaryRow(
                  label: 'Kategori',
                  value: _selectedCategory.label,
                ),
                _SummaryRow(
                  label: 'Kişilik özellikleri',
                  value: '${_traits.length} özellik',
                ),
                _SummaryRow(
                  label: 'Sistem promptu',
                  value: '${_systemPromptCtrl.text.length} karakter',
                ),
                _SummaryRow(
                  label: 'Açılış cümleleri',
                  value: '${_openers.where((o) => o.isNotEmpty).length} adet',
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Create button
          GestureDetector(
            onTap: _isCreating ? null : _createCharacter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 56,
              decoration: BoxDecoration(
                gradient: _isCreating
                    ? null
                    : LinearGradient(colors: _gradientColors),
                color: _isCreating ? AppColors.secondaryColor : null,
                borderRadius: BorderRadius.circular(16),
                boxShadow: _isCreating
                    ? null
                    : [
                        BoxShadow(
                          color: _gradientColors.last.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                        ),
                      ],
              ),
              child: Center(
                child: _isCreating
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: ActionShimmer(color: AppColors.primaryColor.inverted),
                      )
                    : Text(
                        widget.editingCharacter != null
                            ? 'Değişiklikleri Kaydet'
                            : 'Karakteri Oluştur',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
