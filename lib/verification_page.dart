import 'package:flutter/material.dart';

import 'api_service.dart';
import 'dashboard_page.dart';
import 'session_manager.dart';

class VerificationPage extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;

  const VerificationPage({
    super.key,
    required this.token,
    required this.user,
  });

  @override
  State<VerificationPage> createState() => _VerificationPageState();
}

class _VerificationPageState extends State<VerificationPage> {
  final _emailOtpController = TextEditingController();
  final _phoneOtpController = TextEditingController();
  bool _sendingEmail = false;
  bool _sendingPhone = false;
  bool _verifyingEmail = false;
  bool _verifyingPhone = false;
  bool _completingRegistration = false;
  late bool _emailVerified;
  late bool _phoneVerified;
  late Map<String, dynamic> _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = Map<String, dynamic>.from(widget.user);
    _emailVerified = _currentUser['email_verified_at'] != null;
    _phoneVerified = _currentUser['phone_verified_at'] != null;
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message.replaceFirst('Exception: ', '')),
        backgroundColor: error ? Colors.red : Colors.green,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _sendOtp(String channel) async {
    final isEmail = channel == 'email';
    if (!isEmail && !_emailVerified) {
      _showMessage('Verify your email before requesting phone verification.', error: true);
      return;
    }
    setState(() {
      if (isEmail) { _sendingEmail = true; } else { _sendingPhone = true; }
    });
    try {
      final result = await ApiService.sendOtp(token: widget.token, channel: channel);
      if (!mounted) return;
      _showMessage(result['message'] ?? 'Verification code sent.');
    } catch (error) {
      if (mounted) _showMessage(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() {
          if (isEmail) { _sendingEmail = false; } else { _sendingPhone = false; }
        });
      }
    }
  }

  Future<void> _verifyOtp(String channel) async {
    final isEmail = channel == 'email';
    if (!isEmail && !_emailVerified) {
      _showMessage('Verify your email first.', error: true);
      return;
    }
    final controller = isEmail ? _emailOtpController : _phoneOtpController;
    final otp = controller.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      _showMessage('Enter a valid six-digit OTP.', error: true);
      return;
    }
    setState(() {
      if (isEmail) { _verifyingEmail = true; } else { _verifyingPhone = true; }
    });
    try {
      final result = await ApiService.verifyOtp(
        token: widget.token,
        channel: channel,
        otp: otp,
      );
      final returnedUser = result['user'];
      if (returnedUser is! Map) throw Exception('The server did not return updated verification status.');
      if (!mounted) return;
      setState(() {
        _currentUser = Map<String, dynamic>.from(returnedUser);
        _emailVerified = _currentUser['email_verified_at'] != null;
        _phoneVerified = _currentUser['phone_verified_at'] != null;
        controller.clear();
      });
      _showMessage(result['message'] ?? '${isEmail ? 'Email' : 'Phone'} verified successfully!');
    } catch (error) {
      if (mounted) _showMessage(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() {
          if (isEmail) { _verifyingEmail = false; } else { _verifyingPhone = false; }
        });
      }
    }
  }

  Future<void> _continueAfterVerification() async {
    if (!_emailVerified || !_phoneVerified || _completingRegistration) return;
    setState(() => _completingRegistration = true);
    try {
      final result = await ApiService.completeRegistration(registrationToken: widget.token);
      final token = result['token'] as String;
      final refreshToken = result['refreshToken'] as String;
      final user = Map<String, dynamic>.from(result['user'] as Map);
      await SessionManager.saveSession(accessToken: token, refreshToken: refreshToken);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => DashboardPage(token: token, user: user)),
            (route) => false,
      );
    } catch (error) {
      if (mounted) _showMessage(error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _completingRegistration = false);
    }
  }

  Widget _verificationCard({
    required String title,
    required String destination,
    required bool verified,
    required bool sending,
    required bool verifying,
    required TextEditingController controller,
    required VoidCallback onSend,
    required VoidCallback onVerify,
  }) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 18),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(destination),
            const SizedBox(height: 12),
            Row(children: [
              Icon(verified ? Icons.verified : Icons.error_outline,
                  color: verified ? Colors.green : Colors.orange),
              const SizedBox(width: 8),
              Text(verified ? 'Verified' : 'Not verified',
                  style: TextStyle(color: verified ? Colors.green : Colors.orange, fontWeight: FontWeight.bold)),
            ]),
            if (!verified) ...[
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: sending ? null : onSend,
                child: sending
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Send OTP'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Enter six-digit OTP',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: verifying ? null : onVerify,
                child: verifying
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Verify OTP'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailOtpController.dispose();
    _phoneOtpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bothVerified = _emailVerified && _phoneVerified;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify Your Account'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'One more step to get started',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'First verify your email. Then verify your phone number by SMS.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            _verificationCard(
              title: '1. Email Verification',
              destination: (_currentUser['email'] ?? '').toString(),
              verified: _emailVerified,
              sending: _sendingEmail,
              verifying: _verifyingEmail,
              controller: _emailOtpController,
              onSend: () => _sendOtp('email'),
              onVerify: () => _verifyOtp('email'),
            ),
            if (_emailVerified)
              _verificationCard(
                title: '2. Phone Verification',
                destination: (_currentUser['phone'] ?? '').toString(),
                verified: _phoneVerified,
                sending: _sendingPhone,
                verifying: _verifyingPhone,
                controller: _phoneOtpController,
                onSend: () => _sendOtp('phone'),
                onVerify: () => _verifyOtp('phone'),
              )
            else
              Card(
                color: Colors.black12,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('2. Phone Verification\nComplete email verification to unlock SMS verification.'),
                ),
              ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: bothVerified && !_completingRegistration ? _continueAfterVerification : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              child: _completingRegistration
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Complete Registration', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}