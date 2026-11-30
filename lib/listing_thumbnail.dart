import 'dart:async';

import 'package:flutter/material.dart';

class ListingThumbnail extends StatefulWidget {
  const ListingThumbnail({
    super.key,
    required this.path,
    required this.loadPhoto,
    required this.onOpen,
  });

  final String? path;
  final Future<String> Function(String) loadPhoto;
  final VoidCallback onOpen;

  @override
  State<ListingThumbnail> createState() => _ListingThumbnailState();
}

class _ListingThumbnailState extends State<ListingThumbnail> {
  Future<String>? photo;

  @override
  void initState() {
    super.initState();
    loadPhoto();
  }

  @override
  void didUpdateWidget(covariant ListingThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) loadPhoto();
  }

  void loadPhoto() {
    final path = widget.path;
    photo = path == null || path.isEmpty
        ? null
        : Future.sync(() => widget.loadPhoto(path));
  }

  @override
  Widget build(BuildContext context) {
    const side = 68.0;
    final colour = Theme.of(context).colorScheme;
    final placeholder = Center(
      child: Icon(Icons.toys_outlined, color: colour.onSecondaryContainer),
    );
    final pixels = (side * MediaQuery.devicePixelRatioOf(context)).ceil();

    return SizedBox.square(
      dimension: side,
      child: Tooltip(
        message: 'Відкрити іграшку',
        child: Material(
          color: colour.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onOpen,
            child: FutureBuilder<String>(
              future: photo,
              builder: (context, snapshot) {
                final url = snapshot.data;
                if (snapshot.connectionState != ConnectionState.done ||
                    url == null ||
                    url.isEmpty) {
                  return placeholder;
                }
                return Image.network(
                  url,
                  fit: BoxFit.contain,
                  cacheWidth: pixels,
                  excludeFromSemantics: true,
                  errorBuilder: (_, __, ___) => placeholder,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
