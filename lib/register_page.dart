import 'dart:async';

import 'package:flutter/material.dart';

import 'api_service.dart';
import 'verification_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  Timer? _debounce;
  int _usernameCheckVersion = 0;
  bool _checkingUsername = false;
  bool? _usernameAvailable;
  String _usernameMessage = '';
  bool _registering = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  void _checkUsername(String value) {
    _debounce?.cancel();
    final version = ++_usernameCheckVersion;
    setState(() {
      _checkingUsername = false;
      _usernameAvailable = null;
      _usernameMessage = '';
    });

    final username = value.trim();
    if (!RegExp(r'^[a-zA-Z0-9_]{3,50}$').hasMatch(username)) {
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted || version != _usernameCheckVersion) {
        return;
      }
      setState(() => _checkingUsername = true);
      try {
        final available = await ApiService.checkUsername(username);
        if (!mounted || version != _usernameCheckVersion ||
            _usernameController.text.trim() != username) {
          return;
        }
        setState(() {
          _usernameAvailable = available;
          _usernameMessage = available ? 'Username available' : 'Username already taken';
          _checkingUsername = false;
        });
      } catch (_) {
        if (!mounted || version != _usernameCheckVersion) {
        return;
      }
        setState(() {
          _checkingUsername = false;
          _usernameAvailable = null;
          _usernameMessage = 'Could not check username';
        });
      }
    });
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (_usernameAvailable != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose an available username.')),
      );
      return;
    }

    setState(() => _registering = true);
    try {
      final result = await ApiService.register(
        username: _usernameController.text.trim(),
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        password: _passwordController.text,
      );
      final registrationToken = result['registrationToken'] as String?;
      if (registrationToken == null || registrationToken.isEmpty) {
        throw Exception('The server did not return a registration token.');
      }
      final user = Map<String, dynamic>.from(result['user'] as Map);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? 'Account created.')),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => VerificationPage(token: registrationToken, user: user),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _registering = false);
    }
  }

  @override
  void dispose() {
    _usernameCheckVersion++;
    _debounce?.cancel();
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    border: const OutlineInputBorder(),
    prefixIcon: Icon(icon),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Join StudyFlow',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Create your account to get started.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 25),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: _decoration('Full Name', Icons.person),
                validator: (v) => v == null || v.trim().isEmpty ? 'Enter your full name' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _usernameController,
                onChanged: _checkUsername,
                decoration: InputDecoration(
                  labelText: 'Username',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.alternate_email),
                  suffixIcon: _checkingUsername
                      ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                      : _usernameAvailable == null
                      ? null
                      : Icon(_usernameAvailable! ? Icons.check_circle : Icons.cancel,
                      color: _usernameAvailable! ? Colors.green : Colors.red),
                  helperText: _usernameMessage.isEmpty ? '3–50 letters, numbers, or underscores' : _usernameMessage,
                  helperStyle: TextStyle(
                    color: _usernameAvailable == true ? Colors.green :
                    _usernameAvailable == false ? Colors.red : null,
                  ),
                ),
                validator: (v) => v == null || !RegExp(r'^[a-zA-Z0-9_]{3,50}$').hasMatch(v.trim())
                    ? 'Enter a valid username (3–50 characters)' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _decoration('Email Address', Icons.email),
                validator: (v) => v == null || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim())
                    ? 'Enter a valid email address' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: _decoration('Phone Number', Icons.phone),
                validator: (v) => v == null || v.trim().isEmpty ? 'Enter your phone number' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: _decoration('Password', Icons.lock).copyWith(
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(_obscurePassword ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
                validator: (v) => v == null || v.length < 8 ? 'Password must contain at least 8 characters' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                decoration: _decoration('Confirm Password', Icons.lock_outline).copyWith(
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                    icon: Icon(_obscureConfirmPassword ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
                validator: (v) => v != _passwordController.text ? 'Passwords do not match' : null,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _registering ? null : _register,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: _registering
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Create Account', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}