# Camera GPS

Aplikasi kamera Flutter untuk Android dan iOS yang menempelkan jam, tanggal, alamat, koordinat GPS, peta mini, dan cuaca ke setiap foto. Watermark ikut tersimpan di dalam gambar (burned-in), jadi informasinya tetap terbaca walau foto dibuka di aplikasi lain.

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/layar-kamera.jpg" width="300" alt="Layar kamera Camera GPS: tombol kembali, flash, timer, refresh GPS, dan ganti kamera di atas; panel watermark berisi peta mini, jam, tanggal, alamat, koordinat, dan cuaca di bawah; thumbnail galeri, tombol shutter, dan tombol edit di baris paling bawah.">
      <br>
      <sub>Layar kamera dengan overlay watermark</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/hasil-foto.jpg" width="300" alt="Foto hasil jepretan yang tersimpan di galeri, dengan panel watermark peta mini, jam, tanggal, alamat, koordinat, dan cuaca menyatu di bagian bawah gambar.">
      <br>
      <sub>Hasil foto di galeri, watermark sudah menyatu</sub>
    </td>
  </tr>
</table>

> [!NOTE]
> Alamat, koordinat, jam, dan peta pada kedua screenshot di atas sengaja diganti dengan data dummy. Di perangkat, nilainya diisi dari GPS dan API yang sebenarnya.

## Fitur

- Live preview kamera layar penuh, dengan pilihan kamera depan atau belakang.
- Flash Auto, On, atau Off, dan timer jepret Off, 3 detik, atau 5 detik.
- Jam `HH:mm:ss` yang berjalan tiap detik, plus tanggal berformat Indonesia (`Rab, 16/12/2026, 8:48:20 PM`).
- Alamat lengkap dari reverse geocoding: jalan, kelurahan, kecamatan, kabupaten atau kota, dan provinsi.
- Koordinat dengan 4 angka desimal, misalnya `Lat: -6.9678°, Long: 107.5554°`.
- Suhu (°C), kecepatan angin (m/s), dan kelembapan (%) dari OpenWeatherMap.
- Peta mini dengan pin merah di posisi kamera.
- Panel Edit untuk menyembunyikan peta atau cuaca, dan menambahkan catatan singkat ke watermark.
- Foto disimpan ke album GPS Camera di galeri. Setelah tersimpan, thumbnail di kiri bawah berganti ke foto terbaru.

## Cara kerja singkat

Lokasi, alamat, peta, dan cuaca hanya diambil ulang dalam tiga kondisi: saat kamera pertama dibuka, saat tombol **GPS** ditekan, atau saat perangkat berpindah lebih dari 50 meter. Jam tetap berdetak tiap detik tanpa memanggil API, jadi kuota API tidak habis selama kamera terbuka.

Sumber peta mini dipilih berurutan:

1. Google Maps Static API, kalau `GOOGLE_MAPS_STATIC_API_KEY` diisi.
2. Tile OpenStreetMap, kalau key Google kosong atau request-nya gagal. Tidak butuh API key atau billing.
3. Tile ArcGIS World Street Map, kalau OpenStreetMap tidak bisa dijangkau.
4. Kotak peta placeholder bertuliskan `Peta Offline`, kalau semuanya gagal.

Cuaca berperilaku sama: tanpa key atau tanpa internet, baris cuaca menampilkan `--°C`, `-- m/s`, dan `--%`, dan aplikasi tetap bisa memotret.

Saat shutter ditekan, foto dari kamera digabung dengan panel watermark di dalam `RepaintBoundary`, lalu dirender dengan `pixelRatio: 3.0` menjadi PNG selebar 1080 px. Tombol shutter langsung bisa ditekan lagi; proses encode dan simpan ke galeri berjalan di background, ditandai tulisan `Simpan...` di bawah thumbnail.

## Kebutuhan

- Flutter 3.50 atau lebih baru (proyek ini dibuat dengan Flutter 3.50.1 dan Dart 3.14.0).
- Android SDK Platform 37 untuk build Android.
- JDK 17 atau lebih baru.
- Xcode, kalau ingin build untuk iOS.
- HP fisik untuk menguji kamera dan GPS.

## Menjalankan proyek

1. Clone repositori dan ambil dependensinya:

   ```bash
   git clone https://github.com/dewantars/cameragps.git
   cd cameragps
   flutter pub get
   ```

