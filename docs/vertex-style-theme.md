# Vertex Design — Stil Teması (design.vertexishere.com taraması)

Kaynak: `design.vertexishere.com` (index.html, `/design/design.css?v=5`, `/design/design.js?v=7`, `/assets/fonts/fonts.css`).
Bu dosya, Cortex'i Vertex tasarım diline uyarlarken başvuru kaynağıdır.

## 1. Renk

Sayfa yalnızca koyu paletle çalışır (`color-scheme: dark`). "Light" seçeneği sadece renk bölümündeki örnek kartlarını değiştirir.

| Rol | Koyu (ana) | Açık (ikincil örnek) |
|---|---|---|
| Background | `#0E1013` | `#FAFAF9` |
| Surface | `#15171B` | `#F1F1EE` |
| Surface 2 / Raised | `#1B1E23` | `#EAEAE6` |
| Border / Rule | `#262932` | `#E3E3DF` |
| Muted text | `#8A8D96` | `#6B6E76` |
| Text | `#EDEEEF` | `#1A1B1E` |

Ek tonlar:
- İkincil paragraf metni: `#b8bbc3`
- Beyaz: başlık, marka, aktif vurgu (`#FFFFFF`), logo `brightness(0) invert(1)` ile beyaza çevrilir.
- Kontrol kenarı (buton, dialog): `#454953`
- Hover/aktif yüzey: `#383D46` (küçük seçenek çipleri), `#262932` (ikon kutusu hover)
- Arama placeholder: `#A7AAB3`
- Izgara çizgisi: `#ffffff22` (1px, 4vw × 4vw)
- Glow: `#ffffff0e` radyal, `#ffffff1a` drop-shadow (18px)
- Dialog arka planı: `#12121288` + `blur(10px)`
- Toast: `#1B1E23` zemin, beyaz metin

Kural: arayüz tamamen nötr (siyah–gri–beyaz). Renk aksanı yok; vurgu = beyaz + kontrast tersleme. `meta theme-color`: `#0E1013`.

## 2. Tipografi

Üç yazı tipi, üç rol:

| Rol | Font | Ağırlık | Ölçü / izleme |
|---|---|---|---|
| Hero manşet (h1) | **Anton** | 400 | `min(15.5vw, 24vh, 310px)`, satır 1.02, tracking -0.009em, beyaz, büyük harf hissi |
| Bölüm başlığı (h2) | **Poppins** | 600 | `clamp(42px, 8.7vw, 170px)`, satır 1.1, tracking -0.058em; üstte küçük numara `01` (Ubuntu, 0.16em, tracking 0) |
| Paragraf / gövde / UI | **Ubuntu** | 400 (500/700 gerekirse) | 16px, satır 1.4–1.5; paragraf max 35ch, renk `#b8bbc3` |

- Başlık ve gövde arasında çok büyük ölçek farkı var (kontrast bilinçli).
- Wordmark: Ubuntu 700 24px, tracking -1.1px (`Vertex` = kalın + ince bölüm).
- Mobil: h1 `min(23vw,15svh)`, h2 `clamp(30px,9.7vw,68px)`, paragraf 15px.
- RTL/Arapça/Hintçe için tracking sıfırlanır.

Cortex'te şu an font **Inter** (`pubspec.yaml`, `app.dart`). Vertex temasına geçişte Anton/Poppins/Ubuntu eklenmeli veya Inter bu hiyerarşiye eşlenmeli.

## 3. Yerleşim ve ritim

