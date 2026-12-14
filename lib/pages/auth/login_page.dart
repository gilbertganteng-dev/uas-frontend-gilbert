
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/auth_session.dart';
import '../../widgets/workspace_page.dart';
import '../pages.dart';
import '../../core/constants.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();

  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  // ============================================================
  // KEMBALI KE HALAMAN SEBELUMNYA
  // ============================================================

  void _goBack() {
    if (_busy) return;

    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }

    // After logout, LoginPage can become the root route. In that case there
    // is no previous page to pop, so explicitly return to the public homepage.
    navigator.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const GuestHomePage()),
    );
  }

  // ============================================================
  // LOGIN
  // ============================================================

  Future<void> _login() async {
    if (_busy) return;

    if (_identifier.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() {
        _error = 'Isi username atau email dan kata sandi Anda.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final response = await ApiService.post('auth/login', {
        'identifier': _identifier.text.trim(),
        'password': _password.text,
        'device_name': 'KosFinance Flutter',
      });

      final data = response['data'];

      if (data is! Map<String, dynamic>) {
        throw const ApiException('Respons login tidak valid.');
      }

      await AuthSession.saveSession(data);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const StartupGate(restoreSession: false),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final form = AutofillGroup(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Masuk ke akun',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.7,
              ),
            ),

            const SizedBox(height: 24),

            TextField(
              controller: _identifier,
              autofillHints: const [AutofillHints.username],
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Username atau email',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),

            const SizedBox(height: 14),

            TextField(
              controller: _password,
              obscureText: _hidden,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _login(),
              decoration: InputDecoration(
                labelText: 'Kata sandi',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _hidden
                      ? 'Tampilkan kata sandi'
                      : 'Sembunyikan kata sandi',
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () {
                    setState(() => _hidden = !_hidden);
                  },
                ),
              ),
            ),

            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ForgotPasswordPage(),
                          ),
                        ),
                child: const Text('Lupa kata sandi?'),
              ),
            ),

            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),

            FilledButton(
              onPressed: _busy ? null : _login,
              child: Text(
                _busy ? 'Memeriksa akun…' : 'Masuk',
              ),
            ),

            const SizedBox(height: 10),

            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RegisterPage(),
                        ),
                      ),
              child: const Text('Daftar akun penghuni'),
            ),

            const Divider(height: 32),

            TextButton.icon(
              onPressed: _busy
                  ? null
                  : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RoomListPage(),
                        ),
                      ),
              icon: const Icon(Icons.door_front_door_outlined),
              label: const Text('Lihat kamar dan harga'),
            ),
          ],
        ),
      ),
    );

    Widget brand({bool large = false}) => StayBanner(
          large: large,
          label: 'Pengelolaan hunian',
          title: 'KosFinance',
          detail: 'Kamar, tagihan, dan riwayat pembayaran kos Anda.',
        );

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F5),

      // ========================================================
      // APP BAR DENGAN TOMBOL KEMBALI
      // ========================================================

      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F8F5),
        foregroundColor: inkGreen,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Kembali ke beranda',
          icon: const Icon(
            Icons.arrow_back_rounded,
            size: 23,
          ),
          onPressed: _busy ? null : _goBack,
        ),
        title: const Text(
          'Kembali ke beranda',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: LayoutBuilder(
                builder: (context, size) {
                  return size.maxWidth >= 680
                      ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                  child: brand(large: true),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Card(child: form),
                              ),
                            ],
                          ),
                        )
                      : ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: 440,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              brand(),
                              const SizedBox(height: 8),
                              Card(child: form),
                            ],
                          ),
                        );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
