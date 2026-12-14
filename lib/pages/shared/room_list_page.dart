import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';
import '../../widgets/workspace_page.dart';
import '../../widgets/widgets.dart';
import '../pages.dart';

// ============================================================
// KAMAR & HARGA
//
// user != null  -> calon penghuni / penghuni (boleh booking)
// isAdmin true  -> admin (boleh mengelola kamar dan harga)
// keduanya kosong -> pengunjung (hanya melihat)
//
// PENGURUTAN:
// - Default: harga total bulanan terendah ke tertinggi.
// - Harga yang dipakai sudah memperhitungkan diskon dan utilitas.
// - Jika harga sama, urut berdasarkan nama tipe kamar.
// ============================================================

class RoomListPage extends StatefulWidget {
  final UserAccount? user;
  final bool isAdmin;
  final bool onlyVacant;

  const RoomListPage({
    super.key,
    this.user,
    this.isAdmin = false,
    this.onlyVacant = false,
  });

  @override
  State<RoomListPage> createState() => _RoomListPageState();
}

class _RoomListPageState extends State<RoomListPage> {
  final _search = TextEditingController();
  final _budget = TextEditingController();

  late bool _onlyVacant = widget.onlyVacant;

  bool _withAc = false;
  bool _privateBath = false;
  bool _loading = false;

  final Set<String> _selectedFacilities = <String>{};
  final List<String> _facilityOptions = <String>[];

  String? _error;

