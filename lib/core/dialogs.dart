import 'package:flutter/material.dart';

/// Shows a centered modal dialog for errors and notices.
void showCustomDialog(BuildContext context,
    {required String title, required String message, bool isError = false}) {
  // Clean up common exception prefixes
  final cleanMessage = message.replaceAll("Exception: ", "");

  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            color: isError ? Colors.red : Colors.blue,
          ),
          const SizedBox(width: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
      content: Text(cleanMessage, style: const TextStyle(fontSize: 16)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text("OK"),
        ),
      ],
    ),
  );
}
