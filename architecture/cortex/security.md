# Cortex hesap ve cihaz güvenliği

Cortex 0386633e (8.9.7+916) ve Fulcrum 739388a üzerine hazırlanmış iki ayrı değişiklik. Her iki depoda da `feature/cortex-security-916` dalını kendi ana dalıyla karşılaştırın. Canlı dağıtım yapılmadı.

## Mobil istemci

- Ayarlar → Güvenlik. Yeni sayfa tema renklerini, ayar gruplarını ve kayar alt panelleri kullanır. Yeni metinler Türkçe ve İngilizcedir. Diğer diller İngilizceye düşer.
- Cihaz kilidi isteğe bağlıdır. İlk açılışta, arka plandan dönerken ve etkinlik zaman aşımında ana Flutter içeriği gizlenir. Anında seçeneği uygulamadan ayrıldığında kilitler. Diğer süreler 1, 5, 15, 30 ve 60 dakikadır. İşletim sistemi biyometri veya cihaz kilidini doğrular. Parmak izi ve yüz verisi Cortex'e gelmez. Önizleme gizleme mevcut Android ve iOS ayarını kullanır. Ana ekrandaki bağımsız widget, bildirim ve paylaşım uzantılarını ayrıca test edin.
- Uygulama kilidi ayarı, rastgele kurulum kimliği ve yerel hata geçmişi güvenli depoda tutulur. Eski parola otomatik giriş için kullanılmaz ve mobil başlangıçta temizlenir. Firebase oturumu korunur. Hata kayıtlarına parola, TOTP, doğrulama anahtarı, ham sunucu yanıtı veya erişim belirteci eklemeyin. Giriş ve sohbet API'sinde bazı ham hata kayıtları kaldırıldı. Bütün loglar denetlenmiş sayılmamalı.
- E-posta doğrulanmışsa doğrulayıcıya kurulum anahtarı girilir ve altı haneli kodla kayıt tamamlanır. Firebase'in ikinci faktör istemi, e-posta, Google ve Apple girişlerinde ve yeniden doğrulamada ele alınır. Birden fazla doğrulayıcı varsa seçim yapılabilir. E-posta, parola, hesap silme, doğrulayıcı kaldırma, kod yenileme ve bulut silme işlemleri tekrar doğrulama ister.
- Başarısız e-posta girişlerinden bu cihazdaki son 10 deneme, son 30 günle sınırlı olarak görüntülenir. Bunlar güvenilir merkezi denetim kaydı olarak kullanılmamalı. Merkezi kayıtlar aşağıdaki Identity Platform bağlantısını gerektirir. İstemciden başka hesaplar adına hata yazımı açılmadı.

## Fulcrum ve geçiş sırası

