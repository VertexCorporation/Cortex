part of '../character.dart';

extension _CreateCharacterScreenStateIdentity on _CreateCharacterScreenState {
  // ── Step 1: Identity ──────────────────────────────────────────────────────

  Widget _buildStep1Identity() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _nameFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _stepTitle('Kimlik', 'Karakterinin temel bilgileri'),
            const SizedBox(height: 24),

            // Avatar picker
            Center(
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _pickEmoji,
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: _gradientColors),
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: _gradientColors.last.withValues(alpha: 0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(_selectedEmoji,
                            style: const TextStyle(fontSize: 46)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Avatar seç',
                    style:
                        TextStyle(color: AppColors.tertiaryColor, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Gradient picker
            _sectionLabel('Renk Teması'),
            const SizedBox(height: 10),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _CreateCharacterScreenState._presetGradients.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final grad = _CreateCharacterScreenState._presetGradients[index];
                  final isSelected = _gradientColors[0] == grad[0];
                  return GestureDetector(
                    onTap: () => _updateView(() => _gradientColors = grad),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: grad),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? Colors.white : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: isSelected
                          ? const VertexIcon(Icons.check_rounded,
                              color: Colors.white, size: CortexDesign.icon)
                          : null,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),

            // Name
            _buildTextField(
              controller: _nameCtrl,
              label: 'İsim *',
              hint: 'Karakterinin adı',
              maxLength: 30,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'İsim boş olamaz' : null,
            ),
            const SizedBox(height: 16),

            // Tagline
            _buildTextField(
              controller: _taglineCtrl,
              label: 'Tagline',
              hint: 'Kısa bir açıklama (ör: Kadim Büyü Ustası)',
              maxLength: 60,
            ),
            const SizedBox(height: 16),

            // Description
            _buildTextField(
              controller: _descCtrl,
              label: 'Açıklama',
              hint: 'Kullanıcıların gördüğü detaylı açıklama...',
              maxLines: 3,
              maxLength: 300,
            ),
            const SizedBox(height: 16),

            // Category
            _sectionLabel('Kategori'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CharacterCategory.values.map((cat) {
                final isSelected = _selectedCategory == cat;
                return GestureDetector(
                  onTap: () => _updateView(() => _selectedCategory = cat),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? cat.accentColor.withValues(alpha: 0.15)
                          : AppColors.secondaryColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? cat.accentColor : AppColors.border,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Text(
                      cat.label,
                      style: TextStyle(
                        color: isSelected
                            ? cat.accentColor
                            : AppColors.tertiaryColor,
                        fontSize: 13,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  // ── Step 2: Personality ───────────────────────────────────────────────────

  Widget _buildStep2Personality() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepTitle('Kişilik', 'Karakterini derinleştir'),
          const SizedBox(height: 24),

          // Traits
          _sectionLabel('Kişilik Özellikleri (max 6)'),
          const SizedBox(height: 10),
          if (_traits.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _traits.map((t) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.senaryColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppColors.senaryColor.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(t.emoji, style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 6),
                      Text(t.name,
                          style: TextStyle(
                              color: AppColors.primaryColor.inverted,
                              fontSize: 13,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => _updateView(() => _traits.remove(t)),
                        child: VertexIcon(Icons.close_rounded,
                            size: CortexDesign.icon,
                            color: AppColors.tertiaryColor),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
          if (_traits.length < 6)
            GestureDetector(
              onTap: _addTrait,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.secondaryColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppColors.border, style: BorderStyle.solid),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VertexIcon(Icons.add_rounded,
                        color: AppColors.senaryColor, size: CortexDesign.icon),
                    const SizedBox(width: 6),
                    Text(
                      'Özellik Ekle',
                      style: TextStyle(
                          color: AppColors.senaryColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),

          // Background story
          _buildTextField(
            controller: _backgroundCtrl,
            label: 'Arka Plan Hikayesi',
            hint: 'Karakterinin geçmişi, nereden geldiği, önemli olaylar...',
            maxLines: 4,
            maxLength: 500,
          ),
          const SizedBox(height: 16),

          // World context
          _buildTextField(
            controller: _worldCtrl,
            label: 'Dünya / Evren',
            hint: 'Karakterinin yaşadığı evren, dönem, lokasyon...',
            maxLines: 3,
            maxLength: 300,
          ),
          const SizedBox(height: 16),

          // Openers
          _sectionLabel('Açılış Cümleleri'),
          Text(
            'Karakterin kullanıcıya söyleyebileceği ilk cümleler',
            style: TextStyle(color: AppColors.tertiaryColor, fontSize: 12),
          ),
          const SizedBox(height: 10),
          ..._openers.asMap().entries.map((entry) {
            final index = entry.key;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: _buildTextField(
                      hint:
                          'Merhaba, ben ${_nameCtrl.text.isNotEmpty ? _nameCtrl.text : "karakter"}...',
                      maxLines: 2,
                      initialValue: _openers[index],
                      onChanged: (v) => _openers[index] = v,
                    ),
                  ),
                  if (_openers.length > 1) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _updateView(() => _openers.removeAt(index)),
                      child: VertexIcon(
                          size: CortexDesign.icon,
                          Icons.close_rounded,
                          color: AppColors.tertiaryColor),
                    ),
                  ],
                ],
              ),
            );
          }),
          if (_openers.length < 3)
            TextButton.icon(
              onPressed: () => _updateView(() => _openers.add('')),
              icon: VertexIcon(
                  size: CortexDesign.icon,
                  Icons.add_rounded,
                  color: AppColors.senaryColor),
              label:
                  Text('Ekle', style: TextStyle(color: AppColors.senaryColor)),
            ),
        ],
      ),
    );
  }
}
