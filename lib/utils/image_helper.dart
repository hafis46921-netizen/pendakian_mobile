import 'package:flutter/material.dart';

import '../api_config.dart';

const String kDefaultMountainImage = 'assets/images/puncak_ciremai.jpg';

/// Resolves an image value from backend/asset into an [ImageProvider].
///
/// Supports:
/// - null / empty / "null" -> default mountain asset
/// - `assets/...` -> [AssetImage]
/// - full URL (`http...`) -> [NetworkImage]
/// - relative storage path (`basecamp/x.jpg`) -> network image on storage URL
ImageProvider resolveImageProvider(dynamic raw) {
  final value = raw?.toString().trim() ?? '';
  if (value.isEmpty || value == 'null') {
    return const AssetImage(kDefaultMountainImage);
  }
  if (value.startsWith('assets/')) {
    return AssetImage(value);
  }
  if (value.startsWith('http://') || value.startsWith('https://')) {
    return NetworkImage(value);
  }
  final normalized = value.startsWith('/') ? value.substring(1) : value;
  return NetworkImage('${ApiConfig.storageUrl}/storage/$normalized');
}

/// Widget for displaying resolved image with consistent fallback.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.raw,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
  });

  final dynamic raw;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadiusGeometry? borderRadius;

  @override
  Widget build(BuildContext context) {
    Widget image;
    final value = raw?.toString().trim() ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (value.isEmpty || value == 'null') {
      image = Image.asset(
        kDefaultMountainImage,
        fit: fit,
        width: width,
        height: height,
      );
    } else if (value.startsWith('assets/')) {
      image = Image.asset(value, fit: fit, width: width, height: height);
    } else {
      final url = (value.startsWith('http://') || value.startsWith('https://'))
          ? value
          : '${ApiConfig.storageUrl}/storage/${value.startsWith('/') ? value.substring(1) : value}';
      image = Image.network(
        url,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (context, error, stackTrace) {
          return Image.asset(
            kDefaultMountainImage,
            fit: fit,
            width: width,
            height: height,
          );
        },
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: width,
            height: height,
            color: isDark ? Colors.grey[850] : Colors.grey[200],
            alignment: Alignment.center,
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: isDark ? Colors.grey[400] : Colors.grey[500],
              ),
            ),
          );
        },
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }
}
