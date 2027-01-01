# Songlog'u Google Play'e çıkarmak

Play Console'da doldurulacak her şey, uygulamadaki gerçek duruma göre hazırlandı (9 Aralık 2026). Görseller bu
klasörde, herkese açık sayfalar `site/public` içinde (`python site/build_site.py` ile metinlerden üretilir).

## 1. Hazır olanlar

| Ne | Durum |
| --- | --- |
| Paket adı | `com.songlog.app` |
| Hedef API | 36 (Play'in 31 Ağustos 2026'dan beri istediği seviye) |
| Yükleme paketi | `flutter build appbundle --release --dart-define-from-file=config.json` ile `mobile/build/app/outputs/bundle/release/app-release.aab` |
| Yükleme anahtarı | `%USERPROFILE%\.songlog\songlog-upload.jks`, şifresi `mobile/android/key.properties` içinde. İkisi de git dışında. Bir şifre yöneticisine ve bir yedeğe kopyala. Kaybolursa Play'den yükleme anahtarı sıfırlama istenebilir, ama uğraştırır. |
| Uygulama imzalama | Play App Signing açık kalsın (varsayılan). Play, kullanıcılara giden paketi kendi anahtarıyla imzalar. |
| Sürüm | `mobile/pubspec.yaml` içinde `1.0.0+1`. Her yüklemede `+` sonrası sayı bir artmalı. |
| Hesap silme | Uygulamada Hesap → Verilerin ve hesabın. Web: `delete.html`. |
| Gizlilik | Uygulamada aynı bölümde. Web: `privacy.html`. |
| İzin açıklaması | Bildirim erişimi istenmeden önce, ne okunduğunu ve nereye gittiğini söyleyen pencere çıkıyor. |

Telefona elle kurulan APK bilerek eski (debug) anahtarla imzalı kalıyor, çünkü telefondaki uygulamanın üstüne
kurulabilmesi gerekiyor. Play'den indirilen sürüm başka anahtarla gelir. Telefonda Play sürümüne geçerken uygulamayı
bir kez kaldırmak gerekir. Önce dinlemelerin buluta gittiğinden emin ol.

## 2. Herkese açık sayfalar

Play, gizlilik politikası ve hesap silme için çalışan bir web adresi istiyor. `site/public` klasörü olduğu gibi
herhangi bir statik sunucuya konabilir. Önerilen yol ücretsiz GitHub Pages: ayrı ve herkese açık bir depo
(örneğin `songlog-site`), içine `site/public` içeriği. Kod deposu gizli kalır.

Adresler (GitHub Pages ile, kullanıcı adı Xendoksia):

- Gizlilik: `https://xendoksia.github.io/songlog-site/privacy.html`
- Hesap silme: `https://xendoksia.github.io/songlog-site/delete.html`
- Koşullar: `https://xendoksia.github.io/songlog-site/terms.html`

## 3. Mağaza girişi

**Uygulama adı (30 karakter)**

- TR: `Songlog: Müzik İstatistikleri`
- EN: `Songlog: Music Stats`

**Kısa açıklama (80 karakter)**

- TR: `Dinlediğin müziği kaydet, istatistiklerini ve aylık özetlerini gör.`
- EN: `Record what you play and see your stats, monthly summaries and friends.`

**Uzun açıklama (TR)**

```
Songlog, telefonda ve bilgisayarda dinlediğin müziği kaydeder ve sana ait istatistiklere çevirir.

• Haftalık, aylık, yıllık ve tüm zamanların en çok dinlenen şarkıları, sanatçıları ve albümleri
• Her ayın başında hikâye biçiminde aylık özet, yılın sonunda yıllık özet
• Şarkı ve sanatçı sayfaları: dinleme eğrisi, sıralama yolculuğu, günün saatleri
• Keşfet: dinlediklerine göre hiç dinlemediğin sanatçı ve şarkı önerileri
• Arkadaşlar: uyum puanı, karşılaştırma, haftanın kürsüsü ve şu an ne dinlediği
• Bilgisayar uygulamasıyla eşitleme: iki cihazdaki dinlemeler tek hesapta
• Spotify'dan indirdiğin dinleme geçmişini içe aktarma (Premium)

Windows uygulaması: https://xendoksia.github.io/songlog-site/

Spotify, YouTube Music, Apple Music, Deezer ve diğer müzik uygulamalarıyla çalışır. Songlog bu servislerle bağlantılı değildir ve onlar tarafından onaylanmamıştır.
Dinlemeler telefonun medya bilgisinden kaydedilir, bunun için bildirim erişimi istenir ve yalnızca çalan şarkının
bilgisi okunur. Hangi uygulamaların kaydedileceğini sen seçersin.
```

**Uzun açıklama (EN)**

