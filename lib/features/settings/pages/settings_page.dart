import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:projectsocial/themes/theme_cubit.dart';
import 'package:projectsocial/features/auth/presentation/pages/reset_password_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final themeCubit = context.watch<ThemeCubit>();
    final isDarkMode = themeCubit.isDarkMode;

    final currentEmail = FirebaseAuth.instance.currentUser?.email ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('Dark Mode'),
            trailing: CupertinoSwitch(
              value: isDarkMode,
              onChanged: (_) => themeCubit.toggleTheme(),
            ),
          ),
          const Divider(),

          // ⬇️ ใช้หน้า reset password ร่วมจาก Settings
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Change Password'),
            subtitle: const Text('We’ll send a reset link to your email'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ResetPasswordPage(
                    initialEmail: currentEmail,
                    fromSettings: true,
                  ),
                ),
              );
            },
          ),
          const Divider(),
        ],
      ),
    );
  }
}
