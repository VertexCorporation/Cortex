import 'dart:convert';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

/// Only marketing copy is configurable. Never accept a price, product ID,
/// task allowance or purchase decision from this feed.
abstract final class PlanCopy {
  static final _wordStart = RegExp(r'(^|[\s(\-/])(\p{L})', unicode: true);
  static String title(String value, String language) => value.replaceAllMapped(
    _wordStart, (match) {
      final letter = match[2]!;
      final upper = (language == 'tr' || language == 'az') && letter == 'i'
          ? 'İ' : letter.toUpperCase();
      return '${match[1]}$upper';
    },
  );

  static const key = 'cortex_plan_benefits_v1';
  static final active = ValueNotifier<String>('');
  static const _local = <String, List<String>>{
    'tr': ["# kat Sohbet Hakkı", "# aktif görev", "Tüm planları karşılaştır", "Aktif görev sınırına ulaştın. Önce bir görevi tamamla.", "Seçtiğin modelle devam et."],
    'en': ["#× chat allowance", "# active tasks", "Compare all plans", "Active task limit reached. Complete a task first.", "Continue with your chosen model."],
    'de': ["#-faches Chatkontingent", "# aktive Aufgaben", "Alle Tarife vergleichen", "Aufgabenlimit erreicht. Schließe zuerst eine Aufgabe ab.", "Mit deinem Modell fortfahren."],
    'es': ["# veces más capacidad de chat", "# tareas activas", "Comparar planes", "Has alcanzado el límite. Completa una tarea primero.", "Continúa con el modelo elegido."],
    'fr': ["Quota de chat ×#", "# tâches actives", "Comparer les offres", "Limite atteinte. Terminez une tâche pour continuer.", "Continuez avec le modèle choisi."],
    'it': ["Quota chat ×#", "# attività attive", "Confronta i piani", "Limite raggiunto. Completa prima un’attività.", "Continua con il modello scelto."],
    'pt': ["Cota de chat ×#", "# tarefas ativas", "Comparar planos", "Limite atingido. Conclua uma tarefa primeiro.", "Continue com o modelo escolhido."],
    'ru': ["Лимит чата ×#", "Активные задачи — #", "Сравнить планы", "Достигнут лимит. Сначала завершите задачу.", "Продолжить с выбранной моделью."],
    'ar': ["حصة المحادثة ×#", "المهام النشطة: #", "قارن الخطط", "بلغت الحد الأقصى. أكمل مهمة أولًا.", "تابع باستخدام النموذج المحدد."],
    'zh': ["# 倍聊天额度", "# 个进行中的任务", "比较所有方案", "已达到任务上限。请先完成一个任务。", "继续使用所选模型。"],
    'ja': ["チャット上限が#倍", "実行中のタスク上限 # 件", "プランを比較", "上限に達しました。先にタスクを完了してください。", "選択したモデルで続行します。"],
    'ko': ["채팅 한도 #배", "활성 작업 #개", "모든 요금제 비교", "한도에 도달했습니다. 먼저 작업을 완료하세요.", "선택한 모델로 계속하세요."],
    'nl': ["#× chatlimiet", "# actieve taken", "Alle plannen vergelijken", "Limiet bereikt. Rond eerst een taak af.", "Ga door met je gekozen model."],
    'sv': ["#× chattutrymme", "# aktiva uppgifter", "Jämför alla planer", "Gränsen är nådd. Slutför en uppgift först.", "Fortsätt med din valda modell."],
    'no': ["#× chattegrense", "# aktive oppgaver", "Sammenlign planer", "Grensen er nådd. Fullfør en oppgave først.", "Fortsett med valgt modell."],
    'id': ["Kuota chat #×", "# tugas aktif", "Bandingkan paket", "Batas tercapai. Selesaikan tugas terlebih dahulu.", "Lanjutkan dengan model pilihanmu."],
    'hi': ["# गुना चैट सीमा", "# सक्रिय कार्य", "सभी प्लान की तुलना करें", "सीमा पूरी हुई। पहले एक कार्य पूरा करें।", "चुने गए मॉडल के साथ जारी रखें।"],
    'hu': ["#× csevegési keret", "# aktív feladat", "Csomagok összevetése", "Elérted a korlátot. Előbb fejezz be egy feladatot.", "Folytatás a választott modellel."],
    'cs': ["#× limit chatu", "Aktivní úkoly: #", "Porovnat tarify", "Dosažen limit. Nejprve dokončete úkol.", "Pokračujte se zvoleným modelem."],
    'az': ["# qat söhbət haqqı", "# aktiv tapşırıq", "Planları müqayisə et", "Limitə çatdınız. Əvvəl bir tapşırığı tamamlayın.", "Seçdiyiniz modellə davam edin."],
  };

  static List<String> local(String language) =>
      _local[language == 'nb' ? 'no' : language] ?? _local['en']!;

  static String limitMessage(String language, int limit) =>
      '${local(language)[3]} ($limit)';

  static void readActivated() {
    try {
      active.value = FirebaseRemoteConfig.instance.getString(key);
    } catch (_) {
      // Tests, offline startup and unsupported platforms can use local copy.
    }
  }

  static Future<void> refresh() async {
    try {
      await FirebaseRemoteConfig.instance.fetchAndActivate()
          .timeout(const Duration(seconds: 10));
      readActivated();
    } catch (_) {
      // Retain last activated config on transient failures.
    }
  }

  static List<String> resolve(String raw, String language, String plan,
      List<String> fallback, Map<String, String> tokens) {
    if (raw.isEmpty || raw.length > 65536) return fallback;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return fallback;
      final section = decoded[language == 'nb' ? 'no' : language];
      if (section is! Map) return fallback;
      final items = section[plan];
      if (items is! List || items.isEmpty || items.length > 16) return fallback;
      final result = <String>[];
      for (final item in items) {
        if (item is! String || item.trim().isEmpty || item.length > 96 ||
            item.contains(RegExp(r'[\x00-\x1f]'))) return fallback;
        final value = item.startsWith('@') ? tokens[item] : item.trim();
        if (value == null || result.contains(value)) return fallback;
        result.add(value);
      }
      return result;
    } on FormatException {
      return fallback;
    }
  }
}
