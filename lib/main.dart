import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core.dart';
import 'auth.dart';
import 'home.dart';
import 'welcome.dart';
import 'push.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: kUrl, anonKey: kKey);
  initPush();
  runApp(const BazariApp());
}

class BazariApp extends StatefulWidget {
  const BazariApp({super.key});
  @override
  State<BazariApp> createState() => _BazariAppState();
}

class _BazariAppState extends State<BazariApp> {
  bool welcomed = false;
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'بازاري',
        debugShowCheckedModeBanner: false,
        theme: bazariTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: !welcomed ? WelcomeScreen(onDone: () => setState(() => welcomed = true)) : StreamBuilder<AuthState>(
          stream: db.auth.onAuthStateChange,
          builder: (c, s) =>
              db.auth.currentSession == null ? const AuthScreen() : const HomeShell(),
        ),
      );
}
