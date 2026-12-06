# rental_mobil_frontend

A new Flutter project.

## Menghubungkan ke backend Rental Mobil

Frontend menyediakan daftar/login akun, daftar mobil, pemesanan, riwayat
penyewaan, dan unggah bukti pembayaran. Jalankan backend dan pastikan
`GET /api/health` berhasil sebelum menjalankan aplikasi.

```sh
flutter pub get
flutter run
```

Default alamat API untuk Android emulator adalah `http://10.0.2.2:3000/api`;
untuk web, desktop, dan iOS simulator adalah `http://localhost:3000/api`.
Untuk perangkat fisik, gunakan alamat IPv4 komputer yang menjalankan backend
(pastikan berada di jaringan yang sama):

```sh
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000/api
```

Ganti IP contoh dengan alamat komputer Anda dan izinkan koneksi ke port backend
(default `3000`) di firewall. Untuk rilis publik, gunakan endpoint HTTPS.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
