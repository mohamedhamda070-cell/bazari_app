import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

const kUrl = 'https://xusgsvqawxabvmqinlvo.supabase.co';
const kKey = 'sb_publishable_H6IGFl4elqSCYAixzEUn_Q_cDfPbORV';

SupabaseClient get db => Supabase.instance.client;
String get me => db.auth.currentUser!.id;

const ivory = Color(0xFFFBF6EA);
const ivory2 = Color(0xFFF3EAD3);
const gold = Color(0xFFB8860B);
const goldLight = Color(0xFFE6C766);
const ink = Color(0xFF3B2F14);

const cats = <String, String>{
  'market': 'السوق',
  'clinics': 'العيادات',
  'restaurants': 'المطاعم',
  'cafes': 'الكافيهات',
  'home': 'البيزنس المنزلي',
};
const catIcons = <String, IconData>{
  'market': Icons.storefront,
  'clinics': Icons.local_hospital,
  'restaurants': Icons.restaurant,
  'cafes': Icons.local_cafe,
  'home': Icons.home_work,
};

ThemeData bazariTheme() => ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: ivory,
      colorScheme: ColorScheme.fromSeed(seedColor: gold, surface: ivory),
      appBarTheme: const AppBarTheme(
          backgroundColor: ivory, foregroundColor: ink, elevation: 0, centerTitle: true),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: goldLight)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: goldLight)),
      ),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
    );

BoxDecoration card3d() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: goldLight.withOpacity(.6)),
      boxShadow: [
        BoxShadow(color: gold.withOpacity(.18), blurRadius: 14, offset: const Offset(0, 6)),
        const BoxShadow(color: Colors.white, blurRadius: 4, offset: Offset(-2, -2)),
      ],
    );

void toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

String publicUrl(String path) => db.storage.from('media').getPublicUrl(path);

// Read the picked image bytes with fallbacks: some phones hand back a path whose
// direct read fails, so try the file handle and a temp copy before giving up.
Future<Uint8List?> tryBytes(XFile f) async {
  try {
    final b = await f.readAsBytes();
    if (b.isNotEmpty) return b;
  } catch (_) {}
  try {
    final b = await File(f.path).readAsBytes();
    if (b.isNotEmpty) return b;
  } catch (_) {}
  try {
    final tmp = '${Directory.systemTemp.path}/bz_${DateTime.now().microsecondsSinceEpoch}';
    await f.saveTo(tmp);
    final b = await File(tmp).readAsBytes();
    try {
      await File(tmp).delete();
    } catch (_) {}
    if (b.isNotEmpty) return b;
  } catch (_) {}
  return null;
}

Future<String> uploadBytes(Uint8List bytes, String name, String folder) async {
  final ext = name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
  final path = '${me}/$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
  await db.storage.from('media').uploadBinary(path, bytes,
      fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg'));
  return publicUrl(path);
}

Future<String> uploadImage(XFile f, String folder) async {
  final b = await tryBytes(f);
  if (b == null) throw 'مش عارف أقرأ الصورة من الموبايل';
  return uploadBytes(b, f.name, folder);
}

class Avatar extends StatelessWidget {
  final String? url;
  final double r;
  const Avatar(this.url, {super.key, this.r = 20});
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: r,
        backgroundColor: ivory2,
        backgroundImage: (url != null && url!.isNotEmpty) ? NetworkImage(url!) : null,
        child: (url == null || url!.isEmpty) ? Icon(Icons.person, color: gold, size: r) : null,
      );
}

class VerifiedBadge extends StatelessWidget {
  final bool on;
  final double s;
  const VerifiedBadge(this.on, {super.key, this.s = 16});
  @override
  Widget build(BuildContext context) =>
      on ? Icon(Icons.verified, color: const Color(0xFF1D9BF0), size: s) : const SizedBox.shrink();
}

String myRole = 'user';
Future<void> loadMyRole() async {
  try {
    final r = await db.from('profiles').select('role').eq('id', me).single();
    myRole = r['role'] ?? 'user';
  } catch (_) {}
}

Future<void> pushPage(BuildContext c, Widget w) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => Directionality(textDirection: TextDirection.rtl, child: w)));

/// Read ticks: 0 sent (one ring), 1 delivered (two rings), 2 read (two filled glowing rings).
class Ticks extends StatelessWidget {
  final int state;
  const Ticks(this.state, {super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(22, 12), painter: _TickPainter(state));
}

class _TickPainter extends CustomPainter {
  final int s;
  _TickPainter(this.s);
  @override
  void paint(Canvas c, Size z) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = s == 2 ? gold : Colors.black45;
    final fill = Paint()..color = gold;
    final glow = Paint()
      ..color = goldLight.withOpacity(.8)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    void ring(double x) {
      if (s == 2) {
        c.drawCircle(Offset(x, 6), 5, glow);
        c.drawCircle(Offset(x, 6), 4.2, fill);
      } else {
        c.drawCircle(Offset(x, 6), 4.2, stroke);
      }
    }
    ring(6);
    if (s >= 1) ring(15);
  }

  @override
  bool shouldRepaint(_TickPainter o) => o.s != s;
}

String hhmm(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '';
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

Future<bool> confirm(BuildContext c, String msg, {String ok = 'تأكيد'}) async {
  final r = await showDialog<bool>(
      context: c,
      builder: (_) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              content: Text(msg),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: Text(ok, style: const TextStyle(color: Colors.red))),
              ],
            ),
          ));
  return r == true;
}
