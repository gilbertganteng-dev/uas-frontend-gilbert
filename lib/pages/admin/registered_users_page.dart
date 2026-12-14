import '../../widgets/workspace_page.dart';
// ============================================================
// ADMIN: DAFTAR AKUN PENGHUNI / CALON PENGHUNI
// ============================================================

import 'package:flutter/material.dart';

import '../../data/data.dart';
import '../../widgets/widgets.dart';

class RegisteredUsersPage extends StatefulWidget {
  const RegisteredUsersPage({super.key});

  @override
  State<RegisteredUsersPage> createState() => _RegisteredUsersPageState();
}

class _RegisteredUsersPageState extends State<RegisteredUsersPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    // Semua akun non-admin, diurutkan berdasarkan nama
    final users =
        accounts
            .where(
              (account) =>
                  account.role != 'Admin' &&
                  [
                    account.name,
                    account.username,
                    account.phone,
                    roomOf(account)?.number ?? '',
                  ].any((value) => value.toLowerCase().contains(_search)),
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return WorkspacePage(
      appBar: AppBar(title: const Text('Akun Terdaftar')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Cari nama, username, telepon, atau kamar',
              ),
              onChanged: (value) =>
                  setState(() => _search = value.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: users.isEmpty
                ? const EmptyState(
                    icon: Icons.people_outline,
                    message: 'Tidak ada penghuni yang cocok.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: users.length,
                    itemBuilder: (context, index) {
                      final user = users[index];
                      final room = roomOf(user);
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text(
                              user.name.isEmpty
                                  ? '?'
                                  : user.name[0].toUpperCase(),
                            ),
                          ),
                          title: Text(
                            user.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Username: ${user.username}\nNo. HP: ${user.phone}\n${room == null ? 'Belum booking kamar' : 'Kamar ${room.number} • ${room.status}'}',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.person_outline),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
