import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/core.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';
import '../../widgets/workspace_page.dart';

class RoomTypeFormPage extends StatefulWidget {
  final RoomType? roomType;
  final List<String> facilityOptions;
  const RoomTypeFormPage({super.key, this.roomType, required this.facilityOptions});

  @override
  State<RoomTypeFormPage> createState() => _RoomTypeFormPageState();
}

class _RoomTypeFormPageState extends State<RoomTypeFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _discount;
  late final TextEditingController _size;
  late final TextEditingController _bed;
  late final TextEditingController _wardrobe;
  late final TextEditingController _window;
  late final TextEditingController _electricity;
  late final TextEditingController _water;
  late final TextEditingController _deposit;
  late final TextEditingController _extra;
  late final Set<String> _selectedFacilities;
  final Map<String, List<XFile>> _pendingPhotos = {};
  final Set<int> _deletedPhotoIds = {}; 
  final ImagePicker _picker = ImagePicker();
  String _category = 'room';
  bool _saving = false;

  static const Map<String, String> _baseCategories = {
    'room': 'Dalam kamar', 'exterior': 'Luar bangunan',
    'bathroom': 'Kamar mandi', 'kitchen': 'Dapur', 'other': 'Lainnya',
  };

  bool _isBathroomFacility(String name) {
    final value = name.toLowerCase();
    return value.contains('wc') || value.contains('toilet') || value.contains('kamar mandi') || value.contains('bathroom');
  }
  List<String> get _bathroomFacilities => _selectedFacilities.where(_isBathroomFacility).toList()..sort();
  bool get _hasPrivateBathroom => _bathroomFacilities.any((f) => f.toLowerCase().contains('dalam'));
  bool get _hasSharedBathroom => _bathroomFacilities.any((f) => f.toLowerCase().contains('luar') || f.toLowerCase().contains('bersama') || f.toLowerCase().contains('umum'));
  bool get _hasBathroom => _bathroomFacilities.isNotEmpty;
  bool get _hasKitchen => _selectedFacilities.any((f) => f.toLowerCase().contains('dapur') || f.toLowerCase().contains('kitchen'));
  Map<String, String> get _categoryLabels => {
    ..._baseCategories,
    'bathroom': !_hasBathroom
        ? 'Kamar mandi (pilih fasilitas WC)'
        : _hasPrivateBathroom && _hasSharedBathroom
            ? 'WC Dalam & WC Luar'
            : _hasPrivateBathroom
                ? 'WC Dalam'
                : _hasSharedBathroom
                    ? 'WC Luar / Bersama'
                    : _bathroomFacilities.join(' / '),
  };

  double _parse(String value) => double.tryParse(value.trim().replaceAll(',', '.')) ?? 0;

  @override
  void initState() {
    super.initState();
    final t = widget.roomType;
    _name = TextEditingController(text: t?.name ?? '');
    _price = TextEditingController(text: t == null ? '' : decimalInput(t.price));
    _discount = TextEditingController(text: decimalInput(t?.discount ?? 0));
    _size = TextEditingController(text: t?.sizeM2 == null ? '' : decimalInput(t!.sizeM2!));
    _bed = TextEditingController(text: t?.bedType ?? '');
    _wardrobe = TextEditingController(text: t?.wardrobeDescription ?? '');
    _window = TextEditingController(text: t?.windowDescription ?? '');
    _electricity = TextEditingController(text: decimalInput(t?.electricityFee ?? 0));
    _water = TextEditingController(text: decimalInput(t?.waterFee ?? 0));
    _deposit = TextEditingController(text: decimalInput(t?.depositAmount ?? 0));
    _extra = TextEditingController(text: decimalInput(t?.extraFee ?? 0));
    _selectedFacilities = {...?t?.facilities};
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _discount, _size, _bed, _wardrobe, _window, _electricity, _water, _deposit, _extra]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    if (_category == 'bathroom' && !_hasBathroom) {
      showMessage(context, 'Pilih fasilitas WC Dalam atau WC Luar sebelum menambahkan foto WC.');
      return;
    }
    if (_category == 'kitchen' && !_hasKitchen) {
      showMessage(context, 'Pilih fasilitas Dapur sebelum menambahkan foto dapur.');
      return;
    }
    try {
      final images = await _picker.pickMultiImage(imageQuality: 85, maxWidth: 1800);
      if (images.isNotEmpty && mounted) setState(() => _pendingPhotos.putIfAbsent(_category, () => []).addAll(images));
    } catch (e) {
      if (mounted) showMessage(context, 'Foto gagal dipilih: $e');
    }
  }

  Future<void> _deletePhoto(RoomTypePhotoData photo) async {
    final type = widget.roomType;
    if (type?.id == null) return;
    try {
      await ApiService.delete('room-types/${type!.id}/photos/${photo.id}');
      _deletedPhotoIds.add(photo.id);
      await DbSync.refreshAfterWrite();
      if (mounted) setState(() {});
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  String? _required(String? value) => value == null || value.trim().isEmpty ? 'Wajib diisi.' : null;
  String? _money(String? value, {bool required = false}) {
    if (!required && (value == null || value.trim().isEmpty)) return null;
    final parsed = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
    if (parsed == null || parsed < 0 || !parsed.isFinite) return 'Masukkan nominal yang valid.';
    return null;
  }

  Widget _field(TextEditingController c, String label, IconData icon, {bool required = false, bool money = false, TextInputType? keyboard, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: TextFormField(
        controller: c, keyboardType: keyboard ?? (money ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text),
        maxLines: maxLines, decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: required ? _required : (money ? _money : null),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final price = _parse(_price.text);
    final discount = _parse(_discount.text);
    final size = _size.text.trim().isEmpty ? null : _parse(_size.text);
    if (price <= 0 || discount < 0 || discount > 100 || (size != null && size <= 0)) {
      showMessage(context, 'Periksa harga, diskon (0–100%), dan ukuran kamar.');
      return;
    }
    final hasBathroom = _hasBathroom;
    final hasExistingBathroomPhoto = widget.roomType?.photos.any((p) => p.category == 'bathroom' && !_deletedPhotoIds.contains(p.id)) ?? false;
    final hasExistingKitchenPhoto = widget.roomType?.photos.any((p) => p.category == 'kitchen' && !_deletedPhotoIds.contains(p.id)) ?? false;
    if (!hasBathroom && ((_pendingPhotos['bathroom']?.isNotEmpty ?? false) || hasExistingBathroomPhoto)) {
      showMessage(context, 'Hapus foto WC terlebih dahulu sebelum menghilangkan fasilitas WC Dalam / WC Luar.');
      return;
    }
    if (!_hasKitchen && ((_pendingPhotos['kitchen']?.isNotEmpty ?? false) || hasExistingKitchenPhoto)) {
      showMessage(context, 'Hapus foto dapur terlebih dahulu sebelum menghilangkan fasilitas Dapur.');
      return;
    }
    final payload = <String, dynamic>{
      'name': _name.text.trim(), 'price': price, 'discount_percent': discount,
      'size_m2': size, 'bed_type': _bed.text.trim(),
      'wardrobe_description': _wardrobe.text.trim(), 'window_description': _window.text.trim(),
      'electricity_fee': _parse(_electricity.text), 'water_fee': _parse(_water.text),
      'deposit_amount': _parse(_deposit.text), 'extra_fee': _parse(_extra.text),
      'facilities': _selectedFacilities.toList()..sort(),
    };
    setState(() => _saving = true);
    var photoFailures = 0;
    try {
      int? id = widget.roomType?.id;
      if (id == null) {
        final result = await ApiService.post('room-types', payload);
        final data = result['data'];
        if (data is Map) id = int.tryParse(data['id']?.toString() ?? '');
      } else {
        await ApiService.put('room-types/$id', payload);
      }
      if (id == null) throw const ApiException('ID tipe kamar tidak diterima dari server.');

      for (final entry in _pendingPhotos.entries) {
        for (final file in entry.value) {
          try {
            final Uint8List bytes = await file.readAsBytes();
            await ApiService.postMultipart('room-types/$id/photos',
              fields: {'category': entry.key, 'caption': file.name},
              fileBytes: bytes, fileField: 'photo', filename: file.name,
            );
          } catch (_) { photoFailures++; }
        }
      }
      await DbSync.refreshAfterWrite();
      if (!mounted) return;
      if (photoFailures > 0) {
        showMessage(context, 'Data tipe kamar tersimpan, tetapi $photoFailures foto gagal diunggah. Coba edit dan unggah ulang.');
      } else {
        showMessage(context, widget.roomType == null ? 'Tipe kamar dan foto berhasil ditambahkan.' : 'Tipe kamar dan foto berhasil diperbarui.');
      }
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (e) {
      if (mounted) showMessage(context, 'Penyimpanan gagal: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingPhotos = (widget.roomType?.photos ?? const <RoomTypePhotoData>[]).where((photo) => !_deletedPhotoIds.contains(photo.id)).toList();
    return WorkspacePage(
      maxWidth: 820,
      appBar: AppBar(title: Text(widget.roomType == null ? 'Tambah Tipe Kamar' : 'Edit Tipe Kamar')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Identitas dan harga', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _field(_name, 'Nama tipe kamar', Icons.bedroom_parent_outlined, required: true),
          _field(_price, 'Harga sewa per bulan (Rp)', Icons.payments_outlined, money: true, required: true),
          _field(_discount, 'Diskon (%)', Icons.percent, money: true),
          const SizedBox(height: 6),
          const Text('Karakteristik kamar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _field(_size, 'Luas kamar (m²)', Icons.square_foot, money: true),
          _field(_bed, 'Jenis / ukuran tempat tidur', Icons.bed_outlined, keyboard: TextInputType.text),
          _field(_wardrobe, 'Lemari / penyimpanan', Icons.door_sliding_outlined),
          _field(_window, 'Jendela / ventilasi', Icons.window_outlined),
          const SizedBox(height: 4),
          const Text('Fasilitas yang benar-benar tersedia', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const Text('Pilih sesuai kondisi tipe kamar. Foto WC, dapur, dan area luar akan dikelompokkan sendiri di galeri.', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: widget.facilityOptions.map((facility) => FilterChip(
            label: Text(facility), selected: _selectedFacilities.contains(facility),
            onSelected: (selected) => setState(() { if (selected) { _selectedFacilities.add(facility); } else { _selectedFacilities.remove(facility); } }),
          )).toList()),
          const SizedBox(height: 16),
          const Text('Rincian biaya transparan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const Text('Isi tarif listrik dan air per bulan untuk tipe ini. Jika keduanya nol, sistem menggunakan tarif utilitas umum yang diatur admin.', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          _field(_electricity, 'Listrik per bulan (Rp)', Icons.bolt_outlined, money: true),
          _field(_water, 'Air per bulan (Rp)', Icons.water_drop_outlined, money: true),
          _field(_deposit, 'Deposit / uang jaminan (sekali bayar)', Icons.savings_outlined, money: true),
          _field(_extra, 'Biaya tambahan (sekali bayar)', Icons.add_card_outlined, money: true),
          const Divider(height: 30),
          const Text('Galeri foto per tipe kamar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const Text('Pilih foto sesuai karakteristik tipe kamar. Jangan unggah foto WC dalam untuk tipe yang memakai WC luar.', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: _categoryLabels.entries.map((entry) => ChoiceChip(
            label: Text(entry.value), selected: _category == entry.key,
            onSelected: (entry.key == 'bathroom' && !_hasBathroom) || (entry.key == 'kitchen' && !_hasKitchen)
                ? null
                : (_) => setState(() => _category = entry.key),
          )).toList()),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _saving ? null : _pickPhotos, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text('Pilih beberapa foto: ${_categoryLabels[_category]}')),
          if (( _pendingPhotos[_category] ?? []).isNotEmpty)
            ...(_pendingPhotos[_category]!).map((file) => ListTile(
              dense: true, leading: const Icon(Icons.image_outlined), title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _pendingPhotos[_category]!.remove(file))),
            )),
          if (existingPhotos.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Foto yang sudah tersimpan', style: TextStyle(fontWeight: FontWeight.bold)),
            Wrap(spacing: 8, runSpacing: 8, children: existingPhotos.map((photo) => SizedBox(
              width: 130,
              child: Column(children: [
                AspectRatio(aspectRatio: 4 / 3, child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(photo.url, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.broken_image)))),
                Text(_categoryLabels[photo.category] ?? photo.category, style: const TextStyle(fontSize: 11)),
                IconButton(tooltip: 'Hapus foto', onPressed: _saving ? null : () => _deletePhoto(photo), icon: const Icon(Icons.delete_outline, color: Colors.red)),
              ]),
            )).toList()),
          ],
          const SizedBox(height: 18),
          SizedBox(height: 52, child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan Tipe Kamar'),
          )),
        ]),
      ),
    );
  }
}
