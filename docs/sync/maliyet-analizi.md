# Bulut Senkronizasyonu — Maliyet ve Alternatif Analizi

Tarih: 21 Aralık 2026. Fiyatlar liste fiyatıdır (USD), indirimsiz. Hesap modeli `docs/sync/cost_model.py` dosyasında; varsayımlar değişirse aynı script ile yeniden hesaplanabilir.

## 1. Kullanılan birim fiyatlar

| Kalem | Fiyat |
|---|---|
| Firestore okuma | $0,03 / 100 bin doküman |
| Firestore yazma | $0,09 / 100 bin doküman |
| Firestore silme | $0,01 / 100 bin doküman |
| Firestore depolama | ~$0,15 / GiB-ay |
| Firestore ücretsiz kota (günlük) | 50 bin okuma, 20 bin yazma, 1 GiB |
| Cloud Storage depolama | ~$0,026 / GB-ay |
| Cloud Storage indirme (egress) | ~$0,12 / GB |
| Cloudflare R2 depolama | $0,015 / GB-ay, **egress ücretsiz** |
| R2 yazma / okuma işlemi | $4,50 / milyon, $0,36 / milyon |

## 2. Varsayımlar (senkronizasyonu açan kullanıcı başına, aylık)

- 300 mesaj (150 kullanıcı + 150 yapay zekâ), 30 yeni sohbet.
- Ortalama 1,6 cihaz.
- Mesaj dokümanı başına ortalama ~2 KiB (metadata ve index dahil).
- Kullanıcıların %50'si medya senkronizasyonunu açıyor. Bunlar ayda 20 dosya × 0,8 MB yüklüyor.
- Her cihaz günde ~6 kez senkronize oluyor (açılış veya geri dönüş, en az 5 dakika arayla).
- Kullanıcıların %5'i her ay yeni bir cihaz ekliyor (bu cihaz ~2.500 doküman indiriyor).

Bu varsayımlarla kullanıcı başına aylık değerler:

| | Değer |
|---|---|
| Firestore yazma | ~437 |
| Firestore okuma | ~1.244 |
| Yeni doküman verisi | ~660 KiB |
| Medya yükleme / indirme | ~8 MB / ~4,8 MB |

## 3. Tahmini aylık maliyet

Depolama her ay birikerek büyüdüğü için 1., 6. ve 12. ay ayrı gösterildi.

**100.000 senkronize kullanıcı**

| Ay | Firestore | Medya (Cloud Storage) | Medya (R2 ile) | Biriken doküman | Biriken medya |
|---|---|---|---|---|---|
| 1 | $86 | $82 | $16 | 63 GiB | 781 GB |
| 6 | $133 | $183 | $75 | 378 GiB | 4,7 TB |
| 12 | $190 | $305 | $145 | 755 GiB | 9,4 TB |

**500.000 senkronize kullanıcı**

| Ay | Firestore | Medya (Cloud Storage) | Medya (R2 ile) |
|---|---|---|---|
| 1 | $430 | $409 | $82 |
| 6 | $666 | $917 | $375 |
| 12 | $950 | $1.526 | $727 |

**Karşılaştırma için kaçınılan yaklaşımlar:**

- Her açılışta tüm geçmişi indirmek (100 bin kullanıcı, kişi başı 1.500 doküman, günde 4 açılış): **ayda ~$8.640**, yalnızca okuma ücreti olarak. Delta senkronizasyonu bunu ~$37'a indiriyor.
- Sürekli açık listener'lar: Değişiklik başına maliyeti benzer. Ancak her yeniden bağlanmada sorgu sonuçları yeniden okunur ve bağlantılar sürekli açık kalır. Bu tasarımda listener yok.

## 4. Maliyeti düşüren tasarım kararları

