import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'core.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool signup = true;
  bool busy = false;
  final name = TextEditingController();
  final email = TextEditingController();
  final pass = TextEditingController();
  final age = TextEditingController();
  final address = TextEditingController();
  String gender = 'male';
  XFile? photo;

  Future<void> submit() async {
    final u = email.text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
    final e = '$u@users.bazari.app';
    if (!RegExp(r'^[a-z0-9_.]{3,30}$').hasMatch(u) || pass.text.length < 6) {
      toast(context, 'اسم المستخدم حروف إنجليزية وأرقام فقط (3 على الأقل). اسمك الكامل بيتكتب في خانة الاسم فوق. كلمة السر 6 أحرف على الأقل');
      return;
    }
    if (signup && name.text.trim().isEmpty) {
      toast(context, 'اكتب الاسم');
      return;
    }
    setState(() => busy = true);
    try {
      if (signup) {
        final r = await db.auth.signUp(email: e, password: pass.text, data: {'name': name.text.trim()});
        if (r.session == null) {
          await db.auth.signInWithPassword(email: e, password: pass.text);
        }
        String? av;
        if (photo != null) av = await uploadImage(photo!, 'avatar');
        await db.rpc('update_my_profile', params: {
          'p_name': name.text.trim(),
          'p_avatar': av,
          'p_age': int.tryParse(age.text.trim()),
          'p_gender': gender,
          'p_address': address.text.trim(),
          'p_bio': null,
        });
      } else {
        await db.auth.signInWithPassword(email: e, password: pass.text);
      }
    } on AuthException catch (ex) {
      if (mounted) toast(context, 'خطأ: ${ex.message}');
    } catch (ex) {
      if (mounted) toast(context, 'حصل خطأ: $ex');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const SizedBox(height: 20),
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [goldLight, gold]),
                    boxShadow: [BoxShadow(color: gold.withOpacity(.4), blurRadius: 18, offset: const Offset(0, 8))]),
                child: const Icon(Icons.storefront, color: Colors.white, size: 50),
              ),
            ),
            const SizedBox(height: 12),
            const Center(child: Text('بازاري', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: ink))),
            const SizedBox(height: 24),
            if (signup) ...[
              Center(
                child: GestureDetector(
                  onTap: () async {
                    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 80);
                    if (f != null) setState(() => photo = f);
                  },
                  child: Stack(alignment: Alignment.bottomLeft, children: [
                    photo == null
                        ? const Avatar(null, r: 40)
                        : FutureBuilder(
                            future: photo!.readAsBytes(),
                            builder: (c, s) => CircleAvatar(
                                radius: 40,
                                backgroundImage: s.hasData ? MemoryImage(s.data!) : null)),
                    const CircleAvatar(radius: 13, backgroundColor: gold, child: Icon(Icons.add_a_photo, size: 14, color: Colors.white)),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'الاسم (عربي أو إنجليزي)')),
              const SizedBox(height: 10),
            ],
            TextField(controller: email, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'اسم المستخدم للدخول (إنجليزي بدون مسافات)')),
            const SizedBox(height: 10),
            TextField(controller: pass, obscureText: true, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'كلمة السر')),
            if (signup) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السن'))),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: gender,
                    decoration: const InputDecoration(labelText: 'النوع'),
                    items: const [
                      DropdownMenuItem(value: 'male', child: Text('ذكر')),
                      DropdownMenuItem(value: 'female', child: Text('أنثى')),
                    ],
                    onChanged: (v) => setState(() => gender = v ?? 'male'),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              TextField(controller: address, decoration: const InputDecoration(labelText: 'العنوان / المكان')),
            ],
            const SizedBox(height: 20),
            FilledButton(onPressed: busy ? null : submit, child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(signup ? 'إنشاء حساب مجاني' : 'دخول')),
            TextButton(onPressed: () => setState(() => signup = !signup), child: Text(signup ? 'عندي حساب؟ دخول' : 'مفيش حساب؟ سجّل مجاناً', style: const TextStyle(color: gold))),
          ]),
        ),
      ),
    );
  }
}
