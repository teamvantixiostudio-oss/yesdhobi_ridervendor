import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:yesdhobi_ridervendor/theme.dart';
import 'package:yesdhobi_ridervendor/screens/splash_screen.dart';
import 'package:yesdhobi_ridervendor/services/rider_notification_service.dart';
import 'package:yesdhobi_ridervendor/services/vendor_notification_service.dart';
import 'package:yesdhobi_ridervendor/services/api_client.dart';
import 'package:yesdhobi_ridervendor/services/vendor_order_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiClient.instance.init();
  await VendorOrderService.instance.init();
  await RiderNotificationService.instance.initialize();
  await VendorNotificationService.instance.initialize();
  runApp(const MyApp());
}

class _WebScrollBehavior extends MaterialScrollBehavior {
  const _WebScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: RiderNotificationService.instance.navigatorKey,
      title: 'Yes Dhobi Partner',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _WebScrollBehavior(),
      theme: AppTheme.lightTheme,
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        if (!kIsWeb) return child;

        final mq = MediaQuery.of(context);
        final screenWidth = mq.size.width;
        // On mobile viewports (<= 600px), render full-bleed.
        // On tablets and desktops, frame the partner portal cleanly so cards,
        // modals, and bottom sheets never over-stretch across wide monitors.
        if (screenWidth <= 600) return child;

        final double maxFrameWidth = screenWidth >= 1024 ? 720 : 620;
        final double effectiveWidth =
            screenWidth < maxFrameWidth ? screenWidth : maxFrameWidth;

        return ColoredBox(
          color: const Color(0xFFF1F5F9),
          child: Center(
            child: Container(
              width: effectiveWidth,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.symmetric(
                  vertical: BorderSide(
                    color: Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 24,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: MediaQuery(
                data: mq.copyWith(
                  size: Size(effectiveWidth, mq.size.height),
                ),
                child: child,
              ),
            ),
          ),
        );
      },
      home: const SplashScreen(),
    );
  }
}
