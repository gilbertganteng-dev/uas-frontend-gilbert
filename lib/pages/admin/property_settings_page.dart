import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';
import '../../widgets/workspace_page.dart';

class PropertySettingsPage extends StatefulWidget {
  const PropertySettingsPage({super.key});
  @override
  State<PropertySettingsPage> createState() => _PropertySettingsPageState();
}

class _PropertySettingsPageState extends State<PropertySettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(text: kosLocationName);
  final _address = TextEditingController(text: kosAddress);
  final _latitude = TextEditingController(text: kosLatitude?.toString() ?? '');
  final _longitude = TextEditingController(text: kosLongitude?.toString() ?? '');
  final _phone = TextEditingController(text: ownerPhone);
  final _bank = TextEditingController(text: bankInfo);
  final _account = TextEditingController(text: bankNumber);
  final _holder = TextEditingController(text: bankHolder);
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _address, _latitude, _longitude, _phone, _bank, _account, _holder]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final lat = _latitude.text.trim().isEmpty ? null : double.tryParse(_latitude.text.trim().replaceAll(',', '.'));
    final lng = _longitude.text.trim().isEmpty ? null : double.tryParse(_longitude.text.trim().replaceAll(',', '.'));
    if ((lat == null) != (lng == null)) {
      showMessage(context, 'Isi latitude dan longitude berpasangan, atau kosongkan keduanya.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ApiService.put('settings', {
        'kos_name': _name.text.trim(),
        'kos_address': _address.text.trim(),
        'kos_latitude': lat,
        'kos_longitude': lng,
        'owner_phone': _phone.text.trim(),
        'demo_bank_name': _bank.text.trim(),
        'demo_bank_account': _account.text.trim(),
        'demo_account_holder': _holder.text.trim(),
      });
      await DbSync.refreshAfterWrite();
      if (mounted) showMessage(context, 'Informasi kos berhasil disimpan. Data pembayaran tetap mode simulasi.');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _coordinateValidator(String? value, double min, double max, String label) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
    if (parsed == null || !parsed.isFinite || parsed < min || parsed > max) {
      return '$label harus berupa angka antara $min dan $max.';
    }
    return null;
  }

  Widget _field(TextEditingController c, String label, IconData icon, {bool required = false, TextInputType? keyboard, int maxLines = 1, String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c, keyboardType: keyboard, maxLines: maxLines,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: validator ?? ((value) {
          if (required && (value == null || value.trim().isEmpty)) return '$label wajib diisi.';
          return null;
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    return WorkspacePage(
      maxWidth: 760,
      appBar: AppBar(title: const Text('Profil & Lokasi Kos')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Informasi properti', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _field(_name, 'Nama kos', Icons.home_work_outlined, required: true),
          _field(_address, 'Alamat lengkap', Icons.location_on_outlined, required: true, maxLines: 3),
          _field(_latitude, 'Latitude (opsional)', Icons.pin_drop_outlined, keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true), validator: (value) => _coordinateValidator(value, -90, 90, 'Latitude')),
          _field(_longitude, 'Longitude (opsional)', Icons.pin_drop_outlined, keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true), validator: (value) => _coordinateValidator(value, -180, 180, 'Longitude')),
          _field(_phone, 'Nomor WhatsApp pengelola', Icons.phone_outlined, keyboard: TextInputType.phone),
          const Divider(height: 28),
          const Text('Informasi pembayaran demo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('MODE SIMULASI. Nama bank, nomor rekening, dan QRIS di bawah hanya data contoh untuk demonstrasi ujian. Aplikasi ini tidak menerima atau memproses pembayaran sungguhan.'))),
          _field(_bank, 'Label bank demo', Icons.account_balance_outlined, required: true),
          _field(_account, 'Nomor rekening demo', Icons.numbers_outlined, required: true, keyboard: TextInputType.number),
          _field(_holder, 'Nama pemilik demo', Icons.person_outline, required: true),
          const SizedBox(height: 8),
          SizedBox(height: 50, child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan Pengaturan'),
          )),
        ]),
      ),
    );
  }
}
