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

- `data/` ana kaynaktır. Düzenledikten sonra kökte `python3 scraper/catalog.py --bundle` ile doğrula ve `mobile/assets/` yedeğini yenile. Actions bunu her derlemede yapar.
- Uygulama önce paketli veriyi açar. Ürün listesini [GitHub üzerinden](https://raw.githubusercontent.com/Alperyl/mono-fashion-app/main/data/products.json) yeniler. İndirme veya doğrulama başarısız olursa paketli veriyi korur. GitHub Pages gerekmez.
- Doğrulanmış fotoğraflı ürünlerde **Mağazada Gör** bağlantısı harici tarayıcıda açılır. Örnek etiketli kartlar temsili ürünlerdir ve mağaza ana sayfasını açar. İnternet yoksa görsel yerine ürün çizimi gösterilir. Beden önerileri yaklaşık değerlerdir.
- **Kategoriler** içinde ürün tipini veya Tüm Ürünler seçeneğini aç. Aynı gruptaki seçimlerden birinin, farklı gruplardaki seçimlerin hepsinin eşleşmesi gerekir. Sıralama TL fiyatını kullanır. Dolar fiyatlarında yaklaşık TL karşılığı Frankfurter kuruyla hesaplanır.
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

Keşfet yalnızca mağazanın ana sayfasında veya yeni koleksiyon sayfasında bulunan stoktaki gerçek ürünleri gösterir. Kaynak her kaydın `featured_source` alanındadır. Örnek taramada Flaw Wear New Drop, Manch Yeni Gelenler, Atestudios Çok Satanlar, Giesto ve Fakemood vitrinleri doğrulandı. Aksesuarix kategori listesinden gelen ürünler kendiliğinden vitrine girmez.

Kombinler MONO önerileridir. Manch'in Complete the Look bölümü ve sweatshirt-pantolon takımları gibi mağaza örneklerinden ilham alır. Satıcıların hazır paketleri olarak sunulmaz. `styling.py` stoktaki ürünleri başlıkta belirtilen detaylarla eşleştirir ve her kapak için en az bir seçenek gerektirir. Günlük iş akışı ürünlerle kombinleri aynı commit içinde yayımlar.
