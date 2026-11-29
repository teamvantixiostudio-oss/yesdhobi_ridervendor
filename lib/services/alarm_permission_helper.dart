import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Handles Android 14+ full-screen intent permission checks and continuous
/// alarm audio for incoming rider pickups and vendor orders.
class AlarmPermissionHelper {
  AlarmPermissionHelper._();

  static const MethodChannel _channel =
      MethodChannel('com.yesdhobi.partner/alarm_alert');

  static bool _hasPromptedThisSession = false;

  static Future<bool> canUseFullScreenIntent() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }
    try {
      final allowed =
          await _channel.invokeMethod<bool>('canUseFullScreenIntent');
      return allowed ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openFullScreenIntentSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>('openFullScreenIntentSettings');
    } catch (_) {}
  }

  static Future<void> startAlarmSound() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>('startAlarmSound');
    } catch (_) {}
  }

  static Future<void> stopAlarmSound() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>('stopAlarmSound');
    } catch (_) {}
  }

  /// Checks Android 14+ full-screen notification permission once per session
  /// and prompts the partner to enable it in Settings when disabled.
  static Future<void> ensureFullScreenPermissionPrompt(
      BuildContext context) async {
    if (_hasPromptedThisSession) return;
    final allowed = await canUseFullScreenIntent();
    if (allowed || !context.mounted) return;

    _hasPromptedThisSession = true;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.notifications_active_rounded,
                color: Color(0xFF2563EB), size: 24),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Enable Full-Screen Alerts',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: const Text(
          'Android blocks full-screen order alarms by default. '
          'Turn on "Allow full screen notifications" in Settings so new '
          'pickups and orders wake your screen and ring immediately.',
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Later'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              await openFullScreenIntentSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
}
