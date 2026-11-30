import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'app/bindings/initial_binding.dart';
import 'app/routes/app_pages.dart';
import 'app/theme/app_theme.dart';
import 'core/utils/app_logger.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    AppLogger.error('FlutterError', details.exception, details.stack);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppLogger.error('PlatformError', error, stack);
    return true;
  };

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    AppLogger.info('Startup', 'Firebase initialized successfully.');
  } catch (e, st) {
    AppLogger.error('FirebaseInit', e, st);
    rethrow;
  }

  runApp(const NilaDeliveryApp());
}

class NilaDeliveryApp extends StatelessWidget {
  const NilaDeliveryApp({super.key});

  @override
  Widget build(BuildContext context) => GetMaterialApp(
        title: 'Nila Home Care Delivery',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        initialBinding: InitialBinding(),
        initialRoute: AppPages.initial,
        getPages: AppPages.pages,
      );
}
