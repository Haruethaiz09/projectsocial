/*

Auth Cubit: State Management

*/

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:projectsocial/features/auth/domain/entities/app_user.dart';
import 'package:projectsocial/features/auth/domain/repos/auth_repo.dart';
import 'package:projectsocial/features/auth/presentation/cubits/auth_states.dart';

class AuthCubit extends Cubit<AuthState> {
  final AuthRepo authRepo;
  AppUser? _currentUser;

  AuthCubit({required this.authRepo}) : super(AuthInitial());

  // ✅ check if user is already authenticated
  void checkAuth() async {
    final AppUser? user = await authRepo.getCurrentUser();

    if (user != null) {
      _currentUser = user;
      emit(Authenticated(user));
    } else {
      emit(Unauthenticated());
    }
  }

  // ✅ get current user
  AppUser? get currentUser => _currentUser;

  // ✅ login with email + pw
  Future<void> login(String email, String pw) async {
    try {
      emit(AuthLoading());
      final user = await authRepo.loginWithEmailAndPassword(email, pw);

      if (user != null) {
        _currentUser = user;
        emit(Authenticated(user));
      } else {
        emit(Unauthenticated());
      }
    } catch (e) {
      emit(AuthError(e.toString()));
      emit(Unauthenticated());
    }
  }

  // ✅ register with email + pw
  Future<void> register(String name, String email, String pw) async {
  try {
    emit(AuthLoading());
    final user = await authRepo.registerWithEmailAndPassword(email, pw, name);

    if (user != null) {
      // ✅ ยืนยันสมัครสำเร็จ แต่ **ยังไม่ล็อกอิน**
      emit(AuthRegistered());
    } else {
      emit(Unauthenticated());
    }
  } catch (e) {
    emit(AuthError(e.toString()));
    emit(Unauthenticated());
  }
}

  // ✅ logout
  Future<void> logout() async {
    await authRepo.logout();
    emit(Unauthenticated());
  }

  // ✅ reset password (เพิ่มมาใหม่)
  Future<String?> resetPassword(String email) async {
    try {
      emit(AuthLoading());

      // เรียกใช้จาก authRepo
      await authRepo.sendPasswordResetEmail(email.trim());

      emit(Unauthenticated());
      return null; // success → คืนค่า null
    } catch (e) {
      emit(AuthError(e.toString()));
      return e.toString(); // error message
    }
  }
}
