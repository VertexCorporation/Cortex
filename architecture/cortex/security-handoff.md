# Cortex hesap güvenliği ve bulut eşitleme

## 8.9.9+918 değişiklikleri

- [Cortex #76](https://github.com/VertexCorporation/Cortex/pull/76) sohbet, medya ve arşiv işlemlerinde hesap sahipliğini kontrol ediyor. Sahibi belirsiz yerel kayıtları otomatik yüklemeyin veya uzaktan silmeyin. Eski #69'u ayrıca birleştirmeyin.
- [Cortex #77](https://github.com/VertexCorporation/Cortex/pull/77) ile Güvenlik bölümü e-posta ve doğrulama durumunu, uygun hesaplarda tek şifre değiştirme düğmesini ve cihazın son uygulamalar önizlemesini içeriyor. Önizlemeyi gizlemek cihaz kilidi sağlamaz. Karşılama ve hesap ekranlarının kaynağı 8.9.8+917 yedeği.
- E-posta değişimi, bağlı sağlayıcıyı kaldırma, hesap ve bulut silme için yeniden doğrulama isteniyor. Şifre değişiminde mevcut şifre doğrulanıyor. Kullanıcı değişirse işlemi durdurun. Şifreyi, sağlayıcı kimlik bilgisini ve belirteci kalıcı tercihlere yazmayın.
- [Fulcrum #165](https://github.com/VertexCorporation/Fulcrum/pull/165) 8.9.9 istemcisinin iki silme çağrısında App Check, kullanıcı eşleşmesi, hesap durumu, iptal zamanı ve en fazla beş dakikalık doğrulama kontrolü ekliyor. Kaynağı doğrulanmış Firebase UID belirler. İstemcinin expectedUid alanı sadece eşleşme kontrolü içindir.

## Yayın sırası ve durdurma koşulları

1. Eşitleme kullanılabilir. Her hesap için açık onay, medya için ayrı seçim gerekiyor. Eski tercihler otomatik yükleme başlatmaz. Acil durumda yeni derlemelerde `--dart-define=CORTEX_CLOUD_SYNC=false` kullanın. Mevcut kurulumlar bu derleme ayarından etkilenmez.
2. Eski uygulamaların parametresiz hesap silme çağrısında yalnızca oturum sahibini kabul edin. Devre dışı olan hesaplar, anonim hesaplar ve iptal edilmiş oturumlar reddedilir. Boş gövde istemci sürümünü kanıtlamaz. Eski sürümler kalkınca bu istisnayı kaldırın. Bulut silmede istisna yoktur.
3. Firestore ve Storage kurallarını emülatörde iki UID, anonim oturum ve oturumsuz erişimle sınayın. Başkasına ait yol, sahiplik değişimi, toplu yazma, medya ve silme senaryolarında erişimi reddedin. Admin SDK çağrılarının her birini ayrıca denetleyin. Canlı kurallar ile Fulcrum deposu farklı. Tüm kuralları topluca yayımlamayın. [Emülatör kontrollerini](https://github.com/VertexCorporation/Fulcrum/pull/167) çalıştırın ve eşitleme dışındaki izinleri ayrıca değerlendirin.
4. Test hesaplarında veri sayısını ve eklerin açılmasını geçişten önce ve sonra doğrulayın. A hesabı çevrimdışıyken silme ve yükleme başlatın, B'ye geçin, bağlantıyı açın. Aynı sohbet kimliğinde hesaplar birbirini etkilememeli. Uygulamayı yazma sırasında kapatıp tekrar açın. İki cihaz eşzamanlı yazarken silinen verinin geri yüklenmediğini ve yarım kalan medya silmenin güvenle tekrarlandığını doğrulayın.
5. Android ve iOS'ta yeni kurulum, yeniden kurulum, sağlayıcı iptali, yanlış şifre, eski oturum, ekran kilidi ve son uygulamalar görüntüsünü kontrol edin. Beklenmeyen sahiplik, veri kaybı veya açık önizlemede dağıtımı durdurun. Yerel veritabanını silerek geri dönüş yapmayın.

## Ekibe kalan işler

| Kapsam | Kabul koşulu |
| --- | --- |
| 1, 2 ve 4 · MFA, doğrulayıcı ve kurtarma | Identity Platform durumunu doğrulayın. Google ve Microsoft Authenticator ile kurulum, ilk kod, giriş, cihaz kaybı ve iptali birlikte test edin. Kapatma ve kod yenilemede yeniden doğrulama isteyin. Kurtarma kodlarını bir kez gösterin, sunucuda korumalı özet saklayın ve eşzamanlı kullanımda tek tüketimi garanti edin. |
| 3 · Geçiş anahtarları | WebAuthn için alan adı, iOS Associated Domains ve Android Digital Asset Links hazırlayın. Sunucuda tek kullanımlık istek ve yanıt doğrulaması, hesap bağlama, kaldırma ve kayıp cihaz kurtarmayı test edin. |
| 5, 7 ve 8 · Oturumlar | Cihaz adı, işletim sistemi, son etkinlik, yaklaşık konum ve bu cihaz işaretini sunucu oturumuna bağlayın. Firebase yenileme iptali kullanıcı kapsamındadır. Tek cihaz ve diğer cihazlar için oturum bazında iptali hem API hem doğrudan veri erişiminde zorunlu kılın. İptal edilen oturumun mevcut belirteciyle okuma ve yazma reddedilmeli. |
| 6, 9 ve 10 · Giriş geçmişi ve uyarılar | Güvenilir sağlayıcı olaylarından başarı ve başarısızlık geçmişi üretin. Konum yoksa göstermeyin. Saklama süresi, yeni cihaz ve şüpheli giriş ölçütlerini belirleyin. E-posta ve tercihe bağlı anlık bildirimler için tekrar ve hız sınırı uygulayın. |
| 11 ve 12 · Uygulama kilidi | Cihaz bazlı biyometri, anında, 1, 5, 15, 30 ve 60 dakika seçenekleri. Soğuk başlangıç, arka plandan dönüş, Ask Cortex, bildirim, widget, paylaşım ve derin bağlantıda doğrulamadan önce içerik görünmemeli. Biyometri değişikliği ve sistem kilidini sınayın. |
| 13 · Önizleme | Mevcut yerel korumayı gerçek cihazlarda, tablet ve çoklu pencere dahil doğrulayın. |

## Veri koruma ve uçtan uca şifreleme

SharedPreferences içinde yalnızca hassas olmayan tercihleri tutun. Mevcut verilerin, günlüklerin, çökme raporlarının ve yedeklerin envanterini çıkarın. Mesaj, kod, erişim belirteci ve ham hata gövdelerini kaydetmeyin. Aktarımda TLS zorunluluğunu tüm sağlayıcılarda kontrol edin. Yerel SQLite, ekler ve önbellek için hesap başına anahtar, iOS Keychain ve Android Keystore koruması ve kesintiden sürdürülebilen veri geçişi tasarlayın. Eski veriyi ancak bütünlük doğrulandıktan sonra kaldırın.

Uçtan uca şifrelemeyi önce eşitlenen arşivlerle sınırlı bir prototipte değerlendirin. Her cihazın anahtarını ayrı yönetin. Yeni cihazı güvenilir cihazdan onaylama, cihaz iptali, anahtar yenileme ve tüm cihazlar kaybolduğunda kurtarma kararlarını ürün ekibiyle kesinleştirin. Sunucuda arama ve içerik işleme gereksinimleriyle çelişkileri belgeleyin. Model sağlayıcısına açık içerik iletilen mesajlar için uçtan uca gizlilik vaat etmeyin.

## Servisler ve bütçe

Bu değişiklikler yeni ücretli servis açmıyor. Mevcut Functions, Auth, Firestore ve Storage kullanımı plan üzerinden ücretlenebilir. Türkiye için SMS liste bedeli 0,01 USD, 1.000 SMS yaklaşık 10 USD tutar. Ücretsiz kullanım, ülke ve tekrar gönderimler sonucu etkiler. TOTP için SMS gerekmez. Identity Platform kullanıcı sayısını, e-posta hacmini ve günlük saklama süresini ölçmeden aylık bütçeyi kesinleştirmeyin.

[Firebase TOTP](https://firebase.google.com/docs/auth/ios/totp-mfa) · [Fiyatlar](https://cloud.google.com/identity-platform/pricing) · [Oturum iptali](https://firebase.google.com/docs/auth/admin/manage-sessions) · [Passkey entegrasyonu](https://developers.google.com/identity/passkeys)
