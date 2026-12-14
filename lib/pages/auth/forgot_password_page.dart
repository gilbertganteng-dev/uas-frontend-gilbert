import '../../widgets/workspace_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/core.dart';
import '../../services/api_service.dart';
import '../../widgets/widgets.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final emailC = TextEditingController();
  final otpC = TextEditingController();
  final passC = TextEditingController();
  final pass2C = TextEditingController();

  bool _sending = false;
  bool _verifying = false;
  bool _resetting = false;
  bool _otpSent = false;
  bool _otpVerified = false;
  String? _resetToken;

  Future<void> sendOtp() async {
    final email = emailC.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      showMessage(context, 'Masukkan alamat email yang valid.');
      return;
    }

    setState(() => _sending = true);
    try {
      final response = await ApiService.post('auth/forgot-password', {'email': email});
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _otpVerified = false;
        _resetToken = null;
        otpC.clear();
        passC.clear();
        pass2C.clear();
      });
      showMessage(
        context,
        (response['message'] ?? 'Jika email terdaftar, kode OTP akan dikirim. Periksa kotak masuk atau folder spam.').toString(),
      );
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> verifyOtp() async {
    final email = emailC.text.trim().toLowerCase();
    final otp = otpC.text.trim();
    if (email.isEmpty || otp.length != 6) {
      showMessage(context, 'Masukkan email dan kode OTP 6 digit.');
      return;
    }

    setState(() => _verifying = true);
    try {
      final response = await ApiService.post('auth/verify-otp', {
        'email': email,
        'otp': otp,
      });
      final data = response['data'];
      final resetToken = data is Map ? data['reset_token']?.toString() : null;
      if (resetToken == null || resetToken.isEmpty) {
        throw const ApiException('Server tidak mengirimkan sesi reset password. Silakan minta OTP baru.');
      }
      if (!mounted) return;
      setState(() {
        _resetToken = resetToken;
        _otpVerified = true;
      });
      showMessage(context, 'OTP berhasil diverifikasi. Silakan buat password baru.');
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> resetPassword() async {
    final email = emailC.text.trim().toLowerCase();
    if (email.isEmpty || !_otpVerified || _resetToken == null) {
      showMessage(context, 'Verifikasi OTP terlebih dahulu.');
      return;
    }
    if (passC.text.length < 8 ||
        !RegExp(r'[A-Za-z]').hasMatch(passC.text) ||
        !RegExp(r'\d').hasMatch(passC.text)) {
      showMessage(context, 'Password minimal 8 karakter serta mengandung huruf dan angka.');
      return;
    }
    if (passC.text != pass2C.text) {
      showMessage(context, 'Konfirmasi password tidak sama.');
      return;
    }

    setState(() => _resetting = true);
    try {
      final response = await ApiService.post('auth/reset-password', {
        'email': email,
        'reset_token': _resetToken!,
        'password': passC.text,
        'password_confirmation': pass2C.text,
      });
      if (!mounted) return;
      showMessage(context, (response['message'] ?? 'Password berhasil direset. Silakan login.').toString());
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) {
        if (error.statusCode == 422) {
          setState(() {
            _otpSent = false;
            _otpVerified = false;
            _resetToken = null;
            otpC.clear();
          });
        }
        showMessage(context, error.message);
      }
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  void onEmailChanged(String value) {
    if (!_otpSent && !_otpVerified) return;
    setState(() {
      _otpSent = false;
      _otpVerified = false;
      _resetToken = null;
      otpC.clear();
      passC.clear();
      pass2C.clear();
    });
  }

  @override
  void dispose() {
    emailC.dispose();
    otpC.dispose();
    passC.dispose();
    pass2C.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WorkspacePage(
      maxWidth: 640,
      appBar: AppBar(title: const Text('Lupa Password')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Masukkan email yang terdaftar. Kami akan mengirimkan kode OTP 6 digit untuk memverifikasi akun Anda.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: emailC,
            enabled: !_otpVerified,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onChanged: onEmailChanged,
            decoration: const InputDecoration(
              labelText: 'Email terdaftar',
              prefixIcon: Icon(Icons.email_outlined),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: (_sending || _otpVerified) ? null : sendOtp,
            icon: const Icon(Icons.mark_email_read_outlined),
            label: Text(_sending ? 'Mengirim OTP...' : (_otpSent ? 'KIRIM ULANG OTP' : 'KIRIM OTP')),
          ),
          if (_otpSent && !_otpVerified) ...[
            const SizedBox(height: 12),
            const Text(
              'Masukkan kode 6 digit yang dikirim ke email Anda. Kode berlaku selama 10 menit. Periksa juga folder spam.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: otpC,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Kode OTP',
                prefixIcon: Icon(Icons.verified_user_outlined),
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _verifying ? null : verifyOtp,
                style: ElevatedButton.styleFrom(backgroundColor: primaryGreen, foregroundColor: Colors.white),
                child: Text(_verifying ? 'Memverifikasi...' : 'VERIFIKASI OTP'),
              ),
            ),
          ],
          if (_otpVerified) ...[
            const SizedBox(height: 14),
            const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Email berhasil diverifikasi. Silakan masukkan password baru.',
                    style: TextStyle(color: Colors.green, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const Divider(height: 32),
            field(passC, 'Password baru', Icons.lock_outline, obscure: true),
            field(pass2C, 'Konfirmasi password baru', Icons.lock_reset_outlined, obscure: true),
            const SizedBox(height: 4),
            const Text(
              'Password minimal 8 karakter dan harus mengandung huruf serta angka.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _resetting ? null : resetPassword,
                style: ElevatedButton.styleFrom(backgroundColor: primaryGreen, foregroundColor: Colors.white),
                child: Text(_resetting ? 'Menyimpan...' : 'SIMPAN PASSWORD BARU'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}