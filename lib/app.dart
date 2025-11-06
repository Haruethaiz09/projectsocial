import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:projectsocial/features/auth/data/firebase_auth_repo.dart';
import 'package:projectsocial/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:projectsocial/features/auth/presentation/cubits/auth_states.dart';
import 'package:projectsocial/features/post/data/firebase_post_repo.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_cubit.dart';
import 'package:projectsocial/features/profile/data/firebase_profile_repo.dart';
import 'package:projectsocial/features/profile/presentation/cubits/profile_cubit.dart';
import 'package:projectsocial/features/search/data/firebase_search_repo.dart';
import 'package:projectsocial/features/search/presentation/cubits/search_cubit.dart';
import 'package:projectsocial/features/storage/data/firebase_storage_repo.dart';
import 'package:projectsocial/themes/theme_cubit.dart';
import 'features/auth/presentation/pages/auth_page.dart';
import 'features/home/presentation/pages/home_page.dart';
import 'features/chat/data/firebase_chat_repo.dart';
import 'features/chat/presentation/cubits/chat_cubit.dart';
import 'features/pages/data/firebase_page_repo.dart';
import 'features/pages/presentation/cubits/page_cubit.dart';

class MyApp extends StatelessWidget {
  // auth repo
  final firebaseAuthRepo = FirebaseAuthRepo();

  // profile repo
  final firebaseProfileRepo = FirebaseProfileRepo();

  // storage repo
  final firebaseStorageRepo = FirebaseStorageRepo();

  // post repo
  final firebasePostRepo = FirebasePostRepo();

  // search repo
  final firebaseSearchRepo = FirebaseSearchRepo();

  // chat repo
  final firebaseChatRepo = FirebaseChatRepo();

  // pages repo
  final firebasePageRepo = FirebasePageRepo();

  MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        // auth cubit
        BlocProvider<AuthCubit>(
          create: (context) =>
              AuthCubit(authRepo: firebaseAuthRepo)..checkAuth(),
        ),

        // profile cubit
        BlocProvider<ProfileCubit>(
          create: (context) => ProfileCubit(
            profileRepo: firebaseProfileRepo,
            storageRepo: firebaseStorageRepo,
          ),
        ),

        // post cubit
        BlocProvider<PostCubit>(
          create: (context) => PostCubit(
            postRepo: firebasePostRepo,
            storageRepo: firebaseStorageRepo,
          ),
        ),

        // search cubit
        BlocProvider<SearchCubit>(
          create: (context) => SearchCubit(searchRepo: firebaseSearchRepo),
        ),

        // ✅ chat cubit
        BlocProvider<ChatCubit>(
          create: (context) => ChatCubit(repo: firebaseChatRepo),
        ),

        // ✅ pages cubit
        BlocProvider<PageCubit>(
          create: (context) => PageCubit(repo: firebasePageRepo),
        ),

        // theme cubit
        BlocProvider<ThemeCubit>(
          create: (context) => ThemeCubit(),
        ),
      ],

      child: BlocBuilder<ThemeCubit, ThemeData>(
        builder: (context, currentTheme) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: currentTheme,

          home: BlocConsumer<AuthCubit, AuthState>(
  builder: (context, authState) {

    // ✅ สมัครสำเร็จ -> กลับหน้า Login
    if (authState is AuthRegistered) {
      return const AuthPage();
    }

    // ✅ ยังไม่ล็อกอิน -> แสดงหน้า Login/Register
    if (authState is Unauthenticated) {
      return const AuthPage();
    }

    // ✅ ล็อกอินแล้ว -> ไปหน้า Home
    if (authState is Authenticated) {
      return const HomePage();
    }

    // ✅ ระหว่างโหลด
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  },

  listener: (context, state) {
    if (state is AuthError) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(state.message)));
    }

    // ✅ แสดงข้อความเมื่อสร้างบัญชีสำเร็จ
    if (state is AuthRegistered) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Account created! Please login.")),
      );
    }
  },
),
        ),
      ),
    );
  }
}
