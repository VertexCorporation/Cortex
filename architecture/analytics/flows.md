# Cortex | Akışlar ve D1

İlk ölçüm birimi uygulama örneğidir. D0 ilk açılışın GA4 mülk saat dilimindeki günüdür. D1 ertesi takvim gününde yeni oturum açanların aynı kohorta oranıdır. İşlem bazında payda ayrı tutulur. D1 yanıt oranını ayrıca izle. Oturum başlangıcı ile GA4 aktif kullanıcı ölçümü birebir örtüşmeyebilir.

## Ölçüm haritası

| Yol | Taşlar | Kontrol |
|---|---|---|
| Açılış | first_open → chat_frame_ready → send_requested | İlk ekran karesi giriş alanının kullanılabilirliğini garanti etmez. Bakım ve güncelleme ekranlarını screen_view ile ayır. |
| İlk soru | send_requested → message_dispatched → response_started → successful_answer | İlk parça ham akış verisidir. Medya parça olmadan tamamlanabilir. Dispatch istemci çağrısıdır. Sunucu kabulü ayrıca ölçülmeli. |
| Hata | send_blocked, response_failed, response_cancelled, response_incomplete, response_redirected | Sonuçsuz girişimler ayrı kalsın. Aynı gün bitmeyen işlemler ertesi gün ayrıca uzlaştırılmalı. |
| Kurtarma | request_retried → terminal sonuç | Otomatik yeniden deneme aynı attempt_id kullanır. Kullanıcının kendi tekrarları ayrı denemedir. Görsel yönlendirmede yeni çağrı oluşur. |
| Devam | successful_answer → yeni send_requested → D1 session_start → D1 successful_answer | İlk başarıdan sonra ikinci soru soranları ayrı izle. Bu gruplar arasındaki fark nedensellik göstermez. |
| Bildirim | notice_permission → push_token_saved veya push_token_failed | Yerel bildirim için FCM token gerekmez. Otomatik izin isteme eşikleri 5, 25, 50, 100 olarak korunur. |
| Çalışma | reminder_offered → reminder_accepted → reminder_scheduled veya reminder_unscheduled → notice_opened (task) | Onaylı çalışma tekrarı yeni sohbet açar. Diğer görevler Görevler’i açar. Tekil bildirim eşleştirmesi yoktur. Yerel saat 18.00 bir deney önerisidir. |
| Yanıt hazır | notice_submitted → notice_opened (answer) | İşletim sistemine iletilmesi görüldüğünü kanıtlamaz. Uygulama kapanmışken üretimi sunucuda sürdürmez. |
| Genel bildirim | notice_scheduled, notice_suppressed, notice_schedule_failed, notice_handled, notice_opened | Yerel planlama ile uzak mesajın ön planda işlenmesi ayrı yollar. |

## Sonraki ölçümler

Mevcut analytics servisindeki aşağıdaki olayların tüm çağrı yerlerini DebugView ile doğrulamadan huniye katma. Bu yamada bu yan yolların tamamı bağlanmadı.

- Misafir → giriş teklifi → login_success veya login_failure → ilk yanıt. Teklifi kapatma ve ilk izin engelini ekle.
- Kütüphane → model_selected → model_download_started → model_download_completed veya model_download_failed → yerel ilk cevap. Model yükleme süresini ekle.
- attachment_added veya voice_input_started → voice_input_completed (ses için) → gönderim → sonuç. Yükleme ve mikrofon izni hatalarını ayır.
- Arama, araç, belge, görsel ve eklenti → çağrı → araç sonucu → tamamlanan yanıt. Araç hatasını yanıt hatasından ayır.
- Kredi sınırı → ödeme ekranı → purchase_initiated → purchase_success, purchase_failure veya purchase_cancelled → yeni başarılı yanıt.
- Arşiv → eski sohbeti açma → devam sorusu. Senkronizasyon hatası ve boş geçmişi ayır.

## Doğrulama

1. flutter analyze ve flutter test test/turn_journey_test.dart çalıştır. Gerçek cihazda boş yanıt, iptal, kesilme, model değişimi, çevrimdışı hata ve yönlendirmeyi dene. Tek terminal olay bekle. Eski message_sent sayısını gönderim sayısı olarak kullanma.
2. Android ve iOS üzerinde izin açık, izin kapalı, sessiz saat, hesap değişimi, görev ve genel bildirimin aynı anda beklemesi, uygulama kapalıyken dokunma ve bildirimden cevap verme senaryolarını dene. FCM için sadece izinli test cihazı kullan.
3. BigQuery günlük dışa aktarımı varsa d1.sql içinde veri kümesini, saat dilimini ve tarihleri değiştir. Sadece yeni sürümleri değerlendir. attempt_id tek istek içindir ve GA4 özel boyutu olarak kaydedilmemeli. Ham metin veya kullanıcı anahtarı ekleme.
4. Her grup için D1 kullanıcı toplamını kurulum toplamına böl. Günlük yüzdeleri ortalama. Bildirim etkisini ölçmek için uygun kullanıcıları teklif öncesinde rastgele kontrol ve deney gruplarına ata. Deney ataması bu yamaya dahil değildir.
