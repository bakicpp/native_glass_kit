import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'messages.g.dart';

/// Draws a square image of [pixels] by [pixels].
typedef GlassIconRasterizer = Future<ui.Image> Function(int pixels);

/// An icon for native controls, which can't show Flutter widgets.
@immutable
class GlassIcon {
  /// An SF Symbol, such as `house.fill`. [fallback] is shown where there are
  /// no SF Symbols.
  const GlassIcon.symbol(String this.symbol, {required IconData fallback})
    : icon = fallback,
      image = null,
      rasterizer = null,
      isCircle = false,
      isTemplate = true;

  /// An icon from an icon font, such as `Icons.home`.
  const GlassIcon.icon(IconData this.icon)
    : symbol = null,
      image = null,
      rasterizer = null,
      isCircle = false,
      isTemplate = true;

  /// A picture. With [isTemplate] only its shape is used, in the control's own
  /// color.
  const GlassIcon.image(ImageProvider this.image, {this.isTemplate = true})
    : symbol = null,
      icon = null,
      rasterizer = null,
      isCircle = false;

  /// A photo in its own colors, cut to a circle, such as a profile picture.
  const GlassIcon.avatar(ImageProvider this.image)
    : symbol = null,
      icon = null,
      rasterizer = null,
      isCircle = true,
      isTemplate = false;

  /// Anything you can draw into an image, such as an SVG:
  ///
  /// ```dart
  /// GlassIcon.raster((pixels) async {
  ///   final svg = await vg.loadPicture(SvgAssetLoader('assets/home.svg'), null);
  ///   final recorder = PictureRecorder();
  ///   final canvas = Canvas(recorder)..scale(pixels / svg.size.width);
  ///   canvas.drawPicture(svg.picture);
  ///   return recorder.endRecording().toImage(pixels, pixels);
  /// })
  /// ```
  ///
  /// Keep the icon in a field or a constant function: a new function each
  /// build means a new icon each build.
  const GlassIcon.raster(
    GlassIconRasterizer this.rasterizer, {
    this.isTemplate = true,
  }) : symbol = null,
       icon = null,
       image = null,
       isCircle = false;

  final String? symbol;
  final IconData? icon;
  final ImageProvider? image;
  final GlassIconRasterizer? rasterizer;
  final bool isTemplate;
  final bool isCircle;

  @override
  bool operator ==(Object other) =>
      other is GlassIcon &&
      other.symbol == symbol &&
      other.icon == icon &&
      other.image == image &&
      other.rasterizer == rasterizer &&
      other.isCircle == isCircle &&
      other.isTemplate == isTemplate;

  @override
  int get hashCode =>
      Object.hash(symbol, icon, image, rasterizer, isTemplate, isCircle);

  static final Map<(GlassIcon, int), FutureOr<GlassIconData>> _cache = {};

  /// The icon as the native side needs it. Not a future once it is known.
  FutureOr<GlassIconData> resolve(double size, double devicePixelRatio) {
    if (symbol != null) {
      return GlassIconData(symbol: symbol, scale: 1, isTemplate: true);
    }
    final pixels = (size * devicePixelRatio).round();
    final key = (this, pixels);
    final known = _cache[key];
    if (known != null) return known;
    if (_cache.length > 200) _cache.clear();
    return _cache[key] = _render(pixels).then(
      (png) => _cache[key] = GlassIconData(
        png: png,
        scale: devicePixelRatio,
        isTemplate: isTemplate,
      ),
      onError: (Object error, StackTrace stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'native_glass_kit',
            context: ErrorDescription('while drawing a GlassIcon'),
          ),
        );
        // Show nothing now, but try again next time.
        _cache.remove(key);
        return GlassIconData(scale: 1, isTemplate: isTemplate);
      },
    );
  }

  Future<Uint8List> _render(int pixels) async {
    final ui.Image result;
    if (rasterizer != null) {
      result = await rasterizer!(pixels);
    } else {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final side = pixels.toDouble();
      if (icon != null) {
        _paintGlyph(canvas, icon!, side);
      } else {
        final photo = await _load(image!);
        if (isCircle) {
          canvas.clipPath(Path()..addOval(Offset.zero & Size.square(side)));
        }
        paintImage(
          canvas: canvas,
          rect: Offset.zero & Size.square(side),
          image: photo,
          fit: isCircle ? BoxFit.cover : BoxFit.contain,
          filterQuality: FilterQuality.medium,
        );
      }
      final picture = recorder.endRecording();
      result = await picture.toImage(pixels, pixels);
      picture.dispose();
    }
    final bytes = await result.toByteData(format: ui.ImageByteFormat.png);
    result.dispose();
    return bytes!.buffer.asUint8List();
  }

  static void _paintGlyph(Canvas canvas, IconData icon, double side) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          inherit: false,
          fontSize: side,
          height: 1,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontFamilyFallback: icon.fontFamilyFallback,
          color: const Color(0xFF000000),
        ),
      ),
    )..layout();
    painter.paint(
      canvas,
      Offset((side - painter.width) / 2, (side - painter.height) / 2),
    );
    painter.dispose();
  }

  static Future<ui.Image> _load(ImageProvider provider) {
    final completer = Completer<ui.Image>();
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        completer.complete(info.image);
        stream.removeListener(listener);
      },
      onError: (error, stack) {
        completer.completeError(error, stack);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return completer.future;
  }
}

/// Draws a [GlassIcon] in Flutter, for the fallback.
class GlassIconView extends StatelessWidget {
  const GlassIconView(
    this.icon, {
    super.key,
    required this.size,
    required this.color,
  });

  final GlassIcon icon;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (icon.icon != null) return Icon(icon.icon, size: size, color: color);
    final tint = icon.isTemplate ? color : null;
    if (icon.image != null) {
      final image = Image(
        image: icon.image!,
        width: size,
        height: size,
        fit: icon.isCircle ? BoxFit.cover : null,
        color: tint,
      );
      return icon.isCircle ? ClipOval(child: image) : image;
    }
    final data = icon.resolve(size, MediaQuery.devicePixelRatioOf(context));
    return FutureBuilder(
      future: data is Future<GlassIconData> ? data : null,
      initialData: data is GlassIconData ? data : null,
      builder: (_, snapshot) {
        final png = snapshot.data?.png;
        return png == null
            ? SizedBox.square(dimension: size)
            : Image.memory(png, width: size, height: size, color: tint);
      },
    );
  }
}

/// Collects the icons of one control. [data] is null until all are ready.
class GlassIconSet {
  GlassIconSet(this._size, this._devicePixelRatio);

  final double _size;
  final double _devicePixelRatio;
  final List<Future<GlassIconData>> _pending = [];

  GlassIconData? operator [](GlassIcon? icon) {
    if (icon == null) return null;
    final data = icon.resolve(_size, _devicePixelRatio);
    if (data is GlassIconData) return data;
    _pending.add(data);
    return null;
  }

  /// Completes when every icon asked for is ready, or null if they all are.
  Future<void>? get ready => _pending.isEmpty ? null : Future.wait(_pending);
}
