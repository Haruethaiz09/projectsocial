import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:projectsocial/features/profile/presentation/cubits/profile_cubit.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FollowRequestsPage extends StatelessWidget {
  const FollowRequestsPage({super.key});

  String get myUid => FirebaseAuth.instance.currentUser!.uid;

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Follow request'),
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: db.collection('users').doc(myUid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text('ไม่พบข้อมูลผู้ใช้'));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final requests = List<String>.from(data['followRequests'] ?? []);

          if (requests.isEmpty) {
            return const Center(
              child: Text('ยังไม่มีคำขอติดตาม'),
            );
          }

          return ListView.builder(
            itemCount: requests.length,
            itemBuilder: (context, index) {
              final requesterUid = requests[index];
              return _FollowRequestTile(requesterUid: requesterUid);
            },
          );
        },
      ),
    );
  }
}

class _FollowRequestTile extends StatelessWidget {
  final String requesterUid;
  const _FollowRequestTile({required this.requesterUid});

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final profileCubit = context.read<ProfileCubit>();

    return StreamBuilder<DocumentSnapshot>( 
      stream: db.collection('users').doc(requesterUid).snapshots(), 
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const ListTile(
            leading: CircleAvatar(child: CircularProgressIndicator()),
          );
        }

        if (!snap.hasData || !snap.data!.exists) {
          return const SizedBox.shrink();
        }

        final user = snap.data!.data() as Map<String, dynamic>;
        final name = user['name'] ?? '';
        final imageUrl = user['profileImageUrl'] ?? '';
        final email = user['email'] ?? '';

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.grey[300],
              backgroundImage:
                  imageUrl.isNotEmpty ? CachedNetworkImageProvider(imageUrl) : null,
              child: imageUrl.isEmpty ? const Icon(Icons.person) : null,
            ),
            title: Text(name),
            subtitle: Text(email, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Accept button
                IconButton(
                  icon: const Icon(Icons.check_circle, color: Colors.green),
                  tooltip: 'ยอมรับ',
                  onPressed: () async {
                    // ดำเนินการตอบรับคำขอ
                    await profileCubit.respondFollowRequest(
                      requesterUid: requesterUid,
                      accept: true,  // ตอบรับคำขอ
                    );
                  },
                ),
                // Reject button
                IconButton(
                  icon: const Icon(Icons.cancel, color: Colors.red),
                  tooltip: 'ปฏิเสธ',
                  onPressed: () async {
                    // ดำเนินการปฏิเสธคำขอ
                    await profileCubit.respondFollowRequest(
                      requesterUid: requesterUid,
                      accept: false,  // ปฏิเสธคำขอ
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

