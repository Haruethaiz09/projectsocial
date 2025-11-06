import 'package:flutter/material.dart';

class ProfileStats extends StatelessWidget {
  final int postCount;
  final int followerCount;
  final int followingCount;

  // ⭐ เพิ่ม callback สำหรับแต่ละอัน
  final void Function()? onFollowersTap;
  final void Function()? onFollowingTap;

  const ProfileStats({
    super.key,
    required this.postCount,
    required this.followerCount,
    required this.followingCount,
    this.onFollowersTap,
    this.onFollowingTap,
  });

  @override
  Widget build(BuildContext context) {
    var textStyleForCount = TextStyle(
      fontSize: 20,
      color: Theme.of(context).colorScheme.inversePrimary,
    );

    var textStyleForText = TextStyle(
      color: Theme.of(context).colorScheme.primary,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Posts (ไม่มี event กด)
        SizedBox(
          width: 100,
          child: Column(
            children: [
              Text(postCount.toString(), style: textStyleForCount),
              Text("Posts", style: textStyleForText),
            ],
          ),
        ),

        // Followers ✅ ทำให้กดได้
        GestureDetector(
          onTap: onFollowersTap,
          child: SizedBox(
            width: 100,
            child: Column(
              children: [
                Text(followerCount.toString(), style: textStyleForCount),
                Text("Followers", style: textStyleForText),
              ],
            ),
          ),
        ),

        // Following ✅ ทำให้กดได้
        GestureDetector(
          onTap: onFollowingTap,
          child: SizedBox(
            width: 100,
            child: Column(
              children: [
                Text(followingCount.toString(), style: textStyleForCount),
                Text("Following", style: textStyleForText),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
