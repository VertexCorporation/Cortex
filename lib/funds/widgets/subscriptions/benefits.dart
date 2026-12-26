part of '../subscriptions.dart';

extension _SubscriptionContentWidgetStateBenefits on _SubscriptionContentWidgetState {
  String _integrationBenefit(BuildContext context, String planType) {
    final language = Localizations.localeOf(context).languageCode;
    const copy = <String, Map<String, List<String>>>{
      'en': {'plans': ['Plugin usage', 'More plugin usage', 'Advanced plugin usage', 'Unlimited plugin usage']},
      'tr': {'plans': ['Eklenti kullanımı', 'Daha fazla eklenti kullanımı', 'Gelişmiş eklenti kullanımı', 'Sınırsız eklenti kullanımı']},
      'de': {'plans': ['Plugin-Nutzung', 'Mehr Plugin-Nutzung', 'Erweiterte Plugin-Nutzung', 'Unbegrenzte Plugin-Nutzung']},
      'es': {'plans': ['Uso de complementos', 'Más uso de complementos', 'Uso avanzado de complementos', 'Uso ilimitado de complementos']},
      'fr': {'plans': ['Utilisation des extensions', 'Plus d’utilisation des extensions', 'Utilisation avancée des extensions', 'Utilisation illimitée des extensions']},
      'it': {'plans': ['Uso dei plugin', 'Più utilizzo dei plugin', 'Uso avanzato dei plugin', 'Uso illimitato dei plugin']},
      'pt': {'plans': ['Uso de plugins', 'Mais uso de plugins', 'Uso avançado de plugins', 'Uso ilimitado de plugins']},
      'ru': {'plans': ['Использование плагинов', 'Больше использования плагинов', 'Расширенное использование плагинов', 'Безлимитное использование плагинов']},
      'ar': {'plans': ['استخدام الإضافات', 'استخدام أكبر للإضافات', 'استخدام متقدم للإضافات', 'استخدام غير محدود للإضافات']},
      'zh': {'plans': ['插件使用', '更多插件使用', '高级插件使用', '无限插件使用']},
      'ja': {'plans': ['プラグイン利用', 'より多くのプラグイン利用', '高度なプラグイン利用', '無制限のプラグイン利用']},
      'ko': {'plans': ['플러그인 사용', '더 많은 플러그인 사용', '고급 플러그인 사용', '무제한 플러그인 사용']},
      'nl': {'plans': ['Plug-ingebruik', 'Meer plug-ingebruik', 'Geavanceerd plug-ingebruik', 'Onbeperkt plug-ingebruik']},
      'sv': {'plans': ['Tilläggsanvändning', 'Mer tilläggsanvändning', 'Avancerad tilläggsanvändning', 'Obegränsad tilläggsanvändning']},
      'no': {'plans': ['Bruk av programtillegg', 'Mer bruk av programtillegg', 'Avansert bruk av programtillegg', 'Ubegrenset bruk av programtillegg']},
      'id': {'plans': ['Penggunaan plugin', 'Lebih banyak penggunaan plugin', 'Penggunaan plugin lanjutan', 'Penggunaan plugin tanpa batas']},
      'hi': {'plans': ['प्लगइन उपयोग', 'अधिक प्लगइन उपयोग', 'उन्नत प्लगइन उपयोग', 'असीमित प्लगइन उपयोग']},
      'hu': {'plans': ['Bővítményhasználat', 'Több bővítményhasználat', 'Fejlett bővítményhasználat', 'Korlátlan bővítményhasználat']},
      'cs': {'plans': ['Používání doplňků', 'Více používání doplňků', 'Pokročilé používání doplňků', 'Neomezené používání doplňků']},
      'az': {'plans': ['Əlavə istifadəsi', 'Daha çox əlavə istifadəsi', 'Təkmil əlavə istifadəsi', 'Limitsiz əlavə istifadəsi']},
    };
    final plans = copy[language]?['plans'] ?? copy['en']!['plans']!;
    final index = switch (planType) {
      'plus' => 1,
      'pro' => 2,
      'ultra' => 3,
      _ => 0,
    };
    return plans[index];
  }

