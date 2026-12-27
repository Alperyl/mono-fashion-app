# MONO

Türkiye için Türkçe Flutter moda kataloğu. On mağaza, kategoriye göre filtrelenebilen bir katalog ve 24 hazır kombin içerir. Ürün silüetleri cihazda çizilir. Veritabanı veya ücretli servis gerekmez.

## APK indir

1. Projeyi GitHub'a gönderdiğinde **Actions → MONO Android APK** otomatik çalışır. Varsayılan dalda iş akışı varsa **Run workflow** ile elle de başlatabilirsin.
2. GitHub hesabınla başarılı çalışmayı aç. Alttaki **Artifacts** bölümünden **MONO-release** veya **MONO-debug** arşivini indir.
3. ZIP'i çıkar ve içindeki APK'yı Android cihazında aç. Android sorarsa yalnızca güvendiğin kaynak için yükleme izni ver.

Her iki paket deneme amaçlıdır. Release derlemesi de geçici hata ayıklama anahtarıyla imzalanır. Farklı çalışmalardan gelen paketlerin imzaları değişebilir. Kaldırıp yeniden kurmak yerel kayıtları siler. Mağazada dağıtım için kalıcı imzalama gerekir.

## Yerel geliştirme

Flutter 3.50.4 kararlı sürümü, JDK 17, Android SDK 36 ve Python 3.10+ kullan. Android alt sınırı Flutter şablonundan gelir (API 24). Flutter gerekli Gradle başlatıcı dosyalarını ilk derlemede oluşturur.

```sh
python3 scraper/catalog.py --bundle
cd mobile
flutter doctor -v
flutter pub get
flutter analyze
flutter test
flutter run
# APK üretmek için
flutter build apk --release
```

Çıktı `mobile/build/app/outputs/flutter-apk/app-release.apk` konumundadır.

## Katalog ve kullanım

- Erkek ve Kadın filtreleri Unisex ürünleri de gösterir. Unisex tek başına seçildiğinde sadece bu ürünler listelenir.

- Mağazalara bağlanmadan kategori değişikliklerini görmek için depo kökünde `python3 -m scraper.recategorize --dry-run` çalıştır. `python3 -m scraper.recategorize` değişiklikleri uygular, kombinleri, sıkıştırılmış kataloğu, manifesti ve mobil yedeği günceller. Çevrimdışı işlem yalnızca kayıtta bulunan bilgileri kullanır. Mağazanın ürün tipi ve kategori yolu günlük taramada ayrıca değerlendirilir.
- `data/` ana kaynaktır. Düzenledikten sonra kökte `python3 scraper/catalog.py --bundle` ile doğrula ve `mobile/assets/` yedeğini yenile. Actions bunu her derlemede yapar.
- KOLEKT 1.2 açılışta son doğrulanmış kataloğu, yoksa paketli yedeği gösterir. Arka planda `data/manifest.json` dosyasını kontrol eder. SHA-256 aynıysa tekrar katalog indirmez. Değiştiyse `products.json.gz` ile marka ve kombin listelerini indirir. Gzip kullanılamazsa `products.json` dosyasını dener. Doğrulanamayan güncelleme yerel kataloğun üzerine yazılmaz.
- `python3 scraper/catalog.py --bundle` doğrulamadan sonra sıkıştırılmış dosyayı ve manifesti de üretir. Güncellemelerde üç ürün dosyasını ve ilgili marka/kombin listelerini birlikte yayımla.
- Doğrulanmış fotoğraflı ürünlerde **Mağazada Gör** bağlantısı harici tarayıcıda açılır. Uygulama yalnızca ürün ve fotoğraf bağlantısı bulunan kayıtları gösterir. Beden önerileri yaklaşık değerlerdir.
- **Kategoriler** içinde ürün tipini veya Tüm Ürünler seçeneğini aç. Aynı gruptaki seçimlerden birinin, farklı gruplardaki seçimlerin hepsinin eşleşmesi gerekir. Sıralama TL fiyatını kullanır. Aksesuarix için Türkiye oturumu açılır ve doğrudan TL satış fiyatı alınır. Ülke veya para birimi doğrulanamazsa mağazanın önceki kataloğu korunur. Gerekirse yalnızca bu mağaza için `AKSESUARIX_PROXY_URL` ortam değişkenini veya aynı adlı GitHub Actions sırrını tanımla.
- Ara sekmesinde “baggy”, “geniş paça” veya “half zip” dene. Ürüne dokunarak muadilleri gör ve stüdyoya ekle. Hazır kombinlerde fotoğrafa dokunarak aynı tür, kalıp, yaka ve detay grubunun stoktaki alternatiflerini aç. Kapaklar Türkçe ürün adına göre sıralanır. Belirtilmemiş özellikler yalnızca diğer belirtilmemiş değerlerle eşleşir.
- Favoriler, kombinler ve beden profili cihazda kalır. Ürün kimliklerini güncellemelerde koru. Fiyat ve stok karşılaştırması başarılı çevrimiçi yenilemede yapılır. Arka plan bildirimleri henüz yoktur.

