# KosFinance · Flutter Web

Aplikasi untuk tamu, penghuni, dan pengelola kos. Paket ini diuji dengan Flutter 3.47.3 dan Dart 3.13.3. Jalankan API Laravel dari arsip pendamping terlebih dahulu.

## Menjalankan di Chrome

Dari folder yang memuat `pubspec.yaml`, jalankan perintah berikut.

```powershell
flutter pub get
flutter run -d chrome --web-hostname=localhost --web-port=61481 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

Jika memakai virtual host Laragon, isi `API_BASE_URL` dengan alamat API Anda. Document root Laravel mengarah ke folder `public`. Origin frontend (termasuk port) harus tercantum dalam `CORS_ALLOWED_ORIGINS` di backend.

## Data pembayaran

Pembayaran tunai tersedia sejak pemasangan. Mode bawaan adalah simulasi: QRIS menampilkan penanda visual yang tidak dapat dipindai dan transfer memakai rekening dummy `000000000000`. Tidak ada uang sungguhan yang dipindahkan. Untuk integrasi pembayaran sungguhan, nonaktifkan simulasi dan tetapkan opsi berikut melalui `--dart-define=NAMA=NILAI` pada perintah run atau build. Pada PowerShell, bungkus seluruh argumen dalam tanda kutip bila nilainya mengandung spasi. Gunakan data yang memang boleh tampil ke penghuni.

| Opsi | Nilai yang digunakan aplikasi |
| --- | --- |
| `PAYMENT_SIMULATION` | `true` untuk simulasi (bawaan); `false` untuk konfigurasi pembayaran nyata |
| `OWNER_PHONE` | Nomor WhatsApp pengelola kos |
| `BANK_ACCOUNT_NAME` | Nama bank dan pemilik rekening |
| `BANK_ACCOUNT_NUMBER` | Nomor rekening sebagai teks sehingga nol di awal terjaga |
| `QRIS_IMAGE_URL` | URL HTTPS ke gambar QRIS resmi pengelola yang dapat dimuat oleh browser |

Transfer ditampilkan ketika kedua nilai rekening sudah diisi. QRIS ditampilkan ketika URL HTTPS diisi. Aplikasi mencatat pengajuan pembayaran yang kemudian diverifikasi admin.

## Tenggat pembayaran di dashboard

Panel Pembayaran penghuni dan angka tagihan pada dashboard admin menampilkan tagihan belum dibayar dan pengajuan yang masih dalam tenggat. Booking mengikuti jam batas dari API. Tagihan bertanggal tetap tampil sepanjang tanggal jatuh tempo menurut zona penagihan server. Panel diperbarui saat tenggat tiba dan ketika tab dibuka kembali.

Seluruh tagihan dapat ditelusuri di **Iuran Saya** atau **Iuran & Reminder**. Pada daftar yang dibuka dari dashboard admin, lepaskan filter **Dalam tenggat** untuk memeriksa pengajuan yang lebih lama. Pembayaran iuran biasa yang terlambat dapat diproses di sana. Peraturan pelepasan kamar booking tetap dijalankan oleh scheduler Laravel.

## Fitur

- Katalog menampilkan total satu bulan beserta rincian sewa setelah diskon tipe, listrik, dan air. Cari tipe atau nomor kamar dan gabungkan batas anggaran, ketersediaan, AC, serta WC dalam. Promo durasi dan voucher dihitung saat booking.
- Dari dashboard admin, buka **Perlu Konfirmasi**, **Kamar Kosong**, atau jumlah tagihan belum dibayar untuk melihat daftar sesuai pilihan. Di daftar iuran, cari nama penghuni, kamar, atau nomor tagihan seperti `#91`.
- Antrean konfirmasi mendahulukan waktu pengajuan paling awal. Tagihan lama tanpa waktu pengajuan tetap dapat diperiksa di akhir antrean. Tagihan belum dibayar diurutkan menurut tenggat. Detail pemeriksaan mencantumkan nomor tagihan dan waktu pengajuan jika tersedia.

- Lonceng menampilkan hanya notifikasi belum dibaca dan angka badge yang sesuai.
- Tab **Riwayat** menampilkan notifikasi yang sudah dibaca. Status tersimpan per akun di server, bukan hanya pada perangkat.
- Membuka notifikasi menampilkan pesan lengkap dan menyimpan status baca. Notifikasi admin dapat membuka halaman terkait.
- **Tandai semua dibaca** memindahkan notifikasi ke riwayat; kegagalan API menampilkan pesan dan mempertahankan status yang belum berhasil diperbarui.
- Pengumuman tetap tersedia pada menu **Pengumuman & Peraturan**.
- Dashboard admin menampilkan ringkasan ketepatan pembayaran. Menu **Analisis Pembayaran** menyediakan filter bulan akhir, rentang 3/6/12/24 bulan, dan batas mendekati jatuh tempo.
- Batas bawaan: **H-3 sampai hari jatuh tempo**, inklusif.
- Grafik bulanan seluruh penghuni dan grafik individual, pencarian nama/ID, frekuensi terlambat, frekuensi mendekati jatuh tempo, persentase, rata-rata, serta keterlambatan terlama.
- Tunggakan saat ini dan pengajuan pending dipisahkan. Grafik hanya menghitung pembayaran yang sudah disetujui admin.
- Pembayaran lama tanpa waktu pengajuan ditandai tidak diketahui. Dasar statistik dan batasannya dijelaskan dalam README backend.
- Cache pribadi dibersihkan saat logout; respons sinkronisasi dari sesi sebelumnya diabaikan.
- Tampilan tanggal/jam notifikasi mengikuti zona waktu perangkat.

## Pengujian dan build

```powershell
flutter analyze
flutter test
flutter build web --release --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

Ganti alamat API sesuai server tujuan saat membuat build distribusi. Target yang disertakan adalah Flutter Web JavaScript. Tes mencakup pengaitan kamar, riwayat notifikasi, analitik, formulir login pada dua lebar layar, serta respons harga yang tiba tidak berurutan.


### Kategori dan fasilitas kamar
Admin dapat menambah jenis kamar langsung dari halaman **Kamar & Harga (Admin)**. Fasilitas yang tersedia: AC, WC Dalam, WC Luar, Dapur, Internet, dan Netflix. Calon penghuni dapat memilih beberapa filter sekaligus; katalog hanya menampilkan tipe kamar yang memiliki semua fasilitas terpilih.
