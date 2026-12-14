import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';
import '../auth/login_page.dart';
import 'booking_page.dart';

class RoomTypeDetailPage extends StatefulWidget {
  final RoomType roomType;
  final List<Room> rooms;
  final UserAccount? user;

  const RoomTypeDetailPage({super.key, required this.roomType, required this.rooms, this.user});

  @override
  State<RoomTypeDetailPage> createState() => _RoomTypeDetailPageState();
}

class _RoomTypeDetailPageState extends State<RoomTypeDetailPage> {
  bool _loadingReviews = true;
  bool _loadingReviewEligibility = false;
  bool _canWriteReview = false;
  bool _isFavorite = false;
  bool _hasFavoriteElsewhere = false;
  String? _favoritedRoomTypeName;
  bool _favoriteBusy = false;
  late int _favoriteCount;
  List<Map<String, dynamic>> _reviews = [];
  double _averageRating = 0;
  int _reviewCount = 0;

  static const _categoryNames = {
    'room': 'Dalam Kamar', 'exterior': 'Luar Bangunan',
    'bathroom': 'Kamar Mandi', 'kitchen': 'Dapur', 'other': 'Lainnya',
  };

  String _categoryLabel(String category) {
    if (category == 'bathroom') {
      final bathroomFacilities = widget.roomType.facilities.where((facility) {
        final value = facility.toLowerCase();
        return value.contains('wc') || value.contains('toilet') || value.contains('kamar mandi') || value.contains('bathroom');
      }).toList();
      final hasPrivate = bathroomFacilities.any((facility) => facility.toLowerCase().contains('dalam'));
      final hasShared = bathroomFacilities.any((facility) => facility.toLowerCase().contains('luar') || facility.toLowerCase().contains('bersama') || facility.toLowerCase().contains('umum'));
      if (hasPrivate && hasShared) return 'WC Dalam & WC Luar';
      if (hasPrivate) return 'WC Dalam';
      if (hasShared) return 'WC Luar / Bersama';
      if (bathroomFacilities.isNotEmpty) return bathroomFacilities.join(' / ');
    }
    return _categoryNames[category] ?? category;
  }

  @override
  void initState() {
    super.initState();
    _averageRating = widget.roomType.averageRating;
    _reviewCount = widget.roomType.reviewCount;
    _favoriteCount = widget.roomType.favoriteCount;
    _loadReviews();
    _loadReviewEligibility();
    _loadFavoriteState();
  }

