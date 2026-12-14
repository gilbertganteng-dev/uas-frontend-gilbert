// ============================================================
// CUSTOMER DRAWER (menu ringkas penghuni)
// Sengaja dibuat sedikit supaya penghuni tidak bingung (arahan dosen).
// ============================================================

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../pages.dart';
import '../../services/auth_session.dart';

class CustomerDrawer extends StatelessWidget {
  final UserAccount user;

  const CustomerDrawer({super.key, required this.user});

  // Satu baris menu: tutup drawer lalu buka halaman tujuan
  Widget item(BuildContext context, IconData icon, String title, Widget page) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      onTap: () {
        final nav = Navigator.of(context);
        if (Scaffold.of(context).isDrawerOpen) nav.pop();
        nav.push(MaterialPageRoute(builder: (context) => page));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final room = roomOf(user);

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Header drawer
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              color: inkGreen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.person, color: primaryGreen, size: 30),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    room == null ? 'Calon Penghuni' : 'Penghuni',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dashboard_outlined),
              title: const Text('Dashboard'),
              selected: true,
              onTap: () => Scaffold.of(context).closeDrawer(),
            ),
            // Penghuni aktif juga boleh melihat katalog, rating, favorit, dan ulasan.
            item(context, Icons.meeting_room_outlined, 'Cek Kamar & Harga', RoomListPage(user: user)),
            item(context, Icons.receipt_long_outlined, 'Iuran & Riwayat', MyIuranPage(user: user)),
            item(context, Icons.rate_review_outlined, 'Isi Ulasan', const ResidentReviewsPage()),
            item(context, Icons.calendar_month_outlined, 'Kalender Ketersediaan', const AvailabilityCalendarPage()),
            item(context, Icons.chat_outlined, 'Chat Pengelola', const ChatPage()),
            if (room != null) item(context, Icons.description_outlined, 'Kontrak Sewa PDF', ContractPage(user: user, room: room)),
            // Calon penghuni dan penghuni sama-sama dapat mengirim laporan kerusakan.
            item(context, Icons.build_outlined, 'Lapor Kerusakan', ComplaintsPage(user: user)),
            item(context, Icons.campaign_outlined, 'Pengumuman & Peraturan', const AnnouncementsPage()),
            item(context, Icons.person_outline, 'Profil Akun', ProfilePage(user: user)),
            const Divider(height: 8),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Keluar'),
              onTap: () async {
                await AuthSession.signOut();
                if (!context.mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginPage()),
                  (route) => false,
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
