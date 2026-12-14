import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';
import '../../widgets/workspace_page.dart';

class ChatPage extends StatefulWidget {
  final bool isAdmin;

  const ChatPage({super.key, this.isAdmin = false});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _message = TextEditingController();
  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _messages = [];
  int? _conversationId;
  String _conversationTitle = 'Chat Pengelola';
  bool _loading = true;
  bool _sending = false;
  bool _refreshing = false;
  String? _error;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _initialize();
    // Polling ringan agar pesan masuk dan daftar percakapan ikut diperbarui
    // tanpa pengguna harus menekan tombol refresh.
    _pollTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _refresh(silent: true),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _message.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      if (!widget.isAdmin) {
        final created = await ApiService.post('conversations', const {});
        final data = created['data'];
        if (data is Map) {
          _conversationId = int.tryParse(data['id'].toString());
        }
      }
      await _loadConversations();
      if (!widget.isAdmin && _conversationId != null) {
        await _loadMessages(_conversationId!);
        await _loadConversations();
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadConversations() async {
    final response = await ApiService.get('conversations');
    final data = response['data'];
    _conversations = data is List
        ? data
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
        : [];
    if (mounted) setState(() {});
  }

  Future<void> _loadMessages(int id) async {
    final response = await ApiService.get('conversations/$id/messages');
    final data = response['data'];
    if (!mounted) return;
    setState(() {
      _messages = data is List
          ? data
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList()
          : [];
    });
  }

  Future<void> _selectConversation(
    Map<String, dynamic> conversation,
  ) async {
    final id = int.tryParse(conversation['id'].toString());
    if (id == null) return;

    final user = conversation['user'] is Map
        ? Map<String, dynamic>.from(conversation['user'])
        : <String, dynamic>{};

    setState(() {
      _conversationId = id;
      _conversationTitle =
          (user['name'] ?? conversation['subject'] ?? 'Chat').toString();
      _loading = true;
      _messages.clear();
    });

    try {
      await _loadMessages(id);
      await _loadConversations();
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!mounted || _refreshing || _loading || _sending) return;
    _refreshing = true;
    try {
      final id = _conversationId;
      // Muat pesan lebih dulu agar status baca diperbarui di server,
      // kemudian ambil ulang jumlah pesan belum dibaca di kotak masuk.
      if (id != null) await _loadMessages(id);
      await _loadConversations();
      await DbSync.loadNotifications();
    } on ApiException catch (error) {
      if (!silent && mounted) showMessage(context, error.message);
    } catch (error) {
      if (!silent && mounted) showMessage(context, error.toString());
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _send() async {
    final id = _conversationId;
    final body = _message.text.trim();
    if (id == null || body.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await ApiService.post(
        'conversations/$id/messages',
        {'body': body},
      );
      _message.clear();
      await _loadMessages(id);
      await _loadConversations();
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (error) {
      if (mounted) showMessage(context, error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  int _unreadCount(Map<String, dynamic> conversation) =>
      int.tryParse((conversation['unread_count'] ?? 0).toString()) ?? 0;

  String _formatMessageTime(DateTime time) {
    final now = DateTime.now();
    final clock = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    if (time.year == now.year && time.month == now.month && time.day == now.day) {
      return 'Hari ini, $clock';
    }
    return '${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')}/${time.year} $clock';
  }

  Widget _inbox() => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Text(
            'Kotak Masuk Penghuni',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_conversations.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Belum ada percakapan.'),
              ),
            ),
          ..._conversations.map((conversation) {
            final user = conversation['user'] is Map
                ? conversation['user'] as Map
                : const {};
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.person_outline),
                ),
                title: Text((user['name'] ?? 'Penghuni').toString()),
                subtitle: Text(
                  (conversation['last_message'] ??
                          conversation['subject'] ??
                          'Belum ada pesan')
                      .toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_unreadCount(conversation) > 0)
                      Container(
                        constraints: const BoxConstraints(minWidth: 24),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                        decoration: BoxDecoration(
                          color: primaryGreen,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _unreadCount(conversation) > 99 ? '99+' : '${_unreadCount(conversation)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => _selectConversation(conversation),
              ),
            );
          }),
        ],
      );

  Widget _thread() => Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? const Center(
                        child: Text('Mulai percakapan dengan mengirim pesan.'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final item = _messages[index];
                          final mine = item['is_mine'] == true;
                          final time = DateTime.tryParse(
                            (item['created_at'] ?? '').toString(),
                          )?.toLocal();

                          return Align(
                            alignment: mine
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 340),
                              margin: const EdgeInsets.only(bottom: 9),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: mine
                                    ? primaryGreen.withValues(alpha: 0.12)
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (!mine)
                                    Text(
                                      (item['sender_name'] ?? 'Pengelola')
                                          .toString(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  Text((item['body'] ?? '').toString()),
                                  if (time != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 5),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          Text(
                                            _formatMessageTime(time),
                                            style: const TextStyle(fontSize: 10, color: Colors.grey),
                                          ),
                                          if (mine) ...[
                                            const SizedBox(width: 5),
                                            Icon(
                                              item['read_at'] != null
                                                  ? Icons.done_all
                                                  : Icons.check,
                                              size: 14,
                                              color: item['read_at'] != null
                                                  ? primaryGreen
                                                  : Colors.grey,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              item['read_at'] != null ? 'Dibaca' : 'Terkirim',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: item['read_at'] != null ? primaryGreen : Colors.grey,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _message,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Tulis pesan...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) => WorkspacePage(
        appBar: AppBar(
          title: Text(
            widget.isAdmin
                ? (_conversationId == null
                    ? 'Chat Penghuni'
                    : _conversationTitle)
                : 'Chat dengan Pengelola',
          ),
          actions: [
            IconButton(
              tooltip: 'Muat ulang chat',
              onPressed: () => _refresh(),
              icon: const Icon(Icons.refresh),
            ),
          ],
          leading: widget.isAdmin && _conversationId != null
              ? IconButton(
                  onPressed: () => setState(() {
                    _conversationId = null;
                    _messages.clear();
                  }),
                  icon: const Icon(Icons.arrow_back),
                )
              : null,
        ),
        body: _loading && _conversations.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : widget.isAdmin && _conversationId == null
                    ? _inbox()
                    : _conversationId == null
                        ? const Center(
                            child: Text('Percakapan tidak tersedia.'),
                          )
                        : _thread(),
      );
}
