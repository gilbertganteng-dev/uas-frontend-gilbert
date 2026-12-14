import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../services/api_service.dart';
import '../../widgets/workspace_page.dart';

class ResidentReviewsPage extends StatefulWidget {
  const ResidentReviewsPage({super.key});

  @override
  State<ResidentReviewsPage> createState() => _ResidentReviewsPageState();
}

class _ResidentReviewsPageState extends State<ResidentReviewsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  int? _savingRoomTypeId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final response = await ApiService.get('room-reviews/eligible');
      final rows = response['data'];
      if (!mounted) return;
      setState(() {
        _items = rows is List
            ? rows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList()
            : [];
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _error = 'Daftar ulasan gagal dimuat. Periksa koneksi server.'; _loading = false; });
    }
  }

  Future<void> _editReview(Map<String, dynamic> item) async {
    final roomTypeId = int.tryParse((item['room_type_id'] ?? '').toString());
    if (roomTypeId == null || _savingRoomTypeId != null) return;

    var rating = int.tryParse((item['rating'] ?? 5).toString()) ?? 5;
    final comment = TextEditingController(text: (item['comment'] ?? '').toString());
    final formKey = GlobalKey<FormState>();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text(item['has_reviewed'] == true ? 'Ubah Ulasan' : 'Tulis Ulasan'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Bagaimana pengalaman kamu di ${item['room_type_name'] ?? 'tipe kamar ini'}?'),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: List.generate(5, (index) => IconButton(
                    tooltip: '${index + 1} bintang',
                    onPressed: () => setDialog(() => rating = index + 1),
                    icon: Icon(index < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: Colors.amber, size: 32),
                  )),
                ),
                TextFormField(
                  controller: comment,
                  maxLines: 4,
                  minLines: 3,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Alasan / pengalaman (wajib)',
                    hintText: 'Ceritakan kebersihan, fasilitas, kenyamanan, atau pengalaman selama tinggal.',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  validator: (value) => (value ?? '').trim().length < 5
                      ? 'Tulis alasan minimal 5 karakter.' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() == true) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Kirim Ulasan'),
            ),
          ],
        ),
      ),
    );

    if (submitted != true || !mounted) { comment.dispose(); return; }
    setState(() => _savingRoomTypeId = roomTypeId);
    try {
      await ApiService.post('room-reviews', {
        'room_type_id': roomTypeId,
        'rating': rating,
        'comment': comment.text.trim(),
      });
      await _load();
      if (mounted) showMessage(context, 'Ulasan berhasil disimpan dan tampil di detail kamar.');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      comment.dispose();
      if (mounted) setState(() => _savingRoomTypeId = null);
    }
  }

  Widget _stars(int rating, {double size = 17}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: List.generate(5, (index) => Icon(
      index < rating ? Icons.star_rounded : Icons.star_outline_rounded,
      size: size,
      color: Colors.amber,
    )),
  );

  Widget _reviewCard(Map<String, dynamic> item) {
    final hasReviewed = item['has_reviewed'] == true;
    final rating = int.tryParse((item['rating'] ?? 0).toString()) ?? 0;
    final roomNumber = (item['room_number'] ?? '').toString();
    final busy = _savingRoomTypeId == int.tryParse((item['room_type_id'] ?? '').toString());

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(child: Icon(Icons.meeting_room_outlined)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((item['room_type_name'] ?? 'Tipe kamar').toString(),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      if (roomNumber.isNotEmpty)
                        Text('Kamar $roomNumber', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                const Icon(Icons.verified_rounded, color: Colors.green, size: 20),
                const SizedBox(width: 4),
                const Text('Lunas', style: TextStyle(color: Colors.green, fontWeight: FontWeight.w600)),
              ],
            ),
            if (hasReviewed) ...[
              const SizedBox(height: 10),
              _stars(rating),
              const SizedBox(height: 4),
              Text((item['comment'] ?? '').toString()),
            ] else ...[
              const SizedBox(height: 8),
              Text('Pembayaran lunas terdeteksi. Kamu sudah dapat memberikan ulasan.',
                style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: _savingRoomTypeId == null ? () => _editReview(item) : null,
                icon: busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(hasReviewed ? Icons.edit_outlined : Icons.rate_review_outlined),
                label: Text(hasReviewed ? 'Ubah Ulasan' : 'Isi Ulasan'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => WorkspacePage(
    appBar: AppBar(title: const Text('Isi Ulasan')),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Daftar kamar akan terdeteksi otomatis dari tagihan atas akun kamu yang sudah berstatus Lunas. Beri bintang dan ceritakan pengalaman agar calon penghuni bisa membacanya.',
          ),
          const SizedBox(height: 14),
          if (_loading && _items.isEmpty)
            const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Coba lagi'))],
            )))
          else if (_items.isEmpty)
            Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(
              children: [
                const Icon(Icons.rate_review_outlined, size: 38, color: Colors.grey),
                const SizedBox(height: 8),
                const Text('Belum ada kamar yang memenuhi syarat ulasan.', style: TextStyle(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                const SizedBox(height: 5),
                Text('Menu ini akan otomatis menampilkan tipe kamar setelah pembayaran kamu dikonfirmasi Lunas.',
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
              ],
            )))
          else ..._items.map(_reviewCard),
          const SizedBox(height: 18),
          Text('Ulasan dapat diubah kapan saja. Satu akun hanya memiliki satu ulasan untuk setiap tipe kamar.',
            style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}
