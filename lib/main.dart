import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:just_audio_background/just_audio_background.dart'
    show JustAudioBackground;
import 'package:logging/logging.dart' show Logger, Level;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart' show MultiProvider;

import './util/dependencies.dart';
import './util/router.dart';

void main() async {
  // set logger level and format
  if (kDebugMode) Logger.root.level = Level.ALL;
  Logger.root.onRecord.listen((record) {
    // if you prefer debugPrint over print
    debugPrint(
      '\x1b[1;33m ${record.loggerName}(${record.level.name}): ${record.time}: ${record.message}\x1b[0m',
    );
    // ignore: avoid_print
    // print(
    //   '\x1b[1;33m ${record.loggerName}(${record.level.name}): ${record.time}: ${record.message}\x1b[0m',
    // );
  });

  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.ryanheise.bg_demo.channel.audio',
    androidNotificationChannelName: 'Audio playback',
    androidNotificationOngoing: true,
  );

  // WidgetsFlutterBinding.ensureInitialized();
  // print('main...databaseservice.instance');
  // await DatabaseService.instance;
  // await DatabaseService.open();

  runApp(MultiProvider(providers: providers, child: const MyApp()));
}

class MyApp extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          brightness: MediaQuery.platformBrightnessOf((context)),
          seedColor: Colors.cyanAccent,
        ),
      ),
    );
  }
}