- Yatay boşluk: `--gut: 4.6vw` (body padding). Mobilde de aynı.
- Hero: `min-height: clamp(580px, 100svh - 68px, 1180px)`, 2 kolon grid, arkada radyal ışık + dönen sinyal görseli (mask ile üst/alt yumuşak kesim).
- Hızlı geçiş şeridi: 6 kolon, her hücrede üstte 1px `rule` çizgi, altında ad + küçük açıklama, sağda ok (↘) ikonu; hover'da çizgi beyaz, ok kayar.
- Bölüm (`.chapter`): üstte 1px `rule` çizgi, `padding: 4vw 0 8vw`.
- Bölüm başlığı düzeni: 3fr başlık / 1fr açıklama, alt hizalı; altında `3.5vw` boşluk.
- Sahne (`.stage`): Surface zemin, 1px `rule` kenar, **20px radius**, `overflow: hidden`, iç boşluk `clamp(18px, 3vw, 52px)`, min yükseklik `clamp(390px, 44vw, 760px)`, flex column, üst/alt araç satırları 10–18px aralıkla.
- İkon ızgarası: `repeat(auto-fill, minmax(124px, 1fr))`, 1px boşluk, zemin = `rule` (çizgileri oluşturur), dış çerçeve 1px `rule`, radius 20px.
- Renk kartları: yatay esneyen flex şerit (hover'da genişler, `flex` 0.45s geçiş).
- Mobil kırılım: 800px (tek kolon, 3'lü şerit/ikon ızgarası), 1150px, 370px.

## 4. Bileşenler

- **Buton / çip (pill)**: 15px Ubuntu, satır 1.25, `padding: 10px 17px`, `border-radius: 30px`, `1px solid #454953`, şeffaf zemin. Hover ve seçili (`aria-pressed`): zemin `#EDEEEF`, metin `#0E1013` (tersleme). Geçiş 0.25s.
- **Küçük seçenek çipi**: 14px, `padding: 7px 13px`, radius 12px; seçili olan `#383D46` zemin + içte 1px beyaz çerçeve (`inset 0 0 0 1px white`).
- **Sekme / filtre çubuğu**: yatay, mobilde yatay kaydırmalı.
- **Arama alanı**: altsız çizgi (1px `rule`), şeffaf zemin, `padding: 12px 4px`.
- **Kart ve sahne**: Surface + 1px kural + 20px radius. Gölge yok, sadece kenar çizgisi ve düz yüzey.
- **Dialog**: Surface 2 zemin, 1px `#454953`, radius 20px, padding 24px, genişlik min(92%, 510px); arka plan blur'lu koyu karartma; açılışta `enter` animasyonu 320ms.
- **Toast**: `#1B1E23`, radius 40px, `padding: 12px 20px`, alt ortada, tıklamayı geçirir.
- **Odak**: `outline: 3px solid white; outline-offset: 4px`.
- **Kod / HEX**: Ubuntu, `direction: ltr`, büyük harf HEX.
- **İkon kutusu**: Surface zemin, `padding: 23px 4px`, 34px ikon (beyaza çevrilir), hover'da kutu `rule` rengi ve ikon `scale(1.18) rotate(-6deg)`.
- **Izgara açma düğmesi**: marka sahnesinin arkasında 4vw'lik teknik çizgi ızgarası açar.

## 5. Hareket

- Ana eğri: `cubic-bezier(.18, .78, .23, 1)` (`--ease`). Doğrusal: shader/çizgi taramaları; `ease-in-out`: nefes, süzülme, katman.
- Giriş: `opacity 0, blur(18px), translateY(44px)` → `opacity 1, blur 0, translateY 0`, 570–950ms.
- Giriş sırası (stagger): başlık satırları 120ms arayla, bağlantılar 45ms arayla, ikon kutuları `(sıra % 6) * 24ms`.
- Bölüm görünür olunca tetiklenir (IntersectionObserver); bir kez oynar.
- Süre aralığı: 200–1600ms; varsayılan sahne tekrarı **750ms**.
- On hareket: Reveal, Geometry (döndürme/ölçek), Orbit (360° dönüş), Pulse (nefes-giriş), Float (yukarı süzülme), Signal (çizgi dash akışı), Breathe (opaklık 1↔0.22), Shimmer (parlama süpürmesi), Balance (hafif salınım), Layers (kopya katmanlar kayarak).
- Hover geçişleri: 0.25–0.45s; ikonlar 0.28s; marka değişimi 300–340ms çapraz sönümleme.
- `prefers-reduced-motion`: tüm animasyon ve geçişler kapalı.
- Hero'daki sinyal SVG'si scroll ile hafif döner (yumuşatılmış takip, 0.095 lerp).

## 6. Marka, maskot, ikon

- Logolar: Vertex (geometrik işaret, beyaz), Cortex, Ally, Mergen (fotoğraf, %24 radius). SVG/PNG indirilebilir.
- Maskot: 10 gövde (Core, Curve, Piko, Sprout, Arch, Ticket, Bolt, Cube, Wave, Crown). Yüz parçaları: Göz, Ağız, Gözlük. Göz kırpma animasyonu 4.3s döngü (49. yüzdede dikey 0.05'e sıkışır). Rastgele "Karıştır".
- İkonlar: 151 simge, iki biçim (Filled / Outline), 12 kategori (Menu, Navigation, Tools, Actions, Settings, Everyday, Communication, Personal, Technology, + AI/üretken). Koyu-sade çizgi stili, 34px kutuda gösterim.

## 7. Cortex projesindeki mevcut karşılıklar

| Vertex | Cortex (mevcut) |
|---|---|
| Renk tokenları | `lib/theme.dart` → `AppColors` / `ThemeColors` (light, dark + 10 tema: love, nature, behindTheSlaughter, grayscale, ocean, scarletSnow, cyberpunk, sunset, coffee, deepSpace). Şu an varsayılan açık tema. |
| Font | Inter (`assets/fonts/inter/*.ttf`, `app.dart` ThemeData `fontFamily: 'Inter'`) |
| Ölçü tokenları | `lib/design.dart` → `CortexDesign`: control 48, icon 22/16/72, radius 18, cardRadius 24, readingWidth 800, pageWidth 1120, motion 200ms |
| Tema üretici | `lib/app.dart` → `Cortex.themeFor(currentTheme)` (Material 3, `ColorScheme.fromSeed`) |
| Tema seçici | `lib/settings/sections/theme.dart` |
| Marka varlıkları | `assets/cortex.svg`, `assets/cortexlogo.png`, `assets/cortext.svg`, `assets/cortex/black.png`, `white.png` |
| İkonlar | `assets/icons/` (SVG), `assets/icons/on/`, `assets/icons/off/` |

Not: Vertex'teki `#0E1013` koyu paleti, Cortex'in `dark` temasından (`#090909` zemin, `#2C2C2C` kenar, `#7C9CFF` vurgu) farklıdır; Vertex paleti aksan rengi içermez.
