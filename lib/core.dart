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

Future<String> uploadImage(XFile f, String folder) async {
  final Uint8List bytes = await f.readAsBytes();
  final ext = f.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
  final path = '${me}/$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
  await db.storage.from('media').uploadBinary(path, bytes,
      fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg'));
  return publicUrl(path);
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