  @override
  void initState() {
    super.initState();

    if (rooms.isEmpty || roomTypes.isEmpty) {
      // Jika katalog belum tersedia, muat katalog dan fasilitas bersama-sama.
      _load();
    } else {
      // Katalog lokal sudah tersedia: tampilkan kamar tanpa menunggu API
      // fasilitas. Daftar fasilitas tambahan dimuat di latar belakang.
      _loadFacilityOptionsInBackground();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _budget.dispose();
    super.dispose();
  }

  // ============================================================
  // FILTER
  // ============================================================

  void _resetFilters() {
    setState(() {
      _search.clear();
      _budget.clear();
      _onlyVacant = false;
      _withAc = false;
      _privateBath = false;
      _selectedFacilities.clear();
    });
  }

  Future<void> _loadFacilityOptionsInBackground() async {
    try {
      final response = await ApiService.get('facilities');
      final rows = response['data'];

      if (!mounted || rows is! List) return;

      setState(() {
        _facilityOptions
          ..clear()
          ..addAll(
            rows
                .whereType<Map>()
                .map((row) => (row['name'] ?? '').toString())
                .where((name) => name.isNotEmpty),
          );
      });
    } catch (_) {
      // Katalog dan filter dasar tetap dapat digunakan meskipun daftar
      // fasilitas tambahan sedang tidak dapat dimuat.
    }
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      await DbSync.loadPublicCatalog();

      final response = await ApiService.get('facilities');
      final rows = response['data'];

      if (rows is List) {
        _facilityOptions
          ..clear()
          ..addAll(
            rows
                .whereType<Map>()
                .map((row) => (row['name'] ?? '').toString())
                .where((name) => name.isNotEmpty),
          );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Katalog gagal dimuat. Periksa koneksi server.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _removeFacilityFromLocalRoomTypes(String facilityName) {
    final normalized = facilityName.trim().toLowerCase();

    _facilityOptions.removeWhere(
      (name) => name.trim().toLowerCase() == normalized,
    );
    _selectedFacilities.removeWhere(
      (name) => name.trim().toLowerCase() == normalized,
    );

    for (final type in roomTypes) {
      type.facilities = type.facilities
          .where((name) => name.trim().toLowerCase() != normalized)
          .toList();

      if (normalized == 'ac') type.ac = false;
      if (normalized == 'wc dalam') type.wcDalam = false;
    }
  }

  // ============================================================
  // PERHITUNGAN HARGA UNTUK PENGURUTAN
  // ============================================================

  double _monthlyPrice(RoomType type) {
    return type.monthlyTotal(utilityFee).toDouble();
  }

  // ============================================================
  // BOOKING
  // ============================================================

  void bookRoom(Room room) {
    final user = widget.user;

    if (user == null) {
      showMessage(
        context,
        'Login atau daftar akun penghuni dulu untuk booking.',
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingPage(room: room, user: user),
      ),
    ).then((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  // ============================================================
  // ADMIN: EDIT TIPE KAMAR
  // ============================================================

  Future<void> editType(int index) async {
    final type = roomTypes[index];

    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RoomTypeFormPage(roomType: type, facilityOptions: _facilityOptions),
      ),
    );

    if (changed == true && mounted) {
      await DbSync.refreshAfterWrite();

      if (mounted) {
        setState(() {});
      }
    }
  }

  // ============================================================
  // ADMIN: KELOLA FASILITAS
  // ============================================================

  Future<void> manageFacilities() async {
    final nameC = TextEditingController();
    var rows = <Map<String, dynamic>>[];

    Future<void> reload(StateSetter setDialog) async {
      final response = await ApiService.get('facilities?include_inactive=1');

      final data = response['data'];

      if (data is List) {
        setDialog(() {
          rows = data
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        });
      }
    }

    try {
      final response = await ApiService.get('facilities?include_inactive=1');

      final data = response['data'];

      if (data is List) {
        rows = data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Daftar fasilitas gagal dimuat.');
      }

      nameC.dispose();
      return;
    }

    if (!mounted) {
      nameC.dispose();
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Kelola Fasilitas'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nameC,
                          maxLength: 40,
                          decoration: const InputDecoration(
                            labelText: 'Nama fasilitas',
                            hintText: 'Contoh: Parkir Mobil',
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tambah fasilitas',
                        icon: const Icon(Icons.add_circle),
                        onPressed: () async {
                          final name = nameC.text.trim();

                          if (name.isEmpty) return;

                          try {
                            await ApiService.post('facilities', {'name': name});

                            nameC.clear();
                            await reload(setDialog);
                          } on ApiException catch (e) {
                            if (context.mounted) {
                              showMessage(context, e.message);
                            }
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...rows.map((item) {
                    final active =
                        item['is_active'] == true || item['is_active'] == 1;

                    return ListTile(
                      dense: true,
                      title: Text(
                        (item['name'] ?? '').toString(),
                        style: TextStyle(
                          decoration: active
                              ? null
                              : TextDecoration.lineThrough,
                          color: active ? null : Colors.grey,
                        ),
                      ),
                      subtitle: Text(active ? 'Aktif' : 'Nonaktif'),
                      leading: const Icon(Icons.checklist_outlined),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: active,
                            onChanged: (value) async {
                              try {
                                await ApiService.put('facilities/${item['id']}', {
                                  'is_active': value,
                                });

                                if (!value && mounted) {
                                  setState(() => _removeFacilityFromLocalRoomTypes(
                                        (item['name'] ?? '').toString(),
                                      ));
                                }

                                await DbSync.refreshAfterWrite();
                                if (mounted) setState(() {});
                                await reload(setDialog);

                                if (context.mounted && !value) {
                                  showMessage(
                                    context,
                                    'Fasilitas dinonaktifkan dan dilepas dari seluruh tipe kamar. Aktifkan kembali untuk menambahkannya ke tipe kamar yang dipilih.',
                                  );
                                }
                              } on ApiException catch (e) {
                                if (context.mounted) showMessage(context, e.message);
                              }
                            },
                          ),
                          IconButton(
                            tooltip: 'Hapus permanen dari semua tipe kamar',
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (confirmContext) => AlertDialog(
                                  title: const Text('Hapus fasilitas?'),
                                  content: Text(
                                    'Fasilitas "${item['name']}" akan dihapus dari daftar dan dilepas dari seluruh tipe kamar yang menggunakannya. Tindakan ini tidak dapat dibatalkan.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(confirmContext, false),
                                      child: const Text('Batal'),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(backgroundColor: Colors.red),
                                      onPressed: () => Navigator.pop(confirmContext, true),
                                      child: const Text('Hapus permanen'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true) return;
                              try {
                                await ApiService.delete('facilities/${item['id']}');

                                if (mounted) {
                                  setState(() => _removeFacilityFromLocalRoomTypes(
                                        (item['name'] ?? '').toString(),
                                      ));
                                }

                                await DbSync.refreshAfterWrite();
                                if (mounted) setState(() {});
                                await reload(setDialog);
                                if (context.mounted) {
                                  showMessage(context, 'Fasilitas dihapus dari daftar dan seluruh tipe kamar.');
                                }
                              } on ApiException catch (e) {
                                if (context.mounted) showMessage(context, e.message);
                              }
                            },
                          ),
                        ],
                      ),
                      onTap: () async {
                        final edit = TextEditingController(
                          text: (item['name'] ?? '').toString(),
                        );

                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Ubah nama fasilitas'),
                            content: TextField(
                              controller: edit,
                              maxLength: 40,
                              autofocus: true,
                              decoration: const InputDecoration(
                                labelText: 'Nama fasilitas',
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(ctx, false);
                                },
                                child: const Text('Batal'),
                              ),
                              FilledButton(
                                onPressed: () {
                                  Navigator.pop(ctx, true);
                                },
                                child: const Text('Simpan'),
                              ),
                            ],
                          ),
                        );

                        if (ok == true && edit.text.trim().isNotEmpty) {
                          try {
                            await ApiService.put('facilities/${item['id']}', {
                              'name': edit.text.trim(),
                            });

                            await reload(setDialog);
                          } on ApiException catch (e) {
                            if (context.mounted) {
                              showMessage(context, e.message);
                            }
                          }
                        }

                        edit.dispose();
                      },
                    );
                  }),
                  if (rows.isEmpty) const Text('Belum ada fasilitas.'),
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Menonaktifkan atau menghapus fasilitas akan melepaskannya dari '
                      'seluruh tipe kamar yang pernah menggunakannya. Jika diaktifkan '
                      'kembali, pilih lagi fasilitas tersebut pada tipe kamar yang diinginkan.',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Selesai'),
            ),
          ],
        ),
      ),
    );

    nameC.dispose();

    if (mounted) {
      await _load();
    }
  }

  // ============================================================
  // ADMIN: TAMBAH TIPE KAMAR
  // ============================================================

  Future<void> addRoomType() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RoomTypeFormPage(facilityOptions: _facilityOptions),
      ),
    );

    if (changed == true && mounted) {
      await DbSync.refreshAfterWrite();

      if (mounted) {
        setState(() {});
      }
    }
  }

  // ============================================================
  // ADMIN: TAMBAH KAMAR
  // ============================================================

  Future<void> addRoom(int typeIndex) async {
    final type = roomTypes[typeIndex];

    if (type.id == null) {
      showMessage(
        context,
        'ID kategori belum tersedia dari server. Muat ulang katalog.',
      );
      return;
    }

    final numberC = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Tambah kamar ${type.name}'),
        content: TextField(
          controller: numberC,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Nomor / kode kamar',
            hintText: 'Contoh: 205 atau A-05',
            prefixIcon: Icon(Icons.meeting_room_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Tambah kamar'),
          ),
        ],
      ),
    );

    final number = numberC.text.trim().toUpperCase();
    numberC.dispose();

    if (ok != true || number.isEmpty) return;

    try {
      await ApiService.post('rooms', {
        'number': number,
        'room_type_id': type.id,
      });

      await DbSync.refreshAfterWrite();

      if (mounted) {
        setState(() {});

        showMessage(
          context,
          'Kamar $number ditambahkan ke kategori ${type.name}.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        showMessage(context, error.message);
      }
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Kamar gagal ditambahkan. Periksa koneksi server.',
        );
      }
    }
  }

  // ============================================================
  // ADMIN: PROMO DAN VOUCHER
  // ============================================================

  Future<void> editPromotions() async {
    final sixC = TextEditingController(
      text: decimalInput(durationDiscount6Months),
    );

    final twelveC = TextEditingController(
      text: decimalInput(durationDiscount12Months),
    );

    final voucherControllers = {
      for (final voucher in promoVouchers)
        voucher.code: TextEditingController(
          text: decimalInput(voucher.discountPercent),
        ),
    };

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Atur Promo Hemat'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Diskon sewa di muka',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                field(
                  sixC,
                  'Sewa 6 bulan (%)',
                  Icons.percent,
                  type: TextInputType.number,
                ),
                const SizedBox(height: 8),
                field(
                  twelveC,
                  'Sewa 12 bulan (%)',
                  Icons.percent,
                  type: TextInputType.number,
                ),
                if (promoVouchers.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Diskon voucher',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  ...promoVouchers.map(
                    (voucher) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: field(
                        voucherControllers[voucher.code]!,
                        '${voucher.code} (%)',
                        Icons.confirmation_number_outlined,
                        type: TextInputType.number,
                      ),
                    ),
                  ),
                ],
                const Text(
                  'Masukkan nilai 0–100. Perubahan berlaku untuk '
                  'estimasi dan booking baru; tagihan yang sudah '
                  'terbit tidak berubah.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Simpan promo'),
          ),
        ],
      ),
    );

    final six = double.tryParse(sixC.text.trim());
    final twelve = double.tryParse(twelveC.text.trim());

    final voucherValues = <Map<String, dynamic>>[];

    var valid =
        six != null &&
        six >= 0 &&
        six <= 100 &&
        twelve != null &&
        twelve >= 0 &&
        twelve <= 100;

    for (final voucher in promoVouchers) {
      final value = double.tryParse(
        voucherControllers[voucher.code]!.text.trim(),
      );

      if (value == null || !value.isFinite || value < 0 || value > 100) {
        valid = false;
        break;
      }

      voucherValues.add({'code': voucher.code, 'discount_percent': value});
    }

    sixC.dispose();
    twelveC.dispose();

    for (final controller in voucherControllers.values) {
      controller.dispose();
    }

    if (ok != true) return;

    if (!valid) {
      if (mounted) {
        showMessage(context, 'Diskon harus berupa angka antara 0–100%.');
      }
      return;
    }

    try {
      await ApiService.put('settings', {
        'duration_discount_6_months': six,
        'duration_discount_12_months': twelve,
        if (voucherValues.isNotEmpty) 'voucher_discounts': voucherValues,
      });

      await DbSync.refreshAfterWrite();

      if (mounted) {
        showMessage(context, 'Promo Hemat berhasil diperbarui.');

        setState(() {});
      }
    } on ApiException catch (error) {
      if (mounted) {
        showMessage(context, error.message);
      }
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Promo gagal diperbarui. Periksa koneksi server.');
      }
    }
  }

  // ============================================================
  // ADMIN: TARIF UTILITAS
  // ============================================================

  Future<void> editUtilityFee() async {
    var input = decimalInput(utilityFee);
    String? error;

    final fee = await showDialog<double>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tarif Listrik & Air'),
          content: TextFormField(
            initialValue: input,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Tarif tetap / bulan',
              errorText: error,
            ),
            onChanged: (value) {
              input = value;
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final normalized = input.trim().replaceAll(',', '.');

                final value = double.tryParse(normalized);

                if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(normalized) ||
                    value == null ||
                    value > 9999999999.99) {
                  setDialogState(() {
                    error = 'Isi tarif 0–9.999.999.999,99 (maks. 2 desimal).';
                  });
                  return;
                }

                Navigator.pop(dialogContext, value);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (fee == null || !mounted) return;

    try {
      await ApiService.put('settings', {'utility_fee': fee});

      await DbSync.refreshAfterWrite();

      if (mounted) {
        showMessage(context, 'Tarif listrik & air diperbarui.');

        setState(() {});
      }
    } on ApiException catch (error) {
      if (mounted) {
        showMessage(context, error.message);
      }
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Tarif tidak berhasil diperbarui. Periksa koneksi server.',
        );
      }
    }
  }

  // ============================================================
  // CHIP NOMOR KAMAR
  // ============================================================

  Widget roomChip(Room room, {required bool alreadyAssigned}) {
    final color = roomColor(room.status);

    final canBook =
        room.status == 'Kosong' && !widget.isAdmin && !alreadyAssigned;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: canBook ? () => bookRoom(room) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Text(
          '${room.number} • ${room.status}',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);

    final maxDisc = roomTypes.isEmpty
        ? 0
        : roomTypes
              .map((type) => type.discount)
              .reduce((a, b) => a > b ? a : b);

    final query = _search.text.trim().toLowerCase();
    final budgetText = _budget.text.trim();

    final validBudget = RegExp(r'^(?:[0-9]+|[0-9]{1,3}(?:\.[0-9]{3})+)$')
        .hasMatch(budgetText);

    final budget = validBudget
        ? int.tryParse(budgetText.replaceAll('.', ''))
        : null;

    final invalidBudget = budgetText.isNotEmpty && budget == null;

    final filtering =
        query.isNotEmpty ||
        budgetText.isNotEmpty ||
        _onlyVacant ||
        _withAc ||
        _privateBath ||
        _selectedFacilities.isNotEmpty;

    final alreadyAssigned = widget.user != null && roomOf(widget.user!) != null;

    // Kelompokkan kamar berdasarkan indeks tipe kamar.
    final roomsByType = <int, List<Room>>{};

    for (final room in rooms) {
      (roomsByType[room.typeIndex] ??= []).add(room);
    }

    // Terapkan filter pencarian, harga, dan fasilitas.
    final matches = <int, List<Room>>{};

    for (var index = 0; index < roomTypes.length; index++) {
      final type = roomTypes[index];

      if (invalidBudget ||
          (_withAc && !type.ac) ||
          (_privateBath && !type.wcDalam) ||
          !_selectedFacilities.every(
            (facility) => type.facilities.contains(facility),
          ) ||
          (budget != null && _monthlyPrice(type) > budget)) {
        continue;
      }

      final typeMatches = type.name.toLowerCase().contains(query);

      final group = (roomsByType[index] ?? [])
          .where(
            (room) =>
                (!_onlyVacant || room.status == 'Kosong') &&
                (typeMatches || room.number.toLowerCase().contains(query)),
          )
          .toList();

      final emptyCategory = !roomsByType.containsKey(index);

      if (group.isNotEmpty ||
          (emptyCategory &&
              (!filtering ||
                  (widget.isAdmin && typeMatches && !_onlyVacant)))) {
        matches[index] = group;
      }
    }

    final resultCount = matches.values.fold<int>(
      0,
      (sum, group) => sum + group.length,
    );

    // ==========================================================
    // PENGURUTAN HARGA
    //
    // Bandingkan total biaya bulanan:
    // harga setelah diskon + utilitas.
    //
    // Harga terendah ditampilkan paling atas.
    // Jika nominal sama, nama tipe kamar menjadi pembanding.
    // ==========================================================

    final orderedMatches = matches.entries.toList()
      ..sort((a, b) {
        final priceA = _monthlyPrice(roomTypes[a.key]);
        final priceB = _monthlyPrice(roomTypes[b.key]);

        final priceComparison = priceA.compareTo(priceB);

        if (priceComparison != 0) {
          return priceComparison;
        }

        final nameA = roomTypes[a.key].name.toLowerCase();
        final nameB = roomTypes[b.key].name.toLowerCase();

        return nameA.compareTo(nameB);
      });

    return WorkspacePage(
      appBar: AppBar(
        title: Text(
          widget.isAdmin ? 'Kamar & Harga (Admin)' : 'Cek Kamar & Harga',
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  TextButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Banner katalog.
                StayBanner(
                  label: 'Katalog kamar',
                  title: '${vacantCount()} kamar tersedia',
                  detail: maxDisc > 0
                      ? 'Diskon tipe kamar hingga '
                            '${decimalInput(maxDisc)}%'
                      : 'Harga sewa dan fasilitas per tipe kamar',
                ),

                const SizedBox(height: 12),

                // Info untuk pengunjung.
                if (widget.user == null && !widget.isAdmin)
                  const Card(
                    color: lightGreen,
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'Untuk booking kamar, silakan login '
                        'atau daftar akun terlebih dahulu.',
                      ),
                    ),
                  ),

                // Tombol pengelolaan admin.
                if (widget.isAdmin)
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: manageFacilities,
                        icon: const Icon(Icons.tune),
                        label: const Text('Kelola Fasilitas'),
                      ),
                      FilledButton.icon(
                        onPressed: addRoomType,
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah Jenis Kamar'),
                      ),
                    ],
                  ),

                // Panel tarif utilitas untuk admin.
                if (widget.isAdmin)
                  Card(
                    color: lightGreen,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const Icon(Icons.bolt_outlined, color: primaryGreen),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Tarif Listrik & Air (tetap)',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  '${formatRupiah(utilityFee)} / bulan '
                                  '• sudah masuk tagihan kamar',
                                ),
                                const Text(
                                  'Setiap kategori dapat ditambah kamar, '
                                  'dan harga atau diskonnya dapat diubah.',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit tarif utilitas',
                            onPressed: editUtilityFee,
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (alreadyAssigned)
                  const ListTile(
                    leading: Icon(Icons.home_outlined),
                    title: Text(
                      'Anda sudah memiliki kamar atau booking aktif.',
                    ),
                  ),

                // Pencarian.
                TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    labelText: 'Cari tipe atau nomor kamar',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (_) => setState(() {}),
                ),

                const SizedBox(height: 10),

                // Filter anggaran.
                TextField(
                  controller: _budget,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Anggaran maksimal per bulan',
                    prefixText: 'Rp ',
                    hintText: 'Contoh 1.500.000',
                    errorText: invalidBudget
                        ? 'Masukkan nominal rupiah bulat.'
                        : null,
                  ),
                  onChanged: (_) => setState(() {}),
                ),

                const SizedBox(height: 8),

                // Filter fasilitas.
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('Hanya kosong'),
                      selected: _onlyVacant,
                      onSelected: (value) {
                        setState(() {
                          _onlyVacant = value;
                        });
                      },
                    ),
                    FilterChip(
                      label: const Text('AC'),
                      selected: _withAc,
                      onSelected: (value) {
                        setState(() {
                          _withAc = value;
                        });
                      },
                    ),
                    FilterChip(
                      label: const Text('WC dalam'),
                      selected: _privateBath,
                      onSelected: (value) {
                        setState(() {
                          _privateBath = value;
                        });
                      },
                    ),
                    ..._facilityOptions
                        .where(
                          (facility) =>
                              facility != 'AC' && facility != 'WC Dalam',
                        )
                        .map(
                          (facility) => FilterChip(
                            label: Text(facility),
                            selected: _selectedFacilities.contains(facility),
                            onSelected: (value) {
                              setState(() {
                                if (value) {
                                  _selectedFacilities.add(facility);
                                } else {
                                  _selectedFacilities.remove(facility);
                                }
                              });
                            },
                          ),
                        ),
                  ],
                ),

                // Jumlah hasil filter.
                if (filtering)
                  Row(
                    children: [
                      Expanded(child: Text('$resultCount kamar cocok')),
                      TextButton(
                        onPressed: _resetFilters,
                        child: const Text('Hapus filter'),
                      ),
                    ],
                  ),

                // Tidak ada hasil pencarian.
                if (roomTypes.isNotEmpty && matches.isEmpty && !invalidBudget)
                  const EmptyState(
                    icon: Icons.search_off,
                    message:
                        'Tidak ada kamar yang cocok. '
                        'Coba ubah filter Anda.',
                  ),

                if (roomTypes.isEmpty)
                  const EmptyState(
                    icon: Icons.door_front_door_outlined,
                    message: 'Belum ada tipe kamar yang terdaftar.',
                  ),

                // Keterangan pengurutan.
                if (orderedMatches.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        const Icon(Icons.sort, size: 19, color: primaryGreen),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Harga terendah ke tertinggi',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: primaryGreen,
                            ),
                          ),
                        ),
                        Text(
                          '${orderedMatches.length} tipe kamar',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                // ==================================================
                // KARTU TIPE KAMAR
                // Data ditampilkan mengikuti orderedMatches.
                // ==================================================
                ...orderedMatches.map((entry) {
                  final i = entry.key;
                  final type = roomTypes[i];
                  final typeRooms = entry.value;

                  final vacant = typeRooms
                      .where((room) => room.status == 'Kosong')
                      .length;

                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  color: lightGreen,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: type.photos.isNotEmpty
                                    ? Image.network(
                                        type.photos.first.url,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) {
                                              return const Icon(
                                                Icons.bed_outlined,
                                                color: primaryGreen,
                                                size: 28,
                                              );
                                            },
                                      )
                                    : Icon(
                                        type.wcDalam
                                            ? Icons.king_bed_outlined
                                            : type.ac
                                            ? Icons.ac_unit
                                            : Icons.bed_outlined,
                                        color: primaryGreen,
                                        size: 28,
                                      ),
                              ),

                              const SizedBox(width: 12),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      type.name,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '$vacant kamar tersedia dari '
                                      '${typeRooms.length} kamar',
                                      style: TextStyle(
                                        color: vacant > 0
                                            ? Colors.green.shade700
                                            : Colors.red.shade700,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                  ],
                                ),
                              ),

                              if (type.discount > 0)
                                Pill(
                                  text: 'Hemat ${decimalInput(type.discount)}%',
                                  color: Colors.red,
                                ),

                              if (widget.isAdmin)
                                IconButton(
                                  tooltip: 'Edit kategori dan harga',
                                  onPressed: () => editType(i),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          // Rating dan jumlah suka ditempatkan di bawah baris utama
                          // agar tidak terjepit pada layar ponsel yang sempit.
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: Colors.amber,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${type.averageRating.toStringAsFixed(1)} (${type.reviewCount})',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.favorite_rounded,
                                    color: Colors.pink,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${type.favoriteCount} suka',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          // Fasilitas tipe kamar.
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children:
                                (type.facilities.isNotEmpty
                                        ? type.facilities
                                        : <String>[
                                            if (type.ac) 'AC',
                                            if (type.wcDalam) 'WC Dalam',
                                          ])
                                    .map(
                                      (facility) => Pill(
                                        text: facility,
                                        color: Colors.teal,
                                      ),
                                    )
                                    .toList(),
                          ),

                          const SizedBox(height: 14),

                          if (type.discount > 0)
                            Text(
                              'Sewa awal ${formatRupiah(type.price)}',
                              style: const TextStyle(
                                color: Colors.grey,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),

                          // Harga total bulanan.
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Text(
                                  formatRupiah(type.monthlyTotal(utilityFee)),
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: primaryGreen,
                                  ),
                                ),
                              ),
                              const Text(
                                '/ bulan',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),

                          Text(
                            'Sewa ${formatRupiah(type.finalPrice)} '
                            '+ utilitas '
                            '${formatRupiah(type.monthlyUtilities(utilityFee))} '
                            'per bulan',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),

                          const SizedBox(height: 8),

                          // Detail dan galeri.
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RoomTypeDetailPage(
                                        roomType: type,
                                        rooms: typeRooms,
                                        user: widget.user,
                                      ),
                                    ),
                                  ).then((_) {
                                    if (mounted) setState(() {});
                                  });
                                },
                                icon: const Icon(Icons.photo_library_outlined),
                                label: const Text('Detail & Galeri'),
                              ),
                            ],
                          ),

                          const Divider(height: 24),

                          // Nomor kamar.
                          if (typeRooms.isEmpty)
                            const Text(
                              'Belum ada kamar pada kategori ini.',
                              style: TextStyle(color: Colors.grey),
                            )
                          else
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: typeRooms
                                  .map(
                                    (room) => roomChip(
                                      room,
                                      alreadyAssigned: alreadyAssigned,
                                    ),
                                  )
                                  .toList(),
                            ),

                          // Kontrol admin.
                          if (widget.isAdmin) ...[
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                onPressed: () => addRoom(i),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Tambah kamar'),
                              ),
                            ),
                          ] else if (widget.user != null &&
                              !alreadyAssigned &&
                              vacant > 0)
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'Pilih nomor kamar yang tersedia '
                                'untuk memulai booking.',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),

                // ==================================================
                // PROMO HEMAT
                // ==================================================
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Promo Hemat',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (widget.isAdmin)
                              TextButton.icon(
                                onPressed: editPromotions,
                                icon: const Icon(Icons.tune, size: 18),
                                label: const Text('Atur promo'),
                              ),
                          ],
                        ),

                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.savings_outlined,
                            color: primaryGreen,
                          ),
                          title: const Text('Sewa 6 bulan di muka'),
                          subtitle: Text(
                            'Diskon tambahan '
                            '${decimalInput(durationDiscount6Months)}% '
                            'dari nilai sewa.',
                          ),
                        ),

                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.workspace_premium_outlined,
                            color: primaryGreen,
                          ),
                          title: const Text('Sewa 12 bulan di muka'),
                          subtitle: Text(
                            'Diskon tambahan '
                            '${decimalInput(durationDiscount12Months)}% '
                            'dari nilai sewa.',
                          ),
                        ),

                        ...promoVouchers.map(
                          (voucher) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.confirmation_number_outlined,
                              color: primaryGreen,
                            ),
                            title: Text(voucher.code),
                            subtitle: Text(
                              voucher.isActive
                                  ? 'Diskon '
                                        '${decimalInput(voucher.discountPercent)}% '
                                        '• masukkan kode saat booking.'
                                  : 'Voucher sedang tidak aktif.',
                            ),
                            trailing: voucher.isActive
                                ? const Icon(
                                    Icons.check_circle,
                                    color: Colors.green,
                                    size: 18,
                                  )
                                : const Icon(
                                    Icons.pause_circle_outline,
                                    color: Colors.grey,
                                    size: 18,
                                  ),
                          ),
                        ),

                        const Text(
                          'Promo hanya mengurangi biaya sewa. '
                          'Biaya listrik dan air tetap dihitung penuh. '
                          'Estimasi serta tagihan akhir mengikuti '
                          'perhitungan server.',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),

                // ==================================================
                // LOKASI KOS
                // ==================================================
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.location_on_outlined,
                      color: primaryGreen,
                    ),
                    title: const Text(
                      'Lokasi Kos',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(kosLocationName),
                    trailing: const Icon(Icons.open_in_new),
                    onTap: () => openKosMap(context),
                  ),
                ),

                const SizedBox(height: 4),

                // ==================================================
                // KONTAK PEMILIK DAN GOOGLE MAPS
                // ==================================================
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: ownerPhone.isEmpty
                          ? null
                          : () => openWhatsApp(
                              context,
                              message:
                                  'Halo, saya ingin bertanya '
                                  'tentang harga dan ketersediaan '
                                  'kamar kos.',
                            ),
                      icon: const Icon(Icons.chat),
                      label: const Text('WhatsApp Pemilik'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryGreen,
                        foregroundColor: Colors.white,
                      ),
                    ),

                    OutlinedButton.icon(
                      onPressed: () => openKosMap(context),
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Buka Google Maps'),
                    ),
                  ],
                ),

                const SizedBox(height: 12),
              ],
            ),
    );
  }
}
