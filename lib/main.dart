import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core.dart';
import 'auth.dart';
import 'home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: kUrl, anonKey: kKey);
  runApp(const BazariApp());
}

class BazariApp extends StatelessWidget {
  const BazariApp({super.key});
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
        home: StreamBuilder<AuthState>(
          stream: db.auth.onAuthStateChange,
          builder: (c, s) =>
              db.auth.currentSession == null ? const AuthScreen() : const HomeShell(),
        ),
      );
}
