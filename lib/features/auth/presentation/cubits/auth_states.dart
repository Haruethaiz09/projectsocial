/*

Auth States

*/

import 'package:projectsocial/features/auth/domain/entities/app_user.dart';

abstract class AuthState {}

// initial
class AuthInitial extends AuthState {}

// loading..
class AuthLoading extends AuthState {}

// authneticated
class Authenticated extends AuthState {
  final AppUser user;
  Authenticated(this.user);
}

// unanuthenticated
class Unauthenticated extends AuthState {}

//errors..
class AuthError extends AuthState {
  final String message;
  AuthError(this.message);
}

class AuthRegistered extends AuthState {}