  Widget _buildBenefitsList(
    BuildContext context,
    AppLocalizations localizations,
    String planType,
  ) {
    final screenWidth = MediaQuery.of(context).size.width.clamp(0.0, 500.0);
    final double horizontalPadding = screenWidth * 0.06;
    final pluginBenefit = _integrationBenefit(context, planType);

    // Benefits that should be highlighted when special offer is active
    final highlightedBenefits = {
      localizations.benefit7, // More Usage Limits
      localizations.benefit10, // More Attachments
    };

    List<String> benefits = [];
    if (planType == 'plus') {
      benefits = [
        localizations.benefit1,
        localizations.benefit3,
        localizations.benefit5,
        localizations.benefit4,
        localizations.benefit7,
        pluginBenefit,
        localizations.benefit9,
        localizations.benefit10,
        localizations.benefit11,
        localizations.benefitPremiumModels,
        localizations.benefitMoreVoiceChat,
      ];
    } else if (planType == 'pro') {
      benefits = [
        localizations.oldBenefits,
        pluginBenefit,
        localizations.benefit5,
        localizations.benefit1,
        localizations.benefit10,
        localizations.benefit11,
        localizations.benefit7,
        localizations.benefitPremiumModels,
        localizations.benefitMoreVoiceChat,
      ];
    } else if (planType == 'ultra') {
      benefits = [
        localizations.oldBenefits,
        pluginBenefit,
        localizations.benefitVideoGeneration,
        localizations.benefit8,
        localizations.benefit1,
        localizations.benefit5,
        localizations.benefit10,
        localizations.benefit11,
        localizations.benefit7,
        localizations.benefitPremiumModels,
        localizations.benefitMoreVoiceChat,
      ];
    }

    final language = Localizations.localeOf(context).languageCode;
    final copy = PlanCopy.local(language);
    final factor = switch (planType) {
      'plus' => const {'en','zh','ja','ko','hi'}.contains(language) ? '2.5' : '2,5',
      'pro' => '5',
      _ => '25',
    };
    final limit = activeTaskLimit(SubscriptionTier.fromValue(planType));
    final allowance = copy[0].replaceFirst('#', factor);
    final tasks = copy[1].replaceFirst('#', '$limit');
    benefits = PlanCopy.resolve(PlanCopy.active.value, language, planType, [
      allowance, tasks, localizations.benefitPremiumModels, pluginBenefit,
      ...benefits.where((b) => b != localizations.benefit1 &&
          b != localizations.benefit7 && b != localizations.benefitPremiumModels &&
          b != pluginBenefit),
    ], {
      '@plugins': pluginBenefit,
      '@models': localizations.benefitPremiumModels,
      '@voice': localizations.benefitMoreVoiceChat,
      '@attachments': localizations.benefit10,
      '@video': localizations.benefitVideoGeneration,
    });
    if (widget.compact) benefits = benefits.take(4).toList();
    final bool shouldAnimate = widget.animateBenefits;

    if (shouldAnimate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onBenefitsAnimated();
      });
    }

    return Wrap(
      alignment: WrapAlignment.center,
      runAlignment: WrapAlignment.center,
      spacing: screenWidth * 0.012,
      runSpacing: screenWidth * 0.057,
      children: benefits.asMap().entries.map((entry) {
        final int index = entry.key;
        final String benefit = entry.value;

        // Check if this benefit should be highlighted
        final bool isHighlighted =
            widget.isSpecialOfferActive &&
            (highlightedBenefits.contains(benefit) || benefit == allowance);
        final Color benefitColor = isHighlighted
            ? AppColors.premium
            : AppColors.primaryColor.inverted;

        final benefitContent = SizedBox(
          width:
              (screenWidth - (horizontalPadding * 2) - (screenWidth * 0.02)) /
              2,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SvgPicture.asset(
                'assets/icons/checkmark.svg',
                width: CortexDesign.icon,
                height: CortexDesign.icon,
                colorFilter: ColorFilter.mode(benefitColor, BlendMode.srcIn),
              ),
              SizedBox(width: screenWidth * 0.03),
              Expanded(
                child: Text(
                  PlanCopy.title(benefit, language),
                  style: TextStyle(
                    fontSize: screenWidth * 0.034,
                    fontWeight: isHighlighted
                        ? FontWeight.w600
                        : FontWeight.normal,
                    color: benefitColor,
                  ),
                ),
              ),
            ],
          ),
        );

        return _FadingBenefitItem(
          animate: shouldAnimate,
          delay: Duration(milliseconds: 200 + (index * 120)),
          child: benefitContent,
        );
      }).toList(),
    );
  }
}
