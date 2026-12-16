import 'dart:convert' show base64Decode;
import 'dart:typed_data' show Uint8List;

import 'package:material_ui/material_ui.dart';

import './constants.dart' show bookImage;

// placeholder
final Uint8List placeholderImage = base64Decode(
  // 30
  // 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mOUqwcAAMEAnwarUJAAAAAASUVORK5CYII=',
  // 50
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mM0qgcAAOkAsw4XxxMAAAAASUVORK5CYII=',
);

class ThumbnailImage extends StatelessWidget {
  final ImageProvider? image;
  final double? width;
  final double? height;
  final double opacity;
  final BoxFit fit;
  final double borderRadius;

  const ThumbnailImage(
    this.image, {
    super.key,
    this.width,
    this.height,
    this.opacity = 1.0,
    this.fit = BoxFit.cover,
    this.borderRadius = 5.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadiusGeometry.circular(borderRadius),
        child: image != null
            ? Opacity(
                opacity: opacity,
                child: FadeInImage(
                  // force refresh cache when image provider changes
                  key: ValueKey(image.hashCode),
                  placeholder: MemoryImage(placeholderImage),
                  fadeInDuration: Duration(milliseconds: 200),
                  fadeOutDuration: Duration(milliseconds: 50),
                  image: image!,
                  // width: width,
                  // height: height,
                  fit: fit,
                  imageErrorBuilder: (context, error, stackTrace) =>
                      Image.asset(
                        bookImage,
                        // width: width,
                        // height: height,
                        fit: fit,
                      ),
                ),
              )
            : Image.asset(
                bookImage,
                // width: width,
                // height: height,
                fit: fit,
                opacity: AlwaysStoppedAnimation(0.5),
              ),
      ),
    );
  }
}