2. Salin `.env.example` menjadi `.env` di root proyek, lalu isi key yang Anda punya:

   ```env
   OPENWEATHER_API_KEY=
   GOOGLE_MAPS_STATIC_API_KEY=
   ```

   Keduanya boleh dibiarkan kosong. Tanpa key, peta tetap tampil dari OpenStreetMap dan cuaca tampil sebagai `--`. Key OpenWeatherMap bisa didapat gratis tanpa kartu kredit di [home.openweathermap.org/api_keys](https://home.openweathermap.org/api_keys). Google Maps Static API mewajibkan akun billing aktif di Google Cloud.

   File `.env` sudah masuk `.gitignore`. Jangan commit file ini.

3. Sambungkan HP Android dengan USB debugging aktif, lalu jalankan:

   ```bash
   flutter run
   ```

   Setiap kali isi `.env` diubah, lakukan full restart (`R` di terminal atau jalankan ulang `flutter run`). Hot reload tidak memuat ulang file `.env`.

## Izin yang diminta

| Izin | Untuk apa |
| --- | --- |
| Kamera | Live preview dan memotret |
| Lokasi (fine dan coarse) | Koordinat, alamat, peta mini, dan cuaca |
| Galeri / penyimpanan foto | Menyimpan foto ke album GPS Camera |
| Internet | Geocoding, peta, dan cuaca |

Kalau izin kamera atau lokasi ditolak permanen, aplikasi menampilkan dialog dengan tombol **Buka Pengaturan** yang membuka halaman izin aplikasi di sistem.

## Build APK release

Build release ditandatangani dengan keystore yang dibaca dari `android/key.properties`. File ini dan file `.jks` tidak ikut di repositori, jadi setelah clone Anda perlu membuat keystore sendiri:

```bash
keytool -genkey -v -keystore android/app/upload-keystore.jks -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Lalu buat `android/key.properties`:

```properties
storePassword=<password keystore>
keyPassword=<password key>
keyAlias=upload
storeFile=upload-keystore.jks
```

Kalau `key.properties` tidak ada, Gradle memakai debug key supaya build tetap jalan. APK seperti itu cukup untuk dicoba sendiri, tapi tidak bisa dipakai untuk memperbarui aplikasi yang sudah terpasang dari keystore release.

Build APK:

```bash
# satu APK untuk semua perangkat
flutter build apk --release

# APK terpisah per arsitektur CPU, ukurannya lebih kecil
flutter build apk --release --split-per-abi
```

Hasilnya ada di `build/app/outputs/flutter-apk/`. Untuk HP Android 64-bit, pilih `app-arm64-v8a-release.apk`.

> [!WARNING]
> Simpan cadangan `upload-keystore.jks` dan `key.properties` di tempat aman. Kalau keystore hilang, aplikasi dengan ID `id.dewanta.cameragps` tidak bisa diperbarui lagi dengan tanda tangan yang sama.

## Struktur folder

```text
lib/
├── main.dart                   memuat .env, locale id_ID, dan tema
├── core/config/                konstanta aplikasi dan akses .env
├── models/                     data lokasi, cuaca, watermark, dan foto
├── services/                   izin, GPS, geocoding, cuaca, peta, simpan foto
├── widgets/                    top bar, bottom bar, watermark, peta mini, dialog
└── screens/                    layar kamera dan layar preview foto
test/                           unit dan widget test
assets/icon/                    sumber ikon aplikasi
docs/screenshots/               gambar untuk README
```

## Test

```bash
flutter analyze
flutter test
```

Test mencakup fallback saat API key kosong atau jaringan mati, aturan jarak 50 meter, konversi koordinat ke tile peta, format alamat dan koordinat, serta tampilan panel watermark.

## Package utama

[camera](https://pub.dev/packages/camera), [geolocator](https://pub.dev/packages/geolocator), [geocoding](https://pub.dev/packages/geocoding), [http](https://pub.dev/packages/http), [intl](https://pub.dev/packages/intl), [flutter_dotenv](https://pub.dev/packages/flutter_dotenv), [gal](https://pub.dev/packages/gal), [permission_handler](https://pub.dev/packages/permission_handler), dan [path_provider](https://pub.dev/packages/path_provider).

## Atribusi peta

Peta gratis memakai tile dari © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) dan, sebagai cadangan, Esri ArcGIS World Street Map. Label `© OSM` tampil di pojok peta mini saat tile OpenStreetMap dipakai. Tile OpenStreetMap punya [kebijakan penggunaan](https://operations.osmfoundation.org/policies/tiles/) sendiri. Untuk aplikasi dengan banyak pengguna, sebaiknya pakai penyedia tile berbayar atau server tile sendiri.