```
Songlog records the music you play on your phone and computer and turns it into statistics of your own.

• Top tracks, artists and albums of the week, month, year and all time
• A story-style summary at the start of every month and a yearly one at the end of the year
• Track and artist pages: listening curve, rank journey, hours of the day
• Discover: artists and songs you never played, suggested from what you play
• Friends: match score, comparison, the week's podium and what they play now
• Sync with the desktop app: plays from both devices in one account
• Import the listening history you download from Spotify (Premium)

Windows app: https://xendoksia.github.io/songlog-site/

Works with Spotify, YouTube Music, Apple Music, Deezer and other music apps. Songlog is not affiliated with or endorsed by them. Plays are recorded from the
phone's media information. For this the app asks for notification access and reads only the song that is playing.
```

**Görseller**

- Simge: `store/icon-512.png`
- Tanıtım görseli: `store/feature-1024x500.png`
- Telefon ekran görüntüleri: 2 ile 8 arası. Play en uzun kenarın kısa kenarın iki katını geçmemesini istiyor.
  Telefonun ekranı 1080×2400 olduğu için görüntüler 1080×2160'a kırpılmalı (üstteki durum çubuğu kesilir).
  Gerçek kapak ve gerçek sanatçı gösterilmez (kapak kuralı), bu yüzden demo hesabıyla çekilir:
  1. Ayrı bir e-posta ile yeni bir Songlog hesabı aç.
  2. `python tools/demo_data.py <klasör>` ile demo geçmişi üret, masaüstünü o klasörle aç
     (`PLAYLIST_TRACKER_DATA_DIR=<klasör>`), demo hesabıyla giriş yap: eşitleme dinlemeleri hesaba gönderir.
  3. Telefonda bu hesapla giriş yap (gerçek hesaptan çıkmak gerekir, sonra geri girilir) ve çek.
     Uydurma albümlerin kapakları kataloglarda yok, telefonda baş harf görünür.
  Çekim listesi: 1 İstatistik (Ay), 2 şarkı sayfası, 3 aylık özetin bir slaytı, 4 Keşfet, 5 paylaşım kartı
  (Kapaklar), 6 Arkadaşlar (ikinci bir demo hesapla), 7 bir düzen (Synthwave ya da Kaset), 8 ana ekran widget'ı.

**Kategori**: Müzik ve Ses. **İletişim e-postası**: deniz200214@gmail.com.

## 4. Uygulama içeriği formları

**Gizlilik politikası**: `privacy.html` adresi.

**Uygulamaya erişim**: Giriş gerekiyor. İnceleme ekibine not:

```
Giriş ekranında iki onay kutusunu işaretleyip herhangi bir Google hesabıyla ya da e-posta adresinize gelen
6 haneli kodla giriş yapabilirsiniz. Yeni hesap ilk girişte açılır. Dinleme kaydı için telefonda bir müzik uygulaması (Spotify, YouTube Music...) ve bildirim erişimi gerekir. Kayıt olmadan da
istatistik ekranları boş olarak görülebilir.

Tick the two boxes on the login screen and log in with any Google account, or with the 6 digit code sent to your
e-mail address. An account is created on the first login. Recording plays needs a music app (Spotify, YouTube Music...) and notification access on the phone.
```

**Reklamlar**: Evet (ücretsiz planda İstatistik'te tek bir yerel reklam kartı, Google AdMob, Premium'da yok).
AdMob'da uygulama ve yerel (native) reklam birimi açılınca kimlikler `mobile/config.json`'a yazılır:
`ADMOB_APP_ID` (ca-app-pub-...~...) ve `ADMOB_NATIVE_ID` (ca-app-pub-.../...). Yazılmazsa Google'ın test
kimlikleri kullanılır ve yalnız test reklamı çıkar. AdMob'da Gizlilik ve mesajlaşma → GDPR mesajını oluştur,
yoksa Avrupa'daki kullanıcılara onay penceresi çıkmaz ve reklam istenmez. Uygulamayı Play'deki kaydına bağla.
`app-ads.txt` alan adının KÖKÜNDE olmalı (`https://xendoksia.github.io/app-ads.txt`), `/songlog-site/` altında
aranmaz. Bunun için masaüstünde `xendoksia.github.io` klasörü hazır (app-ads.txt ve Songlog sitesine yönlendirme,
ilk commit yapıldı): GitHub'da `Xendoksia.github.io` adlı herkese açık depoyu aç, Pages'i `main` kökünden aç,
klasörü push et. Play'deki "Web sitesi" alanına `https://xendoksia.github.io` yaz, AdMob bu alan adına bakar.

**İçerik derecelendirmesi (IARC)**: Kategori "Diğer" ya da müzik uygulaması. Kullanıcılar etkileşir: Evet
(kullanıcı adı, arkadaşlık, hazır tepkiler, mesajlaşma yok). Konum paylaşımı: Hayır. Dijital satın alma: Evet.
Şiddet, cinsellik, kumar: Hayır.

**Hedef kitle**: 13-15, 16-17 ve 18+. 13 yaş altı seçilmemeli (koşullarda 13 yaş sınırı var).

**Veri güvenliği (Data safety)**

