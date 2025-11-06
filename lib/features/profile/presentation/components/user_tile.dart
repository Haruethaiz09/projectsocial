import 'package:flutter/material.dart';
import 'package:projectsocial/features/profile/domain/entities/profile_user.dart';
import 'package:projectsocial/features/profile/presentation/pages/profile_page.dart';

class UserTile extends StatelessWidget {
  final ProfileUser user;

  const UserTile({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        Icons.person,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(user.name),
      subtitle: Text(
        user.email,
        style: TextStyle(color: Theme.of(context).colorScheme.primary),
      ),
      trailing: Icon(
        Icons.arrow_forward,
        color: Theme.of(context).colorScheme.primary,
      ),

      // ✅ กดแล้วเปิดหน้าโปรไฟล์ตรง ๆ (ไม่ pop)
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ProfilePage(uid: user.uid),
          ),
        );
      },
    );
  }
}
