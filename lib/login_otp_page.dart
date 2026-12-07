import 'package:flutter/material.dart';

import 'api_service.dart';
import 'session_manager.dart';
import 'dashboard_page.dart';
import 'verification_page.dart';

class LoginOtpPage extends StatefulWidget {
  final String challengeId;
  final String maskedEmail;

  const LoginOtpPage({
    super.key,
    required this.challengeId,
    required this.maskedEmail,
  });

  @override
  State<LoginOtpPage> createState() => _LoginOtpPageState();
}

class _LoginOtpPageState extends State<LoginOtpPage> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();

  bool _verifying = false;

  Future<void> _verifyOtp() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _verifying = true;
    });

    try {
      final result = await ApiService.verifyLoginOtp(
        challengeId: widget.challengeId,
        otp: _otpController.text.trim(),
      );

      final token = result['token'] as String;
      final refreshToken = result['refreshToken'] as String;
      final user = Map<String, dynamic>.from(result['user']);

      // Save both tokens securely.
      await SessionManager.saveSession(
        accessToken: token,
        refreshToken: refreshToken,
      );

      if (!mounted) return;

      final emailVerified = user['email_verified_at'] != null;
      final phoneVerified = user['phone_verified_at'] != null;

      if (emailVerified && phoneVerified) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => DashboardPage(
              token: token,
              user: user,
            ),
          ),
              (route) => false,
        );
      } else {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => VerificationPage(
              token: token,
              user: user,
            ),
          ),
              (route) => false,
        );
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _verifying = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Email Verification'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.mark_email_read_outlined,
                  size: 75,
                  color: Colors.blue,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Verify Your Login',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'We sent a 6-digit login code to '
                      '${widget.maskedEmail}.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15),
                ),
                const SizedBox(height: 30),
                TextFormField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    labelText: 'Enter 6-digit code',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock_outline),
                    counterText: '',
                  ),
                  validator: (value) {
                    if (value == null ||
                        !RegExp(r'^\d{6}$').hasMatch(value.trim())) {
                      return 'Enter a valid 6-digit code';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _verifying ? null : _verifyOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  child: _verifying
                      ? const CircularProgressIndicator(
                    color: Colors.white,
                  )
                      : const Text(
                    'Verify & Continue',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}