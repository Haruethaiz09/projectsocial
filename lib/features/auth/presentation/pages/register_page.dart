import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:projectsocial/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:projectsocial/features/auth/presentation/cubits/auth_states.dart';
import '../components/my_button.dart';
import '../components/my_text_field.dart';

class RegisterPage extends StatefulWidget {
  final void Function() togglePages;

  const RegisterPage({super.key, required this.togglePages});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final pwController = TextEditingController();
  final confirmPwController = TextEditingController();

  bool isValidEmail(String email) {
    return RegExp(r"^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$").hasMatch(email);
  }

  void register() {
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final pw = pwController.text.trim();
    final confirmPw = confirmPwController.text.trim();

    if (name.isEmpty || email.isEmpty || pw.isEmpty || confirmPw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please complete all fields")),
      );
      return;
    }

    if (!isValidEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Invalid email format!")),
      );
      return;
    }

    if (pw != confirmPw) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Passwords do not match!")),
      );
      return;
    }

    context.read<AuthCubit>().register(name, email, pw);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthRegistered) {
          widget.togglePages();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Account created! Please login.")),
          );
        }
        if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white, // ✅ พื้นหลังขาวแบบเดียวกับ Login
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 25),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [

                    const SizedBox(height: 60),

                    // ✅ โลโก้คำว่า MOOD
                    const Text(
                      "MOOD",
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -1.5,
                        color: Colors.black,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      "Create your account",
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                        letterSpacing: 0.2,
                      ),
                    ),

                    const SizedBox(height: 35),

                    MyTextField(
                      controller: nameController,
                      hintText: "Name",
                      obscureText: false,
                    ),
                    const SizedBox(height: 12),

                    MyTextField(
                      controller: emailController,
                      hintText: "Email",
                      obscureText: false,
                    ),
                    const SizedBox(height: 12),

                    MyTextField(
                      controller: pwController,
                      hintText: "Password",
                      obscureText: true,
                    ),
                    const SizedBox(height: 12),

                    MyTextField(
                      controller: confirmPwController,
                      hintText: "Confirm Password",
                      obscureText: true,
                    ),

                    const SizedBox(height: 28),

                    // ✅ ปุ่ม Register สีดำ + ตัวหนังสือสีขาว เหมือนหน้า Login
                    MyButton(
                      onTap: register,
                      text: "Register",
                      textColor: Colors.white,
                    ),

                    const SizedBox(height: 45),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Already a member?",
                          style: TextStyle(
                            color: Colors.grey.shade700,
                          ),
                        ),
                        GestureDetector(
                          onTap: widget.togglePages,
                          child: const Text(
                            " Login now",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
