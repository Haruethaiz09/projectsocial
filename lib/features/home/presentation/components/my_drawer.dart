import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:projectsocial/features/home/presentation/components/my_drawer_tile.dart';
import 'package:projectsocial/features/settings/pages/settings_page.dart';
import '../../../auth/presentation/cubits/auth_cubit.dart';




class MyDrawer extends StatelessWidget {
  const MyDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 25.0),
          child: Column(
            children: [
              // logo text (MOOD)
Padding(
  padding: const EdgeInsets.symmetric(vertical: 50.0),
  child: Text(
    "MOOD",
    style: TextStyle(
      fontSize: 42,
      fontWeight: FontWeight.bold,
      letterSpacing: -1.5,
      color: Theme.of(context).colorScheme.inversePrimary,
    ),
  ),
),

              // settings tile
              MyDrawerTile(
                title: "S E T T I N G S",
                icon: Icons.settings,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsPage()),
                ),
              ),

              const Spacer(),

              // logout tile
              MyDrawerTile(
                title: "L O G O U T",
                icon: Icons.login,
                onTap: () => context.read<AuthCubit>().logout(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
