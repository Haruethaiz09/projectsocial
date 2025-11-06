import 'package:flutter/material.dart';

ThemeData lightMode = ThemeData(
  brightness: Brightness.light,

  scaffoldBackgroundColor: const Color.fromARGB(255, 209, 209, 209),

  colorScheme: ColorScheme.light(
    surface: Colors.white,
    primary: const Color.fromARGB(255, 0, 0, 0),
    secondary: Colors.grey.shade200,
    tertiary: Colors.grey.shade300,
    inversePrimary: const Color.fromARGB(255, 0, 0, 0),
  ),

  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.grey.shade200,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  ),
);
