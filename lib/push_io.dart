import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'core.dart';

bool _pushReady = false;

Future<void> initPush() async {
  try {
    await Firebase.initializeApp();
    _pushReady = true;
    FirebaseMessaging.instance.onTokenRefresh.listen(_save);
    db.auth.onAuthStateChange.listen((s) {
      if (s.session != null) registerPush();
    });
    if (db.auth.currentSession != null) registerPush();
  } catch (_) {}
}

Future<void> registerPush() async {
  if (!_pushReady) return;
  try {
    await FirebaseMessaging.instance.requestPermission();
    final t = await FirebaseMessaging.instance.getToken();
    if (t != null) await _save(t);
  } catch (_) {}
}

Future<void> _save(String t) async {
  final u = db.auth.currentUser;
  if (u == null) return;
  try {
    await db.from('device_tokens').upsert({'token': t, 'user_id': u.id, 'updated_at': DateTime.now().toUtc().toIso8601String()});
  } catch (_) {}
}
