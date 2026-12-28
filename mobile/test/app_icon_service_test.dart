import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mono_fashion/services/app_icon_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('kolekt/app_icon');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  testWidgets(
    'Sistem parlaklığı ve açık/koyu seçimleri aynı simgeyi tekrarlamaz',
    (t) async {
      final calls = <bool>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'syncAppIcon');
        calls.add(call.arguments['isLight'] as bool);
        return null;
      });
      final platform = t.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.light;
      Future<void> change(ThemeMode mode) async {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            themeMode: mode,
            themeAnimationDuration: Duration.zero,
            home: const AppIconSync(child: SizedBox()),
          ),
        );
        await t.pumpAndSettle();
      }

      await change(ThemeMode.dark);
      await change(ThemeMode.light);
      await change(ThemeMode.system);
      platform.platformBrightnessTestValue = Brightness.dark;
      await t.pumpAndSettle();
      expect(calls, [false, true, false]);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'Kanal hatasından sonra aynı seçim tekrar denenebilir',
    (t) async {
      final service = AppIconService();
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw MissingPluginException(),
      );
      await service.syncAppIcon(isLight: true);
      var attempts = 0;
      messenger.setMockMethodCallHandler(channel, (_) async {
        if (++attempts == 1) throw PlatformException(code: 'unavailable');
        return null;
      });
      await service.syncAppIcon(isLight: true);
      await service.syncAppIcon(isLight: true);
      await service.syncAppIcon(isLight: true);
      expect(attempts, 2);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'Android dışında kanal çağrılmaz',
    (t) async {
      var called = false;
      messenger.setMockMethodCallHandler(channel, (_) async {
        called = true;
        return null;
      });
      await AppIconService().syncAppIcon(isLight: false);
      expect(called, isFalse);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{TargetPlatform.iOS}),
  );
}
