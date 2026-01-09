import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:runit/core/theme/app_theme.dart';
import 'package:runit/core/theme/notifier.dart';
import 'package:runit/presentation/screens/splash/splash_screen.dart';
import 'firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: "env");
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform,);

  
  runApp(

    ChangeNotifierProvider(
      create: (_) => ThemeNotifier(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {

    return Consumer<ThemeNotifier>(
      builder: (context, themeNotifier, child) {
        return MaterialApp(
          title: 'Run It',
          debugShowCheckedModeBanner: false,

          // --- Início das Mudanças do Tema ---
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme, // O tema escuro
          themeMode: themeNotifier.currentThemeMode, // O modo atual
          // --- Fim das Mudanças do Tema ---

          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('en'),
            Locale('pt', 'BR'),
          ],
          home: const SplashScreen(),
        );
      },
    );
  }
}

