import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import 'core/theme/app_colors.dart';

class PdfViewerPage extends StatelessWidget {
  final String title;
  final String pdfUrl;

  const PdfViewerPage({
    super.key,
    required this.title,
    required this.pdfUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: PdfViewer.uri(
        Uri.parse(pdfUrl),
      ),
    );
  }
}