| Veri türü | Toplanıyor | Paylaşılıyor | Amaç | Zorunlu mu |
| --- | --- | --- | --- | --- |
| Kişisel bilgi: e-posta adresi | Evet | Hayır | Hesap yönetimi | Zorunlu |
| Kişisel bilgi: ad | Evet | Hayır | Hesap yönetimi, uygulama işlevi | İsteğe bağlı (Google'dan gelir) |
| Kişisel bilgi: kullanıcı kimlikleri | Evet | Hayır | Hesap yönetimi, uygulama işlevi | Zorunlu |
| Finansal bilgi: satın alma geçmişi | Evet | Hayır | Uygulama işlevi | İsteğe bağlı |
| Uygulama etkinliği: diğer işlemler (dinleme geçmişi) | Evet | Hayır | Uygulama işlevi, kişiselleştirme | Zorunlu |
| Uygulama etkinliği: diğer kullanıcı içeriği (arkadaş profili, tepkiler) | Evet | Hayır | Uygulama işlevi | İsteğe bağlı |
| Cihaz kimlikleri (uygulamanın cihaza verdiği kimlik) | Evet | Hayır | Uygulama işlevi | Zorunlu |
| Cihaz kimlikleri (reklam kimliği, AdMob) | Evet | Evet (Google) | Reklam | Zorunlu (ücretsiz planda) |
| Uygulama etkinliği: uygulama etkileşimleri (reklam gösterimi ve dokunma, AdMob) | Evet | Evet (Google) | Reklam, sahtekarlık önleme | Zorunlu (ücretsiz planda) |
| Konum: yaklaşık konum (IP adresinden, AdMob) | Evet | Evet (Google) | Reklam | Zorunlu (ücretsiz planda) |

AdMob satırları Google'ın kendi "Data disclosure" sayfasına göre. Reklam kimliği izni
(`com.google.android.gms.permission.AD_ID`) paketle gelir, Console'daki "Reklam kimliği" sorusuna Evet ve amaç
"Reklam" işaretlenir.

- Veriler aktarım sırasında şifreleniyor mu: **Evet** (HTTPS).
- Kullanıcı verilerinin silinmesini isteyebilir mi: **Evet**, uygulamadan ve `delete.html` adresinden.
- "Paylaşılıyor" sütunu Hayır, çünkü Supabase ve Google hizmet sağlayıcı olarak işliyor. Arkadaşlara gösterilen
  özet, kullanıcının kendi isteğiyle açtığı bir paylaşım. Kapak, tür ve yeni çıkanları bulmak için MusicBrainz,
  ListenBrainz, Wikidata, Wikimedia Commons ve Cover Art Archive'a yalnızca şarkı, albüm ve sanatçı adı gidiyor,
  hesapla ilgili bir bilgi gitmiyor. Bunu "paylaşım" sayıp
  saymamak bir yorum konusu. Temkinli olmak istersen "Uygulama etkinliği" için paylaşımı Evet işaretle.

**Hükümet uygulaması, haber, sağlık, finans**: Hayır.

## 5. Premium (Google Play faturalandırma)

Console'da Para kazanma → Ürünler:

- Abonelik `songlog_premium`: temel planlar `monthly` ve `yearly`, yıllık planda `trial-3d` kimlikli 3 günlük ücretsiz
  deneme teklifi.
- Ömür boyu ürün yok (2027-01-01'de bütün tekliflerden çıkarıldı), `songlog_lifetime` oluşturulmaz.

Sunucu tarafında Supabase Edge Function gizli ayarları gerekiyor: `PLAY_PACKAGE=com.songlog.app`,
`PLAY_SERVICE_ACCOUNT` (Play Console'a bağlı Google Cloud hizmet hesabının JSON'u, "Finansal verileri görüntüle" ve
"Siparişleri yönet" izinli) ve `PLAY_NOTIFY_SECRET` (Pub/Sub itme aboneliğinin adresine eklenen gizli değer).
Gerçek zamanlı bildirimler için Pub/Sub konusu Console'da Para kazanma ayarlarına yazılır.

Ödeme alabilmek için Console'da bir ödeme profili (merchant) açılmış olmalı.

## 6. Yayın sırası

1. Geliştirici hesabı (tek seferlik 25 $) ve kimlik doğrulama.
2. Sayfaları yayınla (bölüm 2), adresleri formlara yaz.
3. Uygulama içeriği formları (bölüm 4) ve mağaza girişi (bölüm 3).
4. Ürünler (bölüm 5).
5. Önce **Dahili test** kanalına AAB yükle, kendi hesabınla Play'den kur ve dene (giriş, onay, satın alma test kartı).
6. 13 Kasım 2023'ten sonra açılan kişisel geliştirici hesaplarında Google üretimden önce **kapalı test** istiyor:
   en az 12 test kullanıcısı, başvurudan önceki 14 gün boyunca kesintisiz katılmış olmalı. 2026'da test
   kullanıcılarının uygulamayı gerçekten kullanıp kullanmadığı da denetleniyor. Arkadaşlarından 12 kişi topla ve
   uygulamayı açıp kullanmalarını iste. Kurum hesabı bu şarttan muaf, ama D-U-N-S numarası ister.
7. Kapalı test bitince üretim başvurusu.
