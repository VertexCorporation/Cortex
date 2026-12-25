part of '../view.dart';

extension _ChatEmptyStateStateGreetings on _ChatEmptyStateState {
  String _getSubtitleText(BuildContext context) {
    final int hour = DateTime.now().hour;
    final locale = Localizations.localeOf(context);
    final String lang = locale.languageCode;
    final bool isMorning = hour >= 5 && hour < 12;
    final bool isAfternoon = hour >= 12 && hour < 17;
    final bool isEvening = hour >= 17 && hour < 22;
    final i = _subtitleIndex;

    String from(List<String> pool) => pool[i % pool.length];

    switch (lang) {
      case 'tr':
        if (isMorning) {
          return from([
            'Bugün harika şeyler yapmaya hazır mısın? ☕',
            'Yeni bir gün, yeni bir başlangıç! Nasıl yardımcı olabilirim? 🌅',
            'Güne harika başlamak için ne yapabilirim? ✨',
            'Kahven hazır, ben de buradayım. Nereden başlayalım? ☕',
            'Bugün seni neler bekliyor? Hadi plan yapalım! 📋',
            'Sabah sabah aklında ne var? Anlat bakalım! 🌞',
            'Günaydın! Bugünün verimli geçmesi için ne yapabilirim? ⚡',
            'Uyandın mı? Harika! Nerelerdeyiz bugün? 🚀',
            'Bugün birlikte neler başaracağız? Haydi! 💪',
          ]);
        } else if (isAfternoon) {
          return from([
            'Günün nasıl geçiyor? Yardımcı olabilirim. 🚀',
            'Öğlen oldu bile! Bugün neler yaptın? ⏰',
            'Mola zamanı! Sana kahve söylesem mi? ☕',
            'Gün ortasında enerjini tazelemek için ne yapabilirim? ⚡',
            'Öğle arasında aklında bir şey var mı? 🍝',
            'Günün koşturmacası nasıl? Biraz yardım ister misin? 🏃',
            'Şu ana kadar neler yaptın, neler kaldı? Hadi planlayalım! 📊',
            'Merhaba! Öğleden sonran nasıl geçiyor? 😊',
            'Yarım gün bitti, kalan yarıda neler yapacağız? 🎯',
          ]);
        } else if (isEvening) {
          return from([
            'Bugünü nasıl tamamladık? Planlarımız neler? 🌟',
            'Akşam oldu, günün yorgunluğunu atmak ister misin? 🌆',
            'Bugün neler yaptın, neler öğrendin? Anlat bakalım! 📖',
            'Akşam keyfi için ne yapalım? Film, müzik, sohbet? 🎬',
            'Gün batarken aklında kalanlar neler? 🌅',
            'Akşam akşam kafanı dağıtmak ister misin? Sohbet edelim! 🌙',
            'Bugünün en iyi anısı neydi? Hadi paylaş! ✨',
            'Yemeğini yedin mi? Afiyet olsun! 🍽️',
            'Akşam planın var mı yoksa birlikte bir şeyler mi yapsak? 🎯',
          ]);
        } else {
          return from([
            'Uykudan önce son bir soru? 🥱',
            'Gecenin sessizliğinde ne düşünüyorsun? 🌙',
            'Yatmadan önce kafanı kurcalayan bir şey var mı? 🌌',
            'Uykun geldiyse son bir şey sormak ister misin? 😴',
            'Rüyalarında ne görmek istersin? Tatlı rüyalar! 🌠',
            'Gece gece aklında ne var? Anlat, sonra uykuya dal! ✨',
            'Günü değerlendirmek ister misin? Nasıl geçti bugün? 📝',
            'Yarın için bir planın var mı? Hazırlık yapalım! 📋',
            'Birazdan uyuyacaksın, son bir şey sorsana? 🛌',
            'Yastığa başını koymadan önce anlatmak istediğin bir şey? 🌜',
          ]);
        }
      case 'az':
        if (isMorning) {
          return from([
            'Bu gün gözəl işlər görməyə hazırsınız? ☕',
            'Yeni bir gün başlayır! Sizə necə kömək edə bilərəm? 🌅',
            'Sabahınız xeyir! Bu gün nə planlayırsınız? ✨',
            'Günə enerjili başlamaq üçün nə edək? 🚀',
          ]);
        } else if (isAfternoon) {
          return from([
            'Gününüz necə keçir? Kömək edə bilərəm. 🚀',
            'Gün ortasıdır, enerjiniz necə? ☕',
            'Nahar fasiləsi verək? 🍝',
          ]);
        } else if (isEvening) {
          return from([
            'Günü necə tamamladıq? 🌟',
            'Axşamınız xeyir! Bu gün nələr etdiniz? 🌆',
            'Günün yekununu birlikdə edək! 📝',
          ]);
        } else {
          return from([
            'Yatmazdan əvvəl son bir sual? 🥱',
            'Gecəniz xeyirə! Rüyalarınız gözəl olsun. 🌙',
            'Yatmazdan qabaq nə düşünürsünüz? 🌌',
            'Son bir şey sorun, sonra yatın! 😴',
          ]);
        }
      case 'de':
        if (isMorning) {
          return from([
            'Bereit, heute Großes zu tun? ☕',
            'Guten Morgen! Wie kann ich dir helfen? 🌅',
            'Ein neuer Tag voller Möglichkeiten! Wo fangen wir an? ✨',
            'Dein Kaffee wartet, ich auch! Was heute los? ☕',
            'Heute wird großartig! Was hast du vor? 🚀',
          ]);
        } else if (isAfternoon) {
          return from([
            'Wie läuft dein Tag? Kann ich helfen? 🚀',
            'Schon Mittag! Wie war dein Morgen? ⏰',
            'Zeit für eine Pause? Kaffee? ☕',
            'Wie ist der Tag bisher gelaufen? 📊',
          ]);
        } else if (isEvening) {
          return from([
            'Wie war dein Tag? Was steht an? 🌟',
            'Feierabend! Wie war\'s heute? 🌆',
            'Abendplanung: Was machen wir heute? 🎬',
            'Zeit zum Entspannen. Erzähl mir von deinem Tag! ✨',
          ]);
        } else {
          return from([
            'Eine letzte Frage vor dem Schlafen? 🥱',
            'Bevor du ins Bett gehst, noch etwas? 🌙',
            'Was beschäftigt dich heute Nacht? 🌌',
            'Träum was Schönes! Noch eine letzte Frage? 😴',
            'Schlaf gut! Noch irgendwas? 🌠',
          ]);
        }
      case 'es':
        if (isMorning) {
          return from([
            '¿Listo para hacer grandes cosas hoy? ☕',
            '¡Buenos días! ¿Cómo puedo ayudarte hoy? 🌅',
            'Un nuevo día, una nueva oportunidad. ¿Por dónde empezamos? ✨',
            '¡Arriba! ¿Qué tenemos hoy en la agenda? 📋',
            '¿Café y charla? ¡Dime todo! ☕',
          ]);
        } else if (isAfternoon) {
          return from([
            '¿Cómo va tu día? Puedo ayudarte. 🚀',
            '¡Ya es mediodía! ¿Cómo va todo? ⏰',
            '¿Hora de comer? ¡Aprovecha y cuéntame! 🍝',
          ]);
        } else if (isEvening) {
          return from([
            '¿Cómo terminamos el día hoy? 🌟',
            '¡Buenas tardes! ¿Qué tal te fue hoy? 🌆',
            'Hora de relajarse. ¿Vemos algo o charlamos? 🎬',
          ]);
        } else {
          return from([
            '¿Una última pregunta antes de dormir? 🥱',
            'Antes de dormir, ¿algo en mente? 🌙',
            '¿En qué piensas esta noche? 🌌',
            '¡Dulces sueños! ¿Una última cosa? 😴',
          ]);
        }
      case 'fr':
        if (isMorning) {
          return from([
            'Prêt à accomplir de belles choses aujourd\'hui ? ☕',
            'Bonjour ! Comment puis-je t\'aider aujourd\'hui ? 🌅',
            'Nouveau jour, nouvelle aventure ! On commence par quoi ? ✨',
            'Café ? Je suis là. Raconte-moi tout ! ☕',
            'Bien dormi ? Prêt pour une journée productive ? 🚀',
          ]);
        } else if (isAfternoon) {
          return from([
            'Comment se passe votre journée ? Je peux aider. 🚀',
            'Déjà midi ! Comment s\'est passée ta matinée ? ⏰',
            'Pause déjeuner ? Bon appétit ! 🍝',
            'Comment avance la journée ? 📊',
          ]);
        } else if (isEvening) {
          return from([
            'Comment s\'est passée votre journée ? 🌟',
            'Bonsoir ! Une bonne journée ? 🌆',
            'Soirée détente. On regarde un film ou on discute ? 🎬',
            'Raconte-moi ta journée ! ✨',
          ]);
        } else {
          return from([
            'Une dernière question avant de dormir ? 🥱',
            'Avant de te coucher, quelque chose en tête ? 🌙',
            'À quoi penses-tu cette nuit ? 🌌',
            'Fais de beaux rêves ! Une dernière chose ? 😴',
            'Bonne nuit ! Un dernier mot ? 🌠',
          ]);
        }
      default:
        if (isMorning) {
          return from([
            'Ready to do great things today? ☕',
            'Good morning! What can I do for you? 🌅',
            'Fresh day, fresh start! Where do we begin? ✨',
            'Coffee\'s ready, so am I. What\'s on your mind? ☕',
            'Morning! Got big plans today? 🚀',
            'Rise and shine! Let\'s make today count! 💪',
            'What\'s the first thing on your list today? 📋',
            'New day, new possibilities! How can I help? ⚡',
            'Good to see you! What are we tackling today? 🎯',
          ]);
        } else if (isAfternoon) {
          return from([
            'How is your day going? I can help. 🚀',
            'Almost halfway through! How\'s it going? ⏰',
            'Lunch break already? Enjoy! 🍝',
            'How\'s the day treating you? Need a hand? 📊',
            'Afternoon vibes! What are we up to? ☀️',
            'Time for a mental refresh? I\'m here! ⚡',
            'Day still young! What\'s next on the agenda? 📋',
          ]);
        } else if (isEvening) {
          return from([
            'How did we wrap up today? What\'s the plan? 🌟',
            'Evening wind-down time! How was your day? 🌆',
            'Good evening! Ready to relax? 🎬',
            'Tell me about your day — the good, the bad, the funny! 📖',
            'Evening plans? Or just hanging out? 🎯',
            'Time to unwind. Movie, music, or deep chat? ✨',
          ]);
        } else {
          return from([
            'One last question before sleep? 🥱',
            'Late night thoughts? I\'m all ears. 🌙',
            'Can\'t sleep? Let\'s talk about it. 🌌',
            'Before you drift off, anything on your mind? 🌠',
            'Sweet dreams ahead! One final thing? 😴',
            'Night owl! What\'s keeping you up? 🦉',
            'Ready for bed? Let\'s finish the day right. 🛌',
            'The night is quiet. What do you want to talk about? ✨',
            'Sleep well! Anything before you go? 🌜',
          ]);
        }
    }
  }

