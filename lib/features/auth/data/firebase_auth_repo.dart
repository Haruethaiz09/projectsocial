import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:projectsocial/features/auth/domain/entities/app_user.dart';
import 'package:projectsocial/features/auth/domain/repos/auth_repo.dart';

class FirebaseAuthRepo implements AuthRepo {
  final FirebaseAuth firebaseAuth = FirebaseAuth.instance;
  final FirebaseFirestore firebaseFirestore = FirebaseFirestore.instance;

  Map<String, dynamic> _defaultUserMap({
    required String uid,
    required String email,
    required String name,
  }) {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'bio': '',
      'profileImageUrl': '',
      'followers': <String>[],
      'following': <String>[],
    };
  }

  Future<void> ensureUserDoc({
    required String uid,
    required String email,
    required String name,
  }) async {
    final ref = firebaseFirestore.collection('users').doc(uid);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set(_defaultUserMap(uid: uid, email: email, name: name));
    }
  }

  @override
  Future<AppUser?> loginWithEmailAndPassword(String email, String password) async {
    try {
      final cred = await firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final uid = cred.user!.uid;
      final resolvedEmail = cred.user?.email ?? email;
      // ✅ สร้าง doc ถ้ายังไม่มี
      await ensureUserDoc(uid: uid, email: resolvedEmail, name: '');

      // ดึงชื่อ (ถ้าเคยตั้งไว้)
      final doc = await firebaseFirestore.collection('users').doc(uid).get();
      final data = (doc.data() ?? {});
      final name = (data['name'] ?? '') as String;

      return AppUser(uid: uid, email: resolvedEmail, name: name);
    } catch (e) {
      throw Exception('Login failed: $e');
    }
  }

  @override
  Future<AppUser?> registerWithEmailAndPassword(
    String email,
    String password,
    String name,
  ) async {
    try {
      final cred = await firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final uid = cred.user!.uid;
      final resolvedEmail = cred.user?.email ?? email;

      // ✅ สร้างเอกสาร users/{uid} พร้อมค่าเริ่มต้น
      await firebaseFirestore.collection('users').doc(uid).set(
            _defaultUserMap(uid: uid, email: resolvedEmail, name: name),
            SetOptions(merge: true),
          );

      // (optional) เซ็ต displayName ใน Auth
      await cred.user?.updateDisplayName(name);

      return AppUser(uid: uid, email: resolvedEmail, name: name);
    } catch (e) {
      throw Exception('Register failed: $e');
    }
  }

  @override
  Future<void> logout() async {
    await firebaseAuth.signOut();
  }

  @override
  Future<AppUser?> getCurrentUser() async {
    final user = firebaseAuth.currentUser;
    if (user == null) return null;

    // ✅ กันพลาด: ensure doc ตอนเปิดแอป
    await ensureUserDoc(uid: user.uid, email: user.email ?? '', name: user.displayName ?? '');

    final doc = await firebaseFirestore.collection('users').doc(user.uid).get();
    if (!doc.exists) return null;

    final data = (doc.data() ?? {});
    return AppUser(
      uid: user.uid,
      email: user.email ?? '',
      name: (data['name'] ?? '') as String,
    );
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    await firebaseAuth.sendPasswordResetEmail(email: email.trim());
  }
}
