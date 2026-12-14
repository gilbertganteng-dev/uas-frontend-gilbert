
import 'package:flutter/material.dart';
import 'dart:math' as math;

import '../../core/constants.dart';
import '../../core/app_transitions.dart';
import '../auth/login_page.dart';
import '../auth/register_page.dart';
import 'room_list_page.dart';

/// Beranda publik untuk calon penghuni sebelum masuk ke akun.
class GuestHomePage extends StatelessWidget {
  const GuestHomePage({super.key});

  // ============================================================
  // NAVIGASI
  // ============================================================

  void _openRooms(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const RoomListPage(onlyVacant: true),
      ),
    );
  }

  void _openLogin(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginPage(),
      ),
    );
  }

  void _openRegister(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const RegisterPage(),
      ),
    );
  }

  void _openAllRooms(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const RoomListPage(),
      ),
    );
  }

  // ============================================================
  // BUILD HALAMAN UTAMA
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 760;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F5),

      body: FadeSlideIn(
        duration: const Duration(milliseconds: 650),
        distance: 22,
        child: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _header(context, wide),
              ),
              SliverToBoxAdapter(
                child: _hero(context, wide),
              ),
              SliverToBoxAdapter(
                child: _searchStrip(context),
              ),
              SliverToBoxAdapter(
                child: _sectionIntro(context),
              ),
              SliverToBoxAdapter(
                child: _benefits(context, wide),
              ),
              SliverToBoxAdapter(
                child: _howItWorks(context, wide),
              ),
              SliverToBoxAdapter(
                child: _footer(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _header(BuildContext context, bool wide) {
    final horizontalPadding = wide
        ? math.min(48.0, MediaQuery.sizeOf(context).width * .07)
        : 20.0;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 14,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: primaryGreen,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.home_work_rounded,
              color: Colors.white,
              size: 23,
            ),
          ),

          const SizedBox(width: 10),

          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'KosFinance',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: inkGreen,
                  letterSpacing: -.5,
                ),
              ),
              Text(
                'Temukan tempat pulangmu',
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xFF718078),
                ),
              ),
            ],
          ),

          const Spacer(),

          if (wide) ...[
            AnimatedPress(
              child: TextButton(
                onPressed: () => _openAllRooms(context),
                child: const Text('Jelajahi Kamar'),
              ),
            ),

            const SizedBox(width: 8),

            AnimatedPress(
              child: OutlinedButton(
                onPressed: () => _openLogin(context),
                child: const Text('Masuk'),
              ),
            ),

            const SizedBox(width: 8),

            AnimatedPress(
              child: FilledButton(
                onPressed: () => _openRegister(context),
                child: const Text('Daftar'),
              ),
            ),
          ] else ...[
            AnimatedPress(
              child: TextButton(
                onPressed: () => _openLogin(context),
                child: const Text('Masuk'),
              ),
            ),

            AnimatedPress(
              child: FilledButton.tonal(
                onPressed: () => _openRegister(context),
                child: const Text('Daftar'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // HERO SECTION
  // ============================================================

  Widget _hero(BuildContext context, bool wide) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        wide ? 48 : 18,
        10,
        wide ? 48 : 18,
        0,
      ),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: 300,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF174E40),
              Color(0xFF28745C),
              Color(0xFF559477),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: primaryGreen.withValues(alpha: .18),
              blurRadius: 28,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              right: -35,
              top: -55,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: .07),
                ),
              ),
            ),

            Positioned(
              right: 35,
              bottom: -75,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: .06),
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.all(wide ? 42 : 25),
              child: wide
                  ? Row(
                      children: [
                        Expanded(
                          child: _heroCopy(context, true),
                        ),
                        const SizedBox(width: 24),
                        _heroIllustration(240),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _heroCopy(context, false),
                        const SizedBox(height: 20),
                        Align(
                          alignment: Alignment.centerRight,
                          child: _heroIllustration(130),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroCopy(BuildContext context, bool wide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: Colors.white24,
            ),
          ),
          child: const Text(
            'NYAMAN • PRAKTIS • TERPERCAYA',
            style: TextStyle(
              color: Color(0xFFE5F4E9),
              fontSize: 10,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),

        const SizedBox(height: 20),

        Text(
          'Cari kos nyaman,\nmulai hidup baru.',
          style: TextStyle(
            color: Colors.white,
            fontSize: wide ? 39 : 32,
            height: 1.12,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.1,
          ),
        ),

        const SizedBox(height: 13),

        const Text(
          'Temukan kamar yang sesuai kebutuhan dan anggaranmu. '
          'Lihat fasilitas, cek harga, lalu booking dengan mudah.',
          style: TextStyle(
            color: Color(0xFFE1EEE6),
            fontSize: 14,
            height: 1.6,
          ),
        ),

        const SizedBox(height: 22),

        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            AnimatedPress(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE9C98D),
                  foregroundColor: const Color(0xFF244638),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                ),
                onPressed: () => _openRooms(context),
                icon: const Icon(Icons.search_rounded),
                label: const Text(
                  'Cari Kamar',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),

            AnimatedPress(
              child: OutlinedButton(
                onPressed: () => _openRegister(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(
                    color: Colors.white70,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                ),
                child: const Text('Buat Akun'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _heroIllustration(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(size * .28),
        border: Border.all(
          color: Colors.white24,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.home_work_rounded,
            size: size * .58,
            color: const Color(0xFFFFE2AE),
          ),

          Positioned(
            bottom: size * .13,
            right: size * .13,
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: const BoxDecoration(
                color: Color(0xFFE9C98D),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.key_rounded,
                color: inkGreen,
                size: size * .13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH STRIP
  // ============================================================

  Widget _searchStrip(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 920,
          ),
          child: Material(
            color: Colors.white,
            elevation: 3,
            shadowColor: Colors.black.withValues(alpha: .05),
            borderRadius: BorderRadius.circular(20),
            child: AnimatedPress(
              pressedScale: .985,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openRooms(context),
                child: Padding(
                  padding: const EdgeInsets.all(17),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF3ED),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.manage_search_rounded,
                          color: primaryGreen,
                          size: 27,
                        ),
                      ),

                      const SizedBox(width: 13),

                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mulai pencarian kos',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: inkGreen,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Filter harga, fasilitas, dan ketersediaan kamar',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: primaryGreen,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // SECTION INTRO
  // ============================================================

  Widget _sectionIntro(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 36, 22, 16),
      child: Column(
        children: [
          const Text(
            'KENAPA KOSFINANCE?',
            style: TextStyle(
              color: Color(0xFF9A7448),
              fontSize: 10,
              letterSpacing: 1.7,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Cari kos jadi lebih tenang',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w900,
              color: inkGreen,
              letterSpacing: -.6,
            ),
          ),

          const SizedBox(height: 7),

          const Text(
            'Semua informasi penting kamar bisa kamu lihat '
            'sebelum memutuskan.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black54,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BENEFITS
  // ============================================================

  Widget _benefits(BuildContext context, bool wide) {
    final items = [
      (
        Icons.fact_check_outlined,
        'Informasi Jelas',
        'Lihat harga dan fasilitas kamar secara transparan.',
      ),
      (
        Icons.tune_rounded,
        'Cari Sesuai Kebutuhan',
        'Gunakan filter untuk menemukan kamar yang cocok.',
      ),
      (
        Icons.calendar_month_rounded,
        'Cek Ketersediaan',
        'Lihat status kamar sebelum mengajukan booking.',
      ),
      (
        Icons.support_agent_rounded,
        'Mudah Menghubungi',
        'Hubungi pengelola jika butuh informasi lebih lanjut.',
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          // Gunakan lebar layout aktual, bukan MediaQuery global.
          // Saat Chrome mengubah ukuran viewport, MediaQuery dapat
          // sementara melaporkan lebar sangat kecil sehingga rumus
          // (screenWidth - 54) / 2 menghasilkan lebar negatif.
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableWidth = constraints.maxWidth;

              // Abaikan satu frame transisi saat viewport belum memiliki
              // lebar yang layak. Konten akan muncul lagi setelah layout stabil.
              if (!availableWidth.isFinite || availableWidth < 100) {
                return const SizedBox.shrink();
              }

              final double cardWidth;
              if (wide) {
                cardWidth = math.min(220.0, availableWidth);
              } else if (availableWidth >= 300) {
                cardWidth = (availableWidth - 14) / 2;
              } else {
                // Pada ponsel sangat sempit, tampilkan satu kolom agar
                // teks tetap terbaca dan tidak memaksa lebar negatif.
                cardWidth = availableWidth;
              }

              final cards = items.map((item) {
                return SizedBox(
                  width: cardWidth,
                  child: AnimatedPress(
                    pressedScale: .97,
                    child: Container(
                      padding: const EdgeInsets.all(17),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFE7ECE7),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .025),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3ED),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              item.$1,
                              color: primaryGreen,
                            ),
                          ),
                          const SizedBox(height: 13),
                          Text(
                            item.$2,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: inkGreen,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            item.$3,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.45,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList();

              return Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                runSpacing: 14,
                children: cards,
              );
            },
          ),
        ),
      ),
    );
  }

  // ============================================================
  // HOW IT WORKS
  // ============================================================

  Widget _howItWorks(BuildContext context, bool wide) {
    return Container(
      margin: const EdgeInsets.only(top: 38),
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 32),
      color: const Color(0xFFEDF3EE),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 900,
          ),
          child: Column(
            children: [
              const Text(
                'TIGA LANGKAH MUDAH',
                style: TextStyle(
                  color: Color(0xFF9A7448),
                  fontSize: 10,
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Dari cari kamar sampai booking',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: inkGreen,
                ),
              ),

              const SizedBox(height: 22),

              Wrap(
                alignment: WrapAlignment.center,
                spacing: 18,
                runSpacing: 18,
                children: [
                  _step(
                    '01',
                    Icons.search_rounded,
                    'Jelajahi',
                    'Temukan kamar dan bandingkan fasilitas.',
                  ),

                  _step(
                    '02',
                    Icons.person_add_alt_1_rounded,
                    'Daftar akun',
                    'Buat akun calon penghuni KosFinance.',
                  ),

                  _step(
                    '03',
                    Icons.event_available_rounded,
                    'Ajukan booking',
                    'Pilih kamar dan kirim permohonan booking.',
                  ),
                ].map((widget) {
                  return SizedBox(
                    width: wide ? 260 : 300,
                    child: widget,
                  );
                }).toList(),
              ),

              const SizedBox(height: 24),

              AnimatedPress(
                child: FilledButton.icon(
                  onPressed: () => _openRooms(context),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Lihat Kamar Tersedia'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _step(
    String number,
    IconData icon,
    String title,
    String desc,
  ) {
    return AnimatedPress(
      pressedScale: .98,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Text(
                  number,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF9A7448),
                  ),
                ),

                const SizedBox(height: 6),

                Icon(
                  icon,
                  color: primaryGreen,
                  size: 25,
                ),
              ],
            ),

            const SizedBox(width: 13),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: inkGreen,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    desc,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // FOOTER
  // ============================================================

  Widget _footer(BuildContext context) {
    return Container(
      color: inkGreen,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.home_work_rounded,
                color: Color(0xFFE9C98D),
              ),

              SizedBox(width: 8),

              Text(
                'KosFinance',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ],
          ),

          const SizedBox(height: 7),

          const Text(
            'Temukan kamar yang tepat untuk cerita barumu.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFFD3E1D8),
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 14),

          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              AnimatedPress(
                child: TextButton(
                  onPressed: () => _openLogin(context),
                  child: const Text(
                    'Masuk',
                    style: TextStyle(
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

              AnimatedPress(
                child: TextButton(
                  onPressed: () => _openRegister(context),
                  child: const Text(
                    'Daftar akun',
                    style: TextStyle(
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const Text(
            '© KosFinance',
            style: TextStyle(
              color: Color(0xFFAFC5B7),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
