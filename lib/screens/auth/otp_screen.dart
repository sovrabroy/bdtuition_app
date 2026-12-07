import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/premium.dart';
import '../dashboard/home_screen.dart';

class OTPScreen extends StatefulWidget {
  final String phoneNumber;
  const OTPScreen({super.key, required this.phoneNumber});

  @override
  State<OTPScreen> createState() => _OTPScreenState();
}

class _OTPScreenState extends State<OTPScreen> {
  final _codeController = TextEditingController();
  bool _isResending = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  /// Resends the verification code via the existing
  /// ApiService.resendCode (POST /auth/resend-code). 60-second cooldown
  /// after a successful resend so the button can't be spammed; the
  /// backend's own message is shown, never a guessed success.
  Future<void> _resendCode() async {
    if (_isResending || _cooldownSeconds > 0) return;
    setState(() => _isResending = true);
    try {
      final response = await ApiService().resendCode(widget.phoneNumber);
      if (!mounted) return;
      final ok = response.data['success'] == true;
      final message = response.data['message']?.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok
              ? (message ?? 'A new code has been sent.')
              : (message ?? 'Could not resend the code. Please try again.')),
          backgroundColor:
              ok ? AppTheme.successColor : AppTheme.errorColor,
        ),
      );
      if (ok) _startCooldown();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not resend the code. Check your connection.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _verify() async {
    if (_codeController.text.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter 6-digit code'), backgroundColor: AppTheme.errorColor),
      );
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final success = await auth.verifyOTP(widget.phoneNumber, _codeController.text);

    if (!mounted) return;

    if (success) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(auth.error ?? 'Invalid code'), backgroundColor: AppTheme.errorColor),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Phone')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.pagePadding),
        child: FadeIn(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppTheme.gapXxl),
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: const BoxDecoration(
                    color: AppTheme.sageSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.sms_outlined,
                      size: 34, color: AppTheme.forest),
                ),
              ),
              const SizedBox(height: AppTheme.gapXl),
              const Center(child: Eyebrow('Verification')),
              const SizedBox(height: AppTheme.gapMd),
              Text(
                'Enter your code',
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: AppTheme.gapSm),
              Text(
                'We sent a 6-digit code to\n${widget.phoneNumber}',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppTheme.gapXxl),
              TextFormField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 8),
                decoration: const InputDecoration(
                    hintText: '••••••', counterText: ''),
              ),
              const SizedBox(height: AppTheme.gapXl),
              Consumer<AuthProvider>(
                builder: (context, auth, _) {
                  return LoadingButton(
                    label: 'Verify',
                    loading: auth.isLoading,
                    onPressed: _verify,
                  );
                },
              ),
              const SizedBox(height: AppTheme.gapMd),
              TextButton(
                onPressed:
                    (_isResending || _cooldownSeconds > 0) ? null : _resendCode,
                child: Text(_isResending
                    ? 'Sending…'
                    : _cooldownSeconds > 0
                        ? 'Resend Code ($_cooldownSeconds s)'
                        : 'Resend Code'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
