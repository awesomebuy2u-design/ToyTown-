import 'package:flutter/material.dart';

class ListingPhotoViewer extends StatelessWidget {
  const ListingPhotoViewer({
    super.key,
    required this.title,
    required this.photo,
  });

  final String title;
  final Widget photo;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      title: Text(title),
      foregroundColor: Colors.white,
      backgroundColor: Colors.black,
    ),
    body: SafeArea(
      child: InteractiveViewer(
        key: const ValueKey('listing-photo-zoom'),
        minScale: 1,
        maxScale: 5,
        child: SizedBox.expand(child: photo),
      ),
    ),
  );
}
