import 'dart:typed_data';

/// Implementasi non-web. ReportExportService akan menolak ekspor Excel
/// sebelum fungsi ini dipanggil ketika aplikasi berjalan di luar Web.
void downloadBytes(
  Uint8List bytes, {
  required String filename,
  required String mimeType,
}) {
  throw UnsupportedError('Unduhan Excel hanya tersedia pada Flutter Web.');
}
