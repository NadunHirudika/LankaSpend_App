import 'dart:io';

import 'package:flutter/material.dart';

class ReceiptViewerScreen extends StatelessWidget {
  final String imagePath;
  final String title;

  const ReceiptViewerScreen({
    super.key,
    required this.imagePath,
    this.title = 'Receipt Attachment',
  });

  @override
  Widget build(BuildContext context) {
    final file = File(imagePath);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, style: const TextStyle(color: Colors.white)),
      ),
      body: Center(
        child: file.existsSync()
            ? InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.file(file, fit: BoxFit.contain),
              )
            : const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.broken_image_rounded,
                      color: Colors.white54, size: 56),
                  SizedBox(height: 12),
                  Text(
                    'Receipt file could not be found.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
      ),
    );
  }
}
