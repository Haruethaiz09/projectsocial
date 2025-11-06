import 'package:flutter/material.dart';

class MyButton extends StatelessWidget {
  final void Function()? onTap;
  final String text;
  final Color textColor; // ✅ เพิ่ม

  const MyButton({
    super.key,
    required this.onTap,
    required this.text,
    this.textColor = Colors.white, // ✅ ค่า default เป็นขาว
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.black, // ✅ ปุ่มพื้นดำ ตามดีไซน์ MOOD
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              color: textColor, // ✅ ใช้ textColor ที่ส่งเข้ามา
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
