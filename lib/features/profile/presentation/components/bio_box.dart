import 'package:flutter/material.dart';

class BioBox extends StatelessWidget {
  final String text;

  const BioBox({
    super.key,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text.isNotEmpty ? text : "",
        style: TextStyle(
          fontSize: 14,
          color: Theme.of(context).colorScheme.inversePrimary,
        ),
      ),
    );
  }
}
