// Push notifications need a Firebase web app + service worker, which this build
// does not ship. In-app notifications (the bell) still work from the database.
Future<void> initPush() async {}

Future<void> registerPush() async {}
