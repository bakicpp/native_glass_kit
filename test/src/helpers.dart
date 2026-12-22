import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_glass_kit/native_glass_kit.dart';
import 'package:native_glass_kit/src/core/messages.g.dart';

const icon = GlassIcon.symbol('star', fallback: IconData(0x2605));

/// An app without Material: the package has to work without it.
Widget app(
  Widget child, {
  Brightness brightness = Brightness.light,
  bool highContrast = false,
}) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, _, _) => builder(context),
  ),
  builder: (context, navigator) => MediaQuery(
    data: MediaQuery.of(context).copyWith(highContrast: highContrast),
    child: GlassTheme(brightness: brightness, child: navigator!),
  ),
  home: Center(child: child),
);

/// Stands in for the iOS side: remembers what Dart sends it, and can report
/// events back.
class FakeIos {
  FakeIos(this.tester) {
    GlassSupport.debugOverrideIsNative = true;
    tester.binding.defaultBinaryMessenger.allMessagesHandler = _handle;
    addTearDown(() {
      GlassSupport.debugOverrideIsNative = null;
      tester.binding.defaultBinaryMessenger.allMessagesHandler = null;
    });
  }

  static const MessageCodec<Object?> _codec =
      GlassControlHostApi.pigeonChannelCodec;
  static const _prefix = 'dev.flutter.pigeon.native_glass_kit.';

  final WidgetTester tester;

  /// What each view was made with, by view id.
  final Map<int, Object?> created = {};

  /// Every update sent to a view, in order.
  final List<Object?> updates = [];

  /// `accept` or `reject`, in order.
  final List<String> gestures = [];
  final List<bool> focusChanges = [];

  GlassDialogData? dialog;
  int? dialogAnswer;

  GlassControlConfig get control => created.values.single as GlassControlConfig;
  GlassSurfaceData get surface => created.values.single as GlassSurfaceData;

  Future<ByteData?>? _handle(
    String channel,
    MessageHandler? handler,
    ByteData? message,
  ) async {
    if (channel == SystemChannels.platform_views.name) {
      final call = const StandardMethodCodec().decodeMethodCall(message);
      switch (call.method) {
        case 'create':
          final args = call.arguments as Map;
          created[args['id'] as int] = _codec.decodeMessage(
            ByteData.sublistView(args['params'] as Uint8List),
          );
        case 'acceptGesture':
          gestures.add('accept');
        case 'rejectGesture':
          gestures.add('reject');
      }
      return const StandardMethodCodec().encodeSuccessEnvelope(null);
    }
    if (channel.startsWith(_prefix)) {
      final args = _codec.decodeMessage(message)! as List;
      if (channel.contains('GlassDialogHostApi')) {
        dialog = args.single as GlassDialogData;
        return _codec.encodeMessage([dialogAnswer]);
      }
      if (channel.contains('.setFocus')) {
        focusChanges.add(args.single as bool);
      } else {
        updates.add(args.single);
      }
      return _codec.encodeMessage([null]);
    }
    return handler?.call(message);
  }

  /// Reports an event of the only view, such as
  /// `GlassControlFlutterApi.onToggled`.
  Future<void> send(String event, List<Object?> args) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      '$_prefix$event.${created.keys.single}',
      _codec.encodeMessage(args),
      (_) {},
    );
    await tester.pump();
  }
}