1. **Delta çekme:** `updatedAt > imleç` sorgusu, sayfalı ve tek seferlik. Değişiklik yoksa her senkronizasyon ~3 okuma tutar.
2. **İçerik özeti (hash) ile yazma atlama:** `saveCurrentMessages` her kayıtta sohbetin tamamını silip yeniden yazıyor. Değişmeyen mesajlar hash karşılaştırmasıyla elenir ve sıfır yazma yapılır. Bu olmasaydı uzun bir sohbette her yeni mesaj, sohbetteki tüm mesajları yeniden yazdırırdı.
3. **Kuyrukta birleştirme:** Aynı mesaja yapılan art arda değişiklikler kuyrukta tek satıra iner. Açık sohbette yayın (streaming) bitene kadar ~8 saniye beklenir.
4. **Ucuz silme:** Sohbet silinince mesajlar için tek tek "silindi işareti" (tombstone) yazılmaz. Mesaj dokümanları doğrudan silinir; silme işlemi yazmanın 1/9'u fiyatındadır.
5. **Hiç buluta ulaşmamış veriye işlem yapılmaz:** Senkronize edilmeden silinen bir sohbet için sunucuya hiçbir istek gitmez.
6. **İçerik adresli medya:** Dosya adı SHA-256 özetidir. Aynı dosya, kaç mesajda ya da cihazda olursa olsun bir kez yüklenir.
7. **TTL ile tombstone temizliği:** Silindi işaretleri 120 gün sonra Firestore TTL ile otomatik silinir.
8. **Index muafiyeti:** `text`, `media` gibi alanlar index'ten çıkarılınca depolama ek yükü azalır.
9. **Kullanım sayacı ayrı yazılmaz:** Sayaç, mevcut yazma batch'ine eklenir. Bu yüzden her push yalnızca 1 ek yazma tutar.

## 5. Alternatifler

| Seçenek | Artı | Eksi | Karar |
|---|---|---|---|
| **Firestore (mesaj başına doküman) + Cloud Storage** | Mevcut Auth, güvenlik kuralları ve App Check kullanılır; sunucu işletmek gerekmez. | Uzun vadede doküman depolaması ana kalem olur; medya egress'i pahalıdır. | **Seçildi (1. aşama)** |
| Firestore + **Cloudflare R2** (medya için) | Medya maliyetini ~%50–80 düşürür (egress ücretsiz). Ekip Cloudflare Workers'ı zaten Synapse'te işletiyor. | Firebase Storage kuralları yerine Fulcrum veya Worker'da imzalı URL ve Firebase ID token doğrulaması gerekir. | **Önerilen 2. aşama.** Kod `SyncRemote` arayüzüyle hazır, sadece medya kısmı değişir. |
| Firestore Enterprise edition | Küçük dokümanlarda okuma birimi daha ucuz. | Ayrı fiyatlandırma modeli; index yazmaları ücretli. | Kullanım verisi oluşunca yeniden değerlendirilmeli. |
| Sohbet başına "parça" dokümanları (ör. 50 mesaj / doküman) | Yeni cihaz kurulumunda ~50 kat daha az okuma; daha az metadata. | İki cihaz aynı parçaya yazarsa transaction gerekir; çakışma mantığı zorlaşır. | Yeni cihaz kurulumları maliyetin büyük kısmını oluşturursa değerlendirilmeli. |
| Postgres (Supabase / Cloud SQL) + kendi sync API'miz | Çok büyük ölçekte işlem başına daha ucuz. | Sunucu işletmek, auth köprüsü kurmak, offline SDK olmaması gibi ek yükler getirir. | Şimdilik hayır. |
| Cloudflare Durable Objects (kullanıcı başına SQLite) | Güçlü tutarlılık, düşük maliyet, ekip platformu tanıyor. | Tamamen yeni bir backend demek. | 1 milyonun üzerinde senkronize kullanıcıda yeniden değerlendirilmeli. |

## 6. Öneri

1. 1. aşamayı Firestore ve Cloud Storage ile canlıya alın. Medya senkronizasyonu varsayılan olarak kapalı kalsın (maliyetin yarısından fazlası medyadan geliyor).
2. Firebase'de **bütçe uyarısı** kurun (ör. aylık $300 ve $1.000 eşikleri).
3. İlk 30 günün gerçek değerlerini (kullanıcı başı okuma ve yazma, medya GB) bu modele girip tahminleri güncelleyin.
4. Medya depolaması 1 TB'ı geçtiğinde medyayı R2'ye taşıyın.