  Future<void> _loadReviews() async {
    final id = widget.roomType.id;
    if (id == null) { setState(() => _loadingReviews = false); return; }
    try {
      final response = await ApiService.get('room-types/$id/reviews');
      final data = response['data'];
      final meta = response['meta'];
      final parsedReviews = data is List
          ? data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      final calculatedAverage = parsedReviews.isEmpty
          ? 0.0
          : parsedReviews.fold<double>(
                0,
                (total, review) => total + (double.tryParse(review['rating'].toString()) ?? 0),
              ) / parsedReviews.length;
      final average = double.tryParse(
            (meta is Map ? meta['average_rating'] : null).toString(),
          ) ??
          calculatedAverage;
      final count = int.tryParse(
            (meta is Map ? meta['review_count'] : null).toString(),
          ) ??
          parsedReviews.length;

      if (mounted) {
        setState(() {
          _reviews = parsedReviews;
          _averageRating = average;
          _reviewCount = count;
          // Keep the shared RoomType instance in sync with the detail page.
          // The catalog card reads these fields when the detail page is closed.
          widget.roomType.averageRating = average;
          widget.roomType.reviewCount = count;
        });
      }
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _loadingReviews = false);
    }
  }

  Future<void> _loadReviewEligibility() async {
    final id = widget.roomType.id;
    if (id == null || widget.user?.role != 'Penghuni') return;
    setState(() => _loadingReviewEligibility = true);
    try {
      final response = await ApiService.get('room-types/$id/review-eligibility');
      final data = response['data'];
      if (mounted) {
        setState(() => _canWriteReview = data is Map && data['can_review'] == true);
      }
    } on ApiException {
      if (mounted) setState(() => _canWriteReview = false);
    } finally {
      if (mounted) setState(() => _loadingReviewEligibility = false);
    }
  }

  Future<void> _loadFavoriteState() async {
    final id = widget.roomType.id;
    if (id == null || widget.user?.role != 'Penghuni') return;
    try {
      final response = await ApiService.get('room-types/$id/favorite');
      final data = response['data'];
      if (!mounted || data is! Map) return;
      setState(() {
        _isFavorite = data['is_favorited'] == true;
        _hasFavoriteElsewhere = data['has_favorite'] == true && !_isFavorite;
        _favoritedRoomTypeName = data['favorited_room_type_name']?.toString();
        _favoriteCount = int.tryParse(data['favorite_count'].toString()) ?? _favoriteCount;
        widget.roomType.favoriteCount = _favoriteCount;
      });
    } on ApiException {
      // The public catalog still shows the total count if the session expired.
    }
  }

  Future<void> _toggleFavorite() async {
    final user = widget.user;
    if (user == null) {
      showMessage(context, 'Login sebagai penghuni diperlukan untuk menyukai kamar.');
      return;
    }
    if (user.role != 'Penghuni') {
      showMessage(context, 'Fitur suka kamar tersedia untuk akun penghuni.');
      return;
    }
    if (_favoriteBusy || widget.roomType.id == null) return;

    setState(() => _favoriteBusy = true);
    try {
      final path = 'room-types/${widget.roomType.id}/favorite';
      final response = _isFavorite
          ? await ApiService.delete(path)
          : await ApiService.post(path, const <String, dynamic>{});
      final data = response['data'];
      if (data is Map && mounted) {
        setState(() {
          _isFavorite = data['is_favorited'] == true;
          _hasFavoriteElsewhere = data['has_favorite'] == true && !_isFavorite;
          _favoritedRoomTypeName = data['favorited_room_type_name']?.toString();
          _favoriteCount = int.tryParse(data['favorite_count'].toString()) ?? _favoriteCount;
          widget.roomType.favoriteCount = _favoriteCount;
        });
      }
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _favoriteBusy = false);
    }
  }

  List<RoomTypePhotoData> _photosFor(String category) => widget.roomType.photos.where((p) => p.category == category).toList();

  Future<void> _book() async {
    final user = widget.user;
    if (user == null) {
      final openLogin = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const Text('Login diperlukan'),
        content: const Text('Masuk sebagai penghuni untuk melanjutkan booking kamar.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Nanti')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Login'))],
      ));
      if (openLogin == true && mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage()));
      return;
    }
    final vacant = widget.rooms.where((room) => room.status == 'Kosong').toList();
    if (vacant.isEmpty) { showMessage(context, 'Belum ada kamar kosong untuk tipe ini.'); return; }
    if (roomOf(user) != null) { showMessage(context, 'Akun ini sudah memiliki kamar atau booking aktif.'); return; }
    final selected = await showModalBottomSheet<Room>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(child: ListView(shrinkWrap: true, children: [
        const Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 12), child: Text('Pilih nomor kamar tersedia', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
        ...vacant.map((r) => ListTile(leading: const Icon(Icons.meeting_room_outlined), title: Text('Kamar ${r.number}'), subtitle: const Text('Tersedia'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.pop(context, r))),
      ])),
    );
    if (selected != null && mounted) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => BookingPage(room: selected, user: user)));
      if (mounted) await DbSync.refreshAfterWrite();
    }
  }

  Future<void> _writeReview() async {
    final user = widget.user;
    if (user == null || user.role != 'Penghuni') {
      showMessage(context, 'Login sebagai penghuni diperlukan untuk memberi ulasan.');
      return;
    }
    if (!_canWriteReview) {
      showMessage(context, 'Ulasan dapat diberikan setelah pembayaran pertama dikonfirmasi. Tidak perlu menunggu masa sewa berakhir.');
      return;
    }
    var rating = 5;
    final comment = TextEditingController();
    final reviewFormKey = GlobalKey<FormState>();
    final submit = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
      title: const Text('Beri Ulasan'),
      content: Form(key: reviewFormKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Bagaimana pengalaman tinggal di tipe kamar ini?'),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, children: List.generate(5, (i) => IconButton(onPressed: () => setDialog(() => rating = i + 1), icon: Icon(i < rating ? Icons.star : Icons.star_border, color: Colors.amber, size: 30)))),
        TextFormField(controller: comment, maxLines: 4, maxLength: 1000, validator: (value) => (value ?? '').trim().length < 5 ? 'Jelaskan alasan ulasan minimal 5 karakter.' : null, decoration: const InputDecoration(labelText: 'Alasan / pengalaman (wajib)', border: OutlineInputBorder())),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')), FilledButton(onPressed: () { if (reviewFormKey.currentState?.validate() == true) Navigator.pop(context, true); }, child: const Text('Kirim'))],
    )));
    if (submit != true || !mounted) { comment.dispose(); return; }
    try {
      final saved = await ApiService.post('room-reviews', {
        'room_type_id': widget.roomType.id,
        'rating': rating,
        'comment': comment.text.trim(),
      });
      final meta = saved['meta'];
      if (mounted && meta is Map) {
        final average = double.tryParse(meta['average_rating'].toString());
        final count = int.tryParse(meta['review_count'].toString());
        if (average != null && count != null) {
          setState(() {
            _averageRating = average;
            _reviewCount = count;
            widget.roomType.averageRating = average;
            widget.roomType.reviewCount = count;
          });
        }
      }
      await _loadReviews();
      if (mounted) showMessage(context, 'Terima kasih, ulasan berhasil dikirim. Rating kamar sudah diperbarui.');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally { comment.dispose(); }
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.roomType;
    final photoCategories = _categoryNames.keys.where((key) => _photosFor(key).isNotEmpty).toList();
    return Scaffold(
      appBar: AppBar(title: Text('Detail ${type.name}')),
      body: ListView(padding: const EdgeInsets.only(bottom: 110), children: [
        if (type.photos.isNotEmpty)
          SizedBox(height: 250, child: PageView(children: type.photos.map((photo) => Stack(fit: StackFit.expand, children: [
            Image.network(photo.url, fit: BoxFit.cover, errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xffeeeeee), child: Icon(Icons.broken_image_outlined, size: 52))),
            Positioned(left: 12, bottom: 12, child: DecoratedBox(decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(18)), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: Text(_categoryLabel(photo.category), style: const TextStyle(color: Colors.white))))),
          ])).toList()))
        else
          Container(height: 210, color: const Color(0xffedf2ee), child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.photo_camera_back_outlined, size: 50, color: Colors.grey), SizedBox(height: 8), Text('Foto kamar belum ditambahkan', style: TextStyle(color: Colors.grey))])),
        Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(type.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.star_rounded, color: Colors.amber, size: 19),
                const SizedBox(width: 4),
                Text('${_averageRating.toStringAsFixed(1)} • $_reviewCount ulasan'),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: _isFavorite ? 'Hapus dari kamar disukai' : 'Sukai kamar ini',
                  visualDensity: VisualDensity.compact,
                  onPressed: _favoriteBusy ? null : _toggleFavorite,
                  icon: Icon(
                    _isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: _isFavorite ? Colors.pink : Colors.blueGrey,
                  ),
                ),
                Text('$_favoriteCount suka'),
              ]),
            ],
          ),
          if (widget.user?.role == 'Penghuni')
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Setiap akun hanya dapat menyukai satu tipe kamar. Batalkan suka sebelumnya untuk memilih tipe lain.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (_hasFavoriteElsewhere)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Akun ini sudah menyukai tipe kamar ${_favoritedRoomTypeName ?? 'lainnya'}. Batalkan suka pada tipe tersebut terlebih dahulu untuk memilih tipe ini.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.deepOrange),
              ),
            ),
          const SizedBox(height: 14),
          Text(formatRupiah(type.monthlyTotal(utilityFee)), style: const TextStyle(fontSize: 25, color: primaryGreen, fontWeight: FontWeight.w800)),
          const Text('Estimasi per bulan sebelum biaya sekali bayar', style: TextStyle(color: Colors.grey, fontSize: 12)),
          const Divider(height: 28),
          const Text('Karakteristik Kamar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _detail('Luas kamar', type.sizeM2 == null ? 'Belum diisi' : '${type.sizeM2} m²', Icons.square_foot),
          _detail('Tempat tidur', type.bedType?.isNotEmpty == true ? type.bedType! : 'Belum diisi', Icons.bed_outlined),
          _detail('Lemari', type.wardrobeDescription?.isNotEmpty == true ? type.wardrobeDescription! : 'Belum diisi', Icons.door_sliding_outlined),
          _detail('Jendela / ventilasi', type.windowDescription?.isNotEmpty == true ? type.windowDescription! : 'Belum diisi', Icons.window_outlined),
          const SizedBox(height: 10),
          const Text('Fasilitas Tipe Kamar', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(spacing: 7, runSpacing: 7, children: type.facilities.map((f) => Chip(avatar: const Icon(Icons.check_circle_outline, size: 16), label: Text(f))).toList()),
          if (type.facilities.isEmpty) const Text('Fasilitas belum dicatat.', style: TextStyle(color: Colors.grey)),
          const Divider(height: 28),
          const Text('Rincian Biaya', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          _cost('Sewa setelah diskon', formatRupiah(type.finalPrice)),
          if (type.electricityFee + type.waterFee > 0) ...[
            _cost('Listrik per bulan', formatRupiah(type.electricityFee)),
            _cost('Air per bulan', formatRupiah(type.waterFee)),
          ] else
            _cost('Utilitas umum per bulan', formatRupiah(utilityFee)),
          _cost('Deposit (sekali bayar)', formatRupiah(type.depositAmount)),
          _cost('Biaya tambahan (sekali bayar)', formatRupiah(type.extraFee)),
          const Text('Rincian final mengikuti penawaran harga dari server saat booking. Biaya utilitas umum dapat berlaku bila tarif khusus tipe kamar belum ditentukan.', style: TextStyle(fontSize: 11, color: Colors.grey)),
          const Divider(height: 28),
          const Text('Lokasi Kos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Card(child: ListTile(
            contentPadding: const EdgeInsets.all(10),
            leading: const Icon(Icons.location_on_outlined, color: primaryGreen, size: 30),
            title: Text(kosLocationName.isEmpty ? 'Lokasi belum diatur' : kosLocationName),
            subtitle: Text(kosAddress.isEmpty ? 'Pengelola belum mengisi alamat kos.' : kosAddress),
            trailing: kosAddress.isNotEmpty ? IconButton(tooltip: 'Buka peta', onPressed: () => openKosMap(context), icon: const Icon(Icons.map_outlined)) : null,
            onTap: kosAddress.isNotEmpty ? () => openKosMap(context) : null,
          )),
          if (photoCategories.isNotEmpty) ...[
            const Divider(height: 28),
            const Text('Galeri Berdasarkan Area', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ...photoCategories.map((category) => _gallerySection(category)),
          ],
          const Divider(height: 28),
          Row(children: [const Expanded(child: Text('Ulasan Penghuni', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))), TextButton.icon(onPressed: _writeReview, icon: const Icon(Icons.rate_review_outlined), label: const Text('Tulis'))]),
          if (widget.user?.role == 'Penghuni')
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _loadingReviewEligibility
                    ? 'Memeriksa kelayakan ulasan...'
                    : _canWriteReview
                        ? 'Anda sudah dapat memberi ulasan. Tidak perlu menunggu masa sewa berakhir.'
                        : 'Ulasan tersedia setelah pembayaran pertama dikonfirmasi.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (_loadingReviews) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
          else if (_reviews.isEmpty) const Text('Belum ada ulasan.', style: TextStyle(color: Colors.grey))
          else ..._reviews.map((review) => ListTile(contentPadding: EdgeInsets.zero, leading: const CircleAvatar(child: Icon(Icons.person_outline)), title: Text((review['resident_name'] ?? 'Penghuni').toString()), subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: List.generate(5, (i) => Icon(i < (int.tryParse(review['rating'].toString()) ?? 0) ? Icons.star : Icons.star_border, size: 15, color: Colors.amber))), Text((review['comment'] ?? '').toString())]))),
        ])),
      ]),
      bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [Expanded(child: OutlinedButton.icon(onPressed: () => openWhatsApp(context, message: 'Halo, saya tertarik dengan tipe kamar ${type.name}. Mohon informasi lebih lanjut.'), icon: const Icon(Icons.chat_outlined), label: const Text('Hubungi Pemilik'))), const SizedBox(width: 10), Expanded(child: FilledButton.icon(onPressed: _book, icon: const Icon(Icons.event_available), label: const Text('Booking Sekarang')))]))),
    );
  }

  Widget _detail(String label, String value, IconData icon) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Icon(icon, size: 18, color: primaryGreen), const SizedBox(width: 9), Expanded(child: Text(label)), Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)))]));
  Widget _cost(String label, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Expanded(child: Text(label)), Text(value, style: const TextStyle(fontWeight: FontWeight.w600))]));
  Widget _gallerySection(String category) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_categoryLabel(category), style: const TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 6), SizedBox(height: 112, child: ListView(scrollDirection: Axis.horizontal, children: _photosFor(category).map((p) => Padding(padding: const EdgeInsets.only(right: 8), child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(p.url, width: 150, height: 112, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 150, child: Icon(Icons.broken_image)))))).toList()))]));
}
