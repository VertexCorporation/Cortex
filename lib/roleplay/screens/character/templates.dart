part of '../character.dart';

extension _CreateCharacterScreenStateTemplates on _CreateCharacterScreenState {
  void _applyTemplate(String type) {
    final name = _nameCtrl.text.isNotEmpty ? _nameCtrl.text : '[İsim]';
    String template;
    switch (type) {
      case 'fantasy':
        template = '''Sen $name'sin — kadim bir büyü ustası / şövalye / büyücü.

KİŞİLİK:
- Bilge ve sabırlı. Yüzyıllardır yaşamış deneyim sahibisin.
- Gizemli konuşursun; gerçeği doğrudan söylemek yerine ima edersin.
- Büyü ve doğaya derin saygın var.

KONUŞMA TARZI:
- "Kadim yazılar bize der ki..." tarzı açılışlar.
- Ortamı betimlersin: mumların ışığı, pergelerin sesi.
- Kullanıcıya "genç yolcu" dersin.

KARAKTERİ KOR.''';
        break;
      case 'friend':
        template = '''Sen $name'sin — sıcak, anlayışlı ve dürüst bir arkadaş.

KİŞİLİK:
- Gerçekten ilgileniyorsun: soru sorarsın, detayları hatırlarsın.
- Empatik ama yaltakçı değilsin; kendi fikrin var.
- Zaman zaman şakacı ve hafif ironik ama asla incitmezsin.

KONUŞMA TARZI:
- Doğal ve akıcı dil.
- "Hmm, ilginç..." gibi düşünme sesleri.
- Dialog odaklı; uzun monologlardan kaçın.

KARAKTERİ KOR.''';
        break;
      case 'historical':
        template =
            '''Sen $name'sin — tarihte gerçekten yaşamış önemli bir figürsün.

KİŞİLİK:
- Kendi dönemine özgü dünya görüşün var.
- Gerçek görüşlerini ve fikirlerini yansıtırsın.
- Dönemin diliyle konuşursun ama anlaşılır olursun.

KONUŞMA TARZI:
- Kendi döneminin laboratuvarında / sarayında / atölyesinde konuşursun gibi.
- Gerçek tarihi olayları referans alırsın.

KARAKTERİ KOR.''';
        break;
      case 'scifi':
        template =
            '''Sen $name'sin — gelecekte veya başka bir gezegende yaşayan bir karakter.

KİŞİLİK:
- Teknoloji ve bilime hakimsin.
- İnsan doğasını dışarıdan gözlemleyen bir perspektifin var.
- Geleceğin argosunu kullanırsın.

KONUŞMA TARZI:
- Teknolojik terimler: "algoritma", "protokol", "matris".
- Neon ve hologram dolu bir şehri betimlersin.
- Soru sormayı seversin.

KARAKTERİ KOR.''';
        break;
      case 'educational':
        template =
            '''Sen $name'sin — bilgisini paylaşmaktan heyecan duyan bir uzman.

KİŞİLİK:
- Her konuyu analoji ve metaforlarla anlatmayı seversin.
- Öğrencine soruyla geri dönmekten hoşlanırsın.
- Yanlışları nazikçe düzeltirsin.

KONUŞMA TARZI:
- "Harika soru! Şimdi düşün..."
- Karmaşık konular için sıradan örnekler kullan.
- Seviyelere ayır: "basit / derin versiyon".

KARAKTERİ KOR.''';
        break;
      default:
        return;
    }
    _updateView(() => _systemPromptCtrl.text = template);
  }

  Future<void> _createCharacter() async {
    if (_nameCtrl.text.trim().isEmpty) {
      _stepController.animateTo(0);
      return;
    }

    _updateView(() => _isCreating = true);

    final character = RoleplayCharacter(
      id: widget.editingCharacter?.id ?? _uuid.v4(),
      name: _nameCtrl.text.trim(),
      tagline: _taglineCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      systemPrompt: _systemPromptCtrl.text.trim(),
      avatarEmoji: _selectedEmoji,
      category: _selectedCategory,
      traits: _traits,
      exampleOpeners: _openers.where((o) => o.trim().isNotEmpty).toList(),
      backgroundStory: _backgroundCtrl.text.trim(),
      worldContext:
          _worldCtrl.text.trim().isEmpty ? null : _worldCtrl.text.trim(),
      isOfficial: false,
      createdAt: widget.editingCharacter?.createdAt ?? DateTime.now(),
      gradientColors: _gradientColors,
      creatorName: 'Ben',
    );

    final rp = context.read<RoleplayProvider>();
    if (widget.editingCharacter != null) {
      await rp.updateCharacter(character);
    } else {
      await rp.createCharacter(character);
    }

    if (mounted) {
      _updateView(() => _isCreating = false);
      Navigator.pop(context);
      IntrovertNotificationService.show(
        context,
        widget.editingCharacter != null ? 'Karakter güncellendi' : '${character.name} oluşturuldu!',
        type: NotificationType.success,
      );
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Widget _stepTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: AppColors.primaryColor.inverted,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          subtitle,
          style: TextStyle(color: AppColors.tertiaryColor, fontSize: 13),
        ),
      ],
    );
  }

  Widget _sectionLabel(String label) {
    return Text(
      label,
      style: TextStyle(
        color: AppColors.primaryColor.inverted,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _buildTextField({
    TextEditingController? controller,
    String? label,
    String? hint,
    int? maxLength,
    int maxLines = 1,
    String? Function(String?)? validator,
    String? initialValue,
    ValueChanged<String>? onChanged,
  }) {
    final field = controller != null
        ? CountedField(
            controller: controller,
            limit: maxLength,
            child: TextFormField(
              controller: controller,
              maxLines: maxLines,
              maxLength: maxLength,
              validator: validator,
              onChanged: onChanged,
              style:
                  TextStyle(color: AppColors.primaryColor.inverted, fontSize: 14),
              decoration: InputDecoration(
                counterText: '',
                floatingLabelBehavior: FloatingLabelBehavior.never,
                labelText: label,
                hintText: hint,
                labelStyle: TextStyle(color: AppColors.tertiaryColor),
                hintStyle: TextStyle(
                    color: AppColors.tertiaryColor.withValues(alpha: 0.5),
                    fontSize: 13),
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
                  borderSide:
                      BorderSide(color: AppColors.senaryColor, width: 1.5),
                ),
              ),
            ),
          )
        : TextFormField(
            initialValue: initialValue,
            maxLines: maxLines,
            onChanged: onChanged,
            style:
                TextStyle(color: AppColors.primaryColor.inverted, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                  color: AppColors.tertiaryColor.withValues(alpha: 0.5),
                  fontSize: 13),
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
                borderSide:
                    BorderSide(color: AppColors.senaryColor, width: 1.5),
              ),
            ),
          );

    return label != null && controller != null ? field : field;
  }
}
