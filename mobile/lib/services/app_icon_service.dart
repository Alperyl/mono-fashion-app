import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class AppIconService {
  static const _channel = MethodChannel('kolekt/app_icon');
  bool? _lastRequested;

  Future<void> syncAppIcon({required bool isLight}) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        _lastRequested == isLight) {
      return;
    }
    _lastRequested = isLight;
    try {
      await _channel.invokeMethod<void>('syncAppIcon', {'isLight': isLight});
    } on MissingPluginException {
      _retryLater(isLight);
    } on PlatformException {
      _retryLater(isLight);
    }
  }

  void _retryLater(bool failed) {
    if (_lastRequested == failed) _lastRequested = null;
  }
}

/// MaterialApp resolves system brightness as well as explicit light/dark modes.
class AppIconSync extends StatefulWidget {
  const AppIconSync({super.key, required this.child});
  final Widget child;

  @override
  State<AppIconSync> createState() => _AppIconSyncState();
}

class _AppIconSyncState extends State<AppIconSync> {
  final _service = AppIconService();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final light = Theme.of(context).brightness == Brightness.light;
    unawaited(_service.syncAppIcon(isLight: light));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