## Günlük mağaza kataloğu

Actions her gün Türkiye saatiyle 07.17’de veya **Run workflow** ile çalışır. Botun main dalına yazma yetkisi gerekir. Bot ürün listesini ve paket yedeğini beraber kaydeder. Bu işlem yeni APK gerektirmez.

Python 3.12 ile depo kökünde çalıştırabilirsin.

```sh
python -m pip install -r scraper/requirements.txt
python -m unittest discover -s scraper
python scraper/sources.py
python scraper/styling.py
python scraper/catalog.py --bundle
```

Manch Collection, Atestudios, Giesto ve Fakemood için Shopify akışı 250 kayıtlık sayfalarda ilk boş cevaba kadar okunur. Flaw Wear (Ticimax) ve VOIDTR (ikas) için ürün haritalarındaki tüm adresler taranır. VOIDTR fiyat ve stok bilgisi, ürün sayfasındaki varyant kimliği üzerinden beden ve renkle eşleştirilir. Aksesuarix erkek ve kadın listelerinde son sayfa bağlantısı izlenir. Siteye göre istek aralığı 0,35 saniyedir. Aksesuarix için yayımlanan 30 saniyelik bekleme kullanılır.

Tek mağazayı yenilemek için `python scraper/sources.py 4` kullanılabilir. Sayı `data/brands.json` içindeki marka kimliğidir. Ardından kombinleri ve paket yedeğini yeniden üret. Rapor, ham kayıtları, stoksuz ve hatalı kayıtları ve kaydedilen sayıyı mağaza bazında gösterir. Kaynak okunamazsa ilgili mağazanın önceki kayıtları korunur.

Stok bilgisi kesin olmayan ürünler listede kalır. Fiyat, görsel ve stok mağaza verisinden gelir. Tüm fotoğraflar ayrı ayrı indirilmez. Sipariş öncesinde mağazadan doğrula.

## Keşfet ve kombin kaynakları

Keşfet, mağazanın New Drop, yeni sezon ve popüler ürün koleksiyonlarından eşleşen ürünleri gösterir. Her ürünün kaynak bağlantısı `featured_source`, bölüm türü `featured_kind` alanındadır. Keşfet'te markaya dokunarak ilgili bölüme gidebilir, üç sıralı ürün listesini yatay kaydırabilirsin. Kategorilerde aynı amblemler marka filtresini değiştirir.

Kombinler MONO önerileridir. Manch'in Complete the Look bölümü ve sweatshirt-pantolon takımları gibi mağaza örneklerinden ilham alır. Satıcıların hazır paketleri olarak sunulmaz. `styling.py` stoktaki ürünleri başlıkta belirtilen detaylarla eşleştirir ve her kapak için en az bir seçenek gerektirir. Günlük iş akışı ürünlerle kombinleri aynı commit içinde yayımlar.
