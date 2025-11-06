import 'package:flutter/material.dart';

class ReactionBar extends StatelessWidget {
  final Function(String) onReact;

  const ReactionBar({super.key, required this.onReact});

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(40),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _emoji("👍"),
            _emoji("😂"),
            _emoji("😮"),
          ],
        ),
      ),
    );
  }

  Widget _emoji(String emoji) {
    return InkWell(
      onTap: () => onReact(emoji),
      borderRadius: BorderRadius.circular(30),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          emoji,
          style: const TextStyle(fontSize: 30),
        ),
      ),
    );
  }
}
