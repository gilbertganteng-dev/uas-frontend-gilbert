# Perubahan KosFinance

- Katalog menampilkan identitas dan tanggal sewa sesuai hak akses. Booking dengan harga yang sudah berubah meminta persetujuan ulang. Kalender formulir sewa mengikuti aturan akhir bulan di server.
- Booking kedaluwarsa masuk riwayat. Pengingat pembayaran dan permintaan perpanjangan memakai status tagihan yang masih aktif.
- Pencatatan tunai oleh admin bersifat atomik. Dua klik pada tagihan tunai yang sama menghasilkan satu pemasukan. Periode tagihan manual dan scheduler memeriksa cakupan sewa yang sudah ditagihkan.
- Pemrosesan OTP dan pembaruan status keluhan menggunakan transaksi. Seeder menjaga akun dan kata sandi lama.
- UI dashboard menampilkan saldo atau status hunian, navigasi samping pada layar lebar, dan menu lipat pada ponsel. Formulir dibatasi lebarnya pada desktop. Direktori penghuni mendukung pencarian dan transaksi manual memiliki menu edit serta arsip.
- Harga booking ditampilkan setelah respons penawaran dari server. Setelah penyimpanan berhasil, kegagalan memuat ulang menampilkan tindakan muat ulang sehingga pengguna tidak perlu mengirim transaksi kembali.
- Nomor rekening dan gambar QRIS diatur saat build. Petunjuk pemasangan, akun admin dan scheduler terdapat di README masing-masing proyek.


## Penyempurnaan Desember 2026

- Admin dapat membuat tipe kamar baru melalui API terproteksi admin; fasilitas kamar disimpan sebagai daftar dan kompatibel dengan AC/WC dalam pada data lama.
- Katalog mendukung filter gabungan AC, WC dalam/luar, dapur, internet, dan Netflix.
- Pembayaran QRIS dan transfer memiliki mode simulasi yang ditandai jelas; QRIS simulasi tidak dapat dipindai dan rekening dummy bukan tujuan transfer nyata.
- Scheduler melepaskan penempatan ketika masa sewa berakhir atau tagihan bulanan unpaid melewati jatuh tempo satu hari. Tagihan historis tidak dihapus dan perpanjangan yang masih diproses menahan pelepasan.
- Analitik menyertakan riwayat mantan penghuni berdasarkan ID akun, serta memisahkan pembayaran terlambat terverifikasi, tunggakan unpaid, dan pengajuan pending.

frontent (langkah 2)
flutter run -d chrome --web-hostname=localhost --web-port=61481 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1

backened (langkah 1)
php artisan serve --host=127.0.0.1 --port=8000

cd C:\KosFinance_Uas_Gilbert_2023130012\Backend_Kosan
php artisan schedule:work