1. Önce ayrı test projesinde [Identity Platform ve TOTP](https://firebase.google.com/docs/auth/android/totp-mfa) desteğini ve e-posta doğrulamasını kontrol edin. Web dahil tüm giriş yüzeylerinde ikinci faktör çalışmadan genel kullanıma açmayın.
2. [Oturuma özel kimlik alanı](https://firebase.google.com/docs/functions/auth-blocking-events) için `cortexSessionClaim` giriş öncesi işlevini mevcut tetikleyici varsa onunla birleştirin. Doğrudan canlı projeye kurmayın. Bu işlevin kesintisi girişleri etkileyebilir. İmzalı `cortexSession` alanının yeni girişte değiştiğini, token yenilenirken korunduğunu ve farklı cihazlarda ayrıldığını doğrulayın. Eski token'larda saniye çözünürlüklü `auth_time` kullanılır. Aynı saniyede açılmış eski oturumları ayırmak için yeniden giriş gerekir.
3. `cortexSecurity` çağrısı App Check ve Firebase kimliği gerektirir. Uygulamadaki hesap ile sunucunun doğruladığı kullanıcı aynı olmalıdır. Profil, sohbet, ses, araç, başlık ve eklenti yollarında oturum denetimi vardır. Ortak callable sarmalayıcısı ve doğrudan HTTP işlevleri ayrı ayrı dağıtılmalıdır. Sarmalayıcıyı kullanmayan tüm eski yolları ve önceden açılmış akışları ayrıca kontrol edin. Firestore ve Storage kurallarını birlikte taşıyın. Storage'ın Firestore okuma yetkisini kontrol edin. Mevcut App Check gözlem politikasını eski istemciler için topluca değiştirmedik.
4. Bulut silme ve hesap silme işlevlerinde en fazla beş dakikalık giriş aranır. Sunucu tarafında silme başarısız olursa istemci toplu silme yapmaz. Tüm cihazlardaki geçmişi temizleyen `wipeEpoch` sayacını yalnızca sunucu artırabilir. Yeni istemciyi dağıtmadan önce `syncDeleteCloudData` ve `requestAccountDeletion` işlevlerini güncelleyin.
5. Cihaz etiketi ve işletim sistemi kullanıcı arayüzü içindir. Yetki kararı imzalı oturum ve kullanıcı bilgileriyle verilir. Tek cihaz ve diğer cihazlar için sunucuda erişim engeli uygulanır. Tüm cihazlardan çıkış ayrıca [Firebase yenileme token'larını iptal eder](https://firebase.google.com/docs/auth/admin/manage-sessions). Çevrim dışı bir cihazda önceki verilerin anında silinmesi beklenmez. Uygulama açılışta, dönüşte ve 15 dakikada bir denetim yapar. Belge dinleyicisi yoktur. Ekran en son 50 cihaz kaydını ve 40 olayı sorgular. İptal politikasını okuma, korunan isteklere ek Firestore okuması getirir. Eski cihazları arşivleme, sayfalama ve yoğun kullanımda maliyet testi gerekir.
6. Sunucuda e-posta için mevcut Mailhook, isteğe bağlı bildirim için FCM kullanılır. İkinci yeni kurulum 10 dakika içinde gelirse şüpheli sayılır. Tekrarlı bildirimler sınırlandırılmıştır. İlk geçişte eski cihazlar da ilk kez kaydolacaktır. Testte bildirim teslimini doğrulayın. Güvenilir konum kaynağı sağlanırsa imzalı `cortexRegion` ülke kodu gösterilir. Giriş tetikleyicisi IP bilgisini sunucudaki ülke veritabanıyla anlık eşleştirir. Bu kayıtlar MaxMind tarafından üretilen GeoLite2 verisini kullanır (https://www.maxmind.com). Ülke kesin konum değildir ve eşleştirme yoksa boş kalır. Cortex güvenlik koleksiyonuna IP yazılmaz. 90 günlük olay kayıtlarının otomatik silinmesi için Firestore TTL ayarını `events.expireAt` alanının diğer kullanımlarını kontrol ederek açın.
7. Yeni kurtarma seti önceki seti geçersiz kılar. Sunucu ikinci faktörle doğrulanmış yakın girişten sonra 10 adet 128 bit rastgele kod üretir. Düz metin yalnızca yanıtta döner. Sunucuda özetler ve kayıtlı faktör kimlikleri tutulur. `consumeRecoveryProof` aynı kodu eşzamanlı iki istekte tek kez kabul eder. Girişte “Doğrulayıcıma erişemiyorum” seçeneğiyle kurtarma başlatılır. Doğru kod için kayıtlı doğrulanmış e-postaya 10 dakikalık ikinci onay gönderilir. Yeni istekler 90 saniye arayla kabul edilir. İki doğrulama da başarılıysa kod seti tüketilir, geçiş anahtarları kaldırılır, eski oturumlar iptal edilir ve yalnızca TOTP kullanan hesaptaki faktörler sıfırlanır. Sonrasında normal giriş ve yeniden TOTP kurulumu gerekir. İşlem kullanıcı adına oturum açmaz. Kurtarma kodlarını destek personeline vermeyin.

## SMS, geçiş anahtarları ve şifreleme

- Türkiye için [Identity Platform fiyat listesinde](https://cloud.google.com/identity-platform/pricing) SMS başına 0,01 USD ve günde ilk 10 ücretsiz gönderim belirtiliyor. Yalnızca Türkiye'ye, 30 gün boyunca günde 1.000 SMS örneğinde (1.000 − 10) × 30 × 0,01 = 297 USD. MAU ücretleri, vergiler ve ek denemeler hariç. TOTP için SMS gönderimi gerekmediğinden ilk sürümde SMS açılmadı.
- [Passkey](https://developers.google.com/identity/passkeys/developer-guides) için sabit alan adı, Android imza eşlemesi, iOS Associated Domains, sunucuda tek kullanımlık challenge, kullanıcı doğrulaması, kayıtlı açık anahtar yönetimi ve mevcut MFA politikasına uyum gerekir. Kayıt, listeleme, kaldırma ve giriş uygulandı. Sunucu yapılandırılana kadar giriş düğmesi gösterilmez. Cihaz kilidi yalnızca yerel erişimi denetler.
- Firebase SDK'larının TLS bağlantıları ve yönetilen saklama korumaları kullanılır. Mobil sohbet veritabanı ve yönetilen medya için aşağıdaki korumalar eklenmiştir. Üretim öncesi yedeklemeler, cihazın dosya koruması, önbellek ve anahtar rotasyonu denetlenmeli.

## Geçiş anahtarları ve giriş olayları

- `cortexPasskeys`, `cortexRecovery` ve `cortexSecurity` App Check gerektirir. Kurtarma için Mailhook yapılandırılmalı. Başarı ve hata yanıtlarında kodlar loglanmamalı. Uygulamanın genel HTTP izleme araçlarında da bu yolların gövdelerini kapatın.
- Runner için `webcredentials:vertexishere.com` tanımlandı. Play uygulama imzalama sertifikasının SHA-256 parmak iziyle `node scripts/security_domains.mjs vertexishere.com PARMAK_IZI` komutuyla eşleştirme verilerini üretin. Özel anahtar gerekmiyor. Çıktıdaki iki belgeyi mevcut kayıtları koruyarak HTTPS üzerinde ilgili alan adına ekleyin. [Android Credential Manager](https://developer.android.com/identity/credential-manager) ve [Apple Associated Domains](https://developer.apple.com/documentation/xcode/supporting-associated-domains) bağlantılarını doğrulayın. iOS ekibi App ID önekini, yetki dosyasını ve profilini doğrulamadan imzalama ayarını değiştirmeyin. Fulcrum ortamına `CORTEX_PASSKEY_RP_ID` ve `CORTEX_PASSKEY_ANDROID_ORIGINS` değerlerini ekleyin. Deneme ve canlı imzaları ayırın.
- Sunucudaki WebAuthn sorgusu kullanıcı doğrulaması ve kayıtlı alan adı gerektirir. Her istek tek kullanımlıdır. Firestore'da `cortexChallenges.expiresAt` için TTL açın. Başarılı giriş [Firebase özel belirteci](https://firebase.google.com/docs/auth/admin/create-custom-tokens) gerektirir. İmzalama yetkisini yalnızca gereken işlevin servis hesabına verin. MFA'lı hesaplarda özel belirteçle ikinci adımın atlanmasını önlemek için geçiş anahtarı ile giriş ve yeni kayıt engellenir. Uygulama kilidi ayrı bir özelliktir.
- [Identity Platform etkinlik günlükleri](https://cloud.google.com/identity-platform/docs/activity-logging) ile `cortexSignInHistory` arasına aynı projede özel bir Pub/Sub konusu kurun. Konu adı `cortex-auth-failures`. Yalnızca ilgili günlük aktarıcısına yayın yetkisi verin. Genel erişim ve istemci yazımı açmayın. Filtreyi yalnızca başarısız girişlerle sınırlayın.

```
resource.type="identitytoolkit_project"
log_id("identitytoolkit.googleapis.com/requests")
protoPayload.serviceName="identitytoolkit.googleapis.com"
protoPayload.methodName=~"AuthenticationService[.]SignInWith"
protoPayload.status.code>0
```

Kimliği eşleştirilemeyen veya maskelenmiş kayıtlar kullanıcıya bağlanmaz. Aynı olay ikinci kez işlenmez. 10 dakikada beş başarısız giriş uyarı üretir, tekrarı 30 dakika sınırlanır. İstemcinin ve sağlayıcının kaydettiği aynı deneme iki ayrı kaynakta görünebilir. Ham günlüklerde ve Pub/Sub tarafında erişim, saklama ve maliyet kontrolleri gereklidir. Gerçek ortamdaki olay şemasını test hesabıyla doğrulayın. İstek gövdelerini destek raporlarına koymayın.

## Uçtan uca şifreleme değerlendirmesi

Sohbet ve dosyaları yalnızca kullanıcı cihazlarının okuyabilmesi için cihaz anahtarları ve hesap veri anahtarı ayrı yönetilmeli. Yeni cihaz mevcut güvenilir cihazla eşleştirilmeli. Kurtarma için ayrı ve yüksek entropili bir kullanıcı sırrı gerekecek. Hesap doğrulayıcı kodları veri anahtarı olarak kullanılamaz. Standart, denetlenmiş kütüphanelerle her kayıt ve dosya için doğrulamalı şifreleme uygulanmalı. Sürüm, hesap ve kayıt kimliği şifreli içeriğe bağlanmalı. Cihaz iptalinde gelecek kayıtların anahtarları döndürülmeli. Önceden indirilen kopyalar uzaktan geri alınamaz.

Yerel arama cihazda yapılabilir. Bulut modellerine gönderilecek bağlam cihazda çözülür ve ilgili isteğin hizmet sağlayıcısına görünür olur. Kullanıcıya bu ayrım anlatılmalı. Geçişte eski kayıtlar küçük partilerle dönüştürülmeli, iki cihazda geri okuma ve anahtar kurtarma denenmeden eski kopyalar silinmemeli. Bu paket uçtan uca şifrelemeyi etkinleştirmez.

## Hesap değişimi

İlk açılışta oturum belirlenir. Hesap değişirken devam eden veritabanı açılışları eski bağlantıyı yeni kullanıcıya döndürmez. Tarayıcıda sahibi belirlenemeyen eski ortak geçmiş korunur ve otomatik olarak gösterilmez. Özel karakter içeren kimliklerin eski dosyaları için sahiplik kontrolüyle ayrı geçiş gerekir. Mobilde mevcut ilk hesap geçişini ve çıkış sonrasında çevrim dışı verileri iki hesapla sınayın. Mobil sohbet veritabanları için aşağıdaki geçişi doğrulayın.

## Birleştirme öncesi kontrol

Yukarıdaki alan adı aracının JSON çıktısını UTF-8 olarak kaydedin. Eşleştirme belgeleri yayımlandığında Fulcrum kökünde salt okunur Firebase proje erişimiyle `node functions/scripts/security-check.cjs PROJE_ID DOSYA.json` çalıştırın. Denetim TOTP sağlayıcısını, Android oturum açma ilişkisini ve iOS webcredentials kaydını karşılaştırır. UNVERIFIED sonucu izin eksikliğini veya ayar uyuşmazlığını gösterebilir. Canlı kayıt, oturum iptali ve e-posta teslimi ayrıca test gerektirir.

Mobil FCM belirteci ilk okumada güvenli depoya taşınır. Cihazda hesap değişimini ve çıkış sonrası bildirim almamayı deneyin. Güvenlik e-postası ile mobil bildirim bağımsız gönderilir. Genel Flutter hata köprüsü hata sınıfını ve çağrı yığınını korur, ham hata metnini atar. Doğrudan Crashlytics çağrıları ayrı incelenmelidir.

## Mobil sohbet veritabanı

Android ve iOS üzerinde DbHelper, [SQLCipher](https://www.zetetic.net/sqlcipher/sqlcipher-api/) kullanır. Anahtarlar hesap dosyasına özeldir ve Flutter Secure Storage üzerinden saklanır. Yeni bir cihaz veya yedek geri yüklemesinde anahtar yoksa uygulama şifreli veritabanını silmez ve yerine boş bir tane oluşturmaz. Bu durumda yalnızca doğrulanmış yedekten kurtarma mümkündür. Hesap değiştirme ve çevrim dışı kullanım için anahtar çıkışta silinmez.

Eski düz metin dosyası için aynı diskte geçici kopya açılır. Şema sürümü aktarılır. Şifreli kopya yeniden açılıp bütünlüğü ve tablo satır sayıları doğrulandıktan sonra asıl dosyanın yerine geçer. Ek boş alan gerekir. Eski bir uygulama sürümü dönüştürülmüş dosyayı okuyamaz. Kullanıcı verisiyle denemeden önce test hesabıyla yükseltme, kesinti, eksik anahtar, yetersiz alan ve geri yükleme senaryolarını kontrol edin. SQLCipher dosya eklerini, önbelleği ve web IndexedDB verilerini kapsamaz. Bu özellik uçtan uca şifreleme sağlamaz.

Temiz bir test cihazında `flutter run -t test/chat_vault_mobile.dart` ile geçici SQLite kaydı oluşturun. Başarı işareti `CORTEX_VAULT_CHECK_OK` olmalı. Normal paket için giriş noktası lib/main.dart olmalı. iOS CocoaPods bağımlılıklarını Mac üzerinde çözün. Android küçültme kurallarını imzalı derlemede doğrulayın.

Hesap ve bulut silme çağrılarında [App Check](https://firebase.google.com/docs/app-check/cloud-functions) zorunludur. Sunucu değişikliğini yayınlamadan önce App Check kayıtlarını ve eski istemcilerin uyumunu doğrulayın. Web istemcisinde geçerli sağlayıcı yapılandırması yoksa bu çağrılar reddedilir. Giriş uyarıları profil diline göre Türkçe veya İngilizce gönderilir.

## Doğrulama kaydı

- Android API 37 x86_64 emülatöründe geçici bir SQLite dosyasıyla yapılan denemede ilk geçiş kalıcı günlük dosyası yüzünden durdu. Bekleyen WAL veya sıfırlanmamış günlük varsa geçiş artık dosyayı koruyarak durur. Düzeltme sonrasında şifreli kopya, sürüm yükseltme ve tekrar açma testi geçti. Bu deneme gerçek kullanıcı verisi içermedi.
- Flutter testleri cihaz kilidi, oturum değişimi, güvenli bildirim önbelleği, anahtar kaybı, veritabanı günlüğü ve dar/geniş ekranlarda Türkçe/İngilizce cihaz özetini kapsar. Sunucu testlerinde Firestore emülatörü ile kimlik ve e-posta taklitleri kullanıldı.
- TestFlight, gerçek donanımda biyometri ve geçiş anahtarı kaydı, bildirim teslimi, eski hesaplardan geçiş ve imzalı paket henüz doğrulanmadı. Önce test ortamında deneyin.

## Mobil medya

Android ve iOS üzerinde yeni sohbet ekleri, üretilen belgeler ve indirilen senkronizasyon dosyaları hesap bazlı anahtarla AES-256-GCM kullanılarak saklanır. Uygulamanın kendi UUID adlı eski ekleri ilk okumada dönüştürülür. Kullanıcının özgün dosyalarına dokunulmaz. Anahtar kaybında şifreli kopyalar kurtarılamayabilir.

Önizleme ve paylaşım için uygulama önbelleğinde açık kopyalar bulunur. Uygulama açılışında ve hesap değişiminde temizlenir. Dışa aktarılan dosyalar bu korumanın dışındadır. Medya senkronizasyonu açıksa sunucuya diğer cihazların okuyabileceği içerik aktarılır. Bu özellik uçtan uca şifreleme sağlamaz.