  String _getGreetingText(BuildContext context, String username) {
    final int hour = DateTime.now().hour;
    final locale = Localizations.localeOf(context);
    final String lang = locale.languageCode;

    String greeting;
    switch (lang) {
      case 'tr':
        if (hour >= 5 && hour < 12) {
          greeting = 'Günaydın';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'İyi günler';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'İyi akşamlar';
        } else {
          greeting = 'İyi geceler';
        }
        break;
      case 'az':
        if (hour >= 5 && hour < 12) {
          greeting = 'Sabahın xeyir';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Hər vaxtın xeyir';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Axşamın xeyir';
        } else {
          greeting = 'Gecən xeyirə';
        }
        break;
      case 'de':
        if (hour >= 5 && hour < 12) {
          greeting = 'Guten Morgen';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Guten Tag';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Guten Abend';
        } else {
          greeting = 'Gute Nacht';
        }
        break;
      case 'es':
        if (hour >= 5 && hour < 12) {
          greeting = 'Buenos días';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Buenas tardes';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Buenas noches';
        } else {
          greeting = 'Buenas noches';
        }
        break;
      case 'fr':
        if (hour >= 5 && hour < 12) {
          greeting = 'Bonjour';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Bonjour';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Bonsoir';
        } else {
          greeting = 'Bonne nuit';
        }
        break;
      case 'hi':
        if (hour >= 5 && hour < 12) {
          greeting = 'नमस्ते';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'नमस्ते';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'नमस्ते';
        } else {
          greeting = 'शुभ रात्रि';
        }
        break;
      case 'id':
        if (hour >= 5 && hour < 12) {
          greeting = 'Pagi';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Siang';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Sore';
        } else {
          greeting = 'Malam';
        }
        break;
      case 'it':
        if (hour >= 5 && hour < 12) {
          greeting = 'Buongiorno';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Buongiorno';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Buonasera';
        } else {
          greeting = 'Buonanotte';
        }
        break;
      case 'ja':
        if (hour >= 5 && hour < 12) {
          greeting = 'おはよう';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'こんにちは';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'こんばんは';
        } else {
          greeting = 'おやすみ';
        }
        break;
      case 'ko':
        if (hour >= 5 && hour < 12) {
          greeting = '좋은 아침';
        } else if (hour >= 12 && hour < 17) {
          greeting = '안녕하세요';
        } else if (hour >= 17 && hour < 22) {
          greeting = '좋은 저녁';
        } else {
          greeting = '잘 자요';
        }
        break;
      case 'nl':
        if (hour >= 5 && hour < 12) {
          greeting = 'Goedemorgen';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Goedemiddag';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Goedenavond';
        } else {
          greeting = 'Welterusten';
        }
        break;
      case 'pt':
        if (hour >= 5 && hour < 12) {
          greeting = 'Bom dia';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Boa tarde';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Boa noite';
        } else {
          greeting = 'Boa noite';
        }
        break;
      case 'ru':
        if (hour >= 5 && hour < 12) {
          greeting = 'Доброе утро';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Добрый день';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Добрый вечер';
        } else {
          greeting = 'Спокойной ночи';
        }
        break;
      case 'zh':
        if (hour >= 5 && hour < 12) {
          greeting = '早安';
        } else if (hour >= 12 && hour < 17) {
          greeting = '你好';
        } else if (hour >= 17 && hour < 22) {
          greeting = '晚上好';
        } else {
          greeting = '晚安';
        }
        break;
      case 'ar':
        if (hour >= 5 && hour < 12) {
          greeting = 'صباح الخير';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'مساء الخير';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'مساء الخير';
        } else {
          greeting = 'تصبح على خير';
        }
        break;
      default:
        if (hour >= 5 && hour < 12) {
          greeting = 'Morning';
        } else if (hour >= 12 && hour < 17) {
          greeting = 'Afternoon';
        } else if (hour >= 17 && hour < 22) {
          greeting = 'Evening';
        } else {
          greeting = 'Night';
        }
    }

    if (username.isNotEmpty && username.toLowerCase() != 'guest') {
      if (lang == 'ar') {
        return '$greeting، $username!';
      }
      return '$greeting, $username!';
    }
    return '$greeting!';
  }
}
