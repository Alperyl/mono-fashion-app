# MONO

Türkiye için Türkçe Flutter moda kataloğu. Dokuz mağaza, dokuz kesim, 90 örnek ürün ve üç hazır kombin içerir. Ürün silüetleri cihazda çizilir. Veritabanı veya ücretli servis gerekmez.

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

- `data/` ana kaynaktır. Düzenledikten sonra kökte `python3 scraper/catalog.py --bundle` ile doğrula ve `mobile/assets/` yedeğini yenile. Actions bunu her derlemede yapar.
- Çevrimiçi güncellemeler için GitHub **Settings → Pages → Deploy from a branch** altında `main` ve `/(root)` seç. Bu seçenek depo kökünü yayımlar. Yalnızca herkese açık olabilecek dosyalar kullan. Uygulama önce paketli veriyi gösterir, ardından `https://alperyl.github.io/mono-fashion-app/data/` altındaki üç JSON dosyasını birlikte yükler. Erişim veya veri hatasında yerel katalog kalır.
- Fiyatlar, stoklar, ürünler ve beden katsayıları temsili. Mağaza adreslerini canlı kullanımdan önce doğrula. Ürünlerin `url` alanına gerçek HTTPS bağlantısını ekle. Alan boşken mağaza ana sayfası açılır. Sepet yoktur.
- Ara sekmesinde “baggy”, “geniş paça” veya “half zip” dene. Ürüne dokunarak muadilleri gör ve stüdyoya ekle. Hazır kombinlerde çift ok aynı kategori, renk ve kesimde stokta bulunan başka markaya geçer.
- Favoriler, kombinler ve beden profili cihazda kalır. Ürün kimliklerini güncellemelerde koru. Fiyat ve stok karşılaştırması başarılı çevrimiçi yenilemede yapılır. Arka plan bildirimleri henüz yoktur.
- `scraper/catalog.py` içindeki Flaw Wear ve Manch Collection bağlantı noktaları ileride izinli veri kaynaklarıyla doldurulacak. Şimdilik canlı veri çekmez.
