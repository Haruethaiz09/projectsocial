import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:projectsocial/features/auth/presentation/cubits/auth_cubit.dart';

class ResetPasswordPage extends StatefulWidget {
  final String? initialEmail;
  final bool fromSettings;
  const ResetPasswordPage({super.key, this.initialEmail, required this.fromSettings});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final emailCtrl = TextEditingController();
  final formKey = GlobalKey<FormState>();
  bool submitting = false;

  @override
  void dispose() {
    emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!formKey.currentState!.validate()) return;

    setState(() => submitting = true);

    final authCubit = context.read<AuthCubit>();
    final error = await authCubit.resetPassword(emailCtrl.text.trim());

    if (!mounted) return;
    setState(() => submitting = false);

    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('เราได้ส่งลิงก์รีเซ็ตรหัสผ่านไปที่อีเมลของคุณแล้ว'),
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_prettyFirebaseError(error))),
      );
    }
  }

  String _prettyFirebaseError(String raw) {
    final s = raw.toLowerCase();
    if (s.contains('invalid-email')) return 'อีเมลไม่ถูกต้อง';
    if (s.contains('user-not-found')) return 'ไม่พบบัญชีผู้ใช้นี้';
    if (s.contains('missing-email')) return 'กรุณากรอกอีเมล';
    return 'ส่งคำขอไม่สำเร็จ: $raw';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reset Password'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            children: [
              Text(
                'ป้อนอีเมลที่ใช้สมัคร เราจะส่งลิงก์สำหรับตั้งรหัสผ่านใหม่ให้คุณ',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: emailCtrl..text = widget.initialEmail ?? '',
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.send,
                onFieldSubmitted: (_) => !submitting ? _submit() : null,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'you@example.com',
                  prefixIcon: Icon(Icons.email),
                ),
                validator: (v) {
                  final email = v?.trim() ?? '';
                  if (email.isEmpty) return 'กรอกอีเมล';
                  final ok = RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email);
                  if (!ok) return 'รูปแบบอีเมลไม่ถูกต้อง';
                  return null;
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: submitting ? null : _submit,
                  icon: submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: Text(submitting ? 'กำลังส่ง…' : 'ส่งลิงก์รีเซ็ต'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
