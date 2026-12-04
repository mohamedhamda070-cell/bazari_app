import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'core.dart';
import 'chat.dart';

class SupportPage extends StatefulWidget {
  const SupportPage({super.key});
  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  List<Map<String, dynamic>> msgs = [];
  final ctl = TextEditingController();
  Timer? t;
  @override
  void initState() {
    super.initState();
    load();
    t = Timer.periodic(const Duration(seconds: 4), (_) => load());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      await db.rpc('mark_support_read');
      msgs = List<Map<String, dynamic>>.from(await db.from('support_messages').select().eq('user_id', me).order('created_at').limit(200));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> send() async {
    final t = ctl.text.trim();
    if (t.isEmpty) return;
    ctl.clear();
    try {
      await db.from('support_messages').insert({'user_id': me, 'from_admin': false, 'body': t, 'kind': 'text'});
      await load();
    } catch (_) {}
  }

  Future<void> verify() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
    if (f == null) return;
    try {
      final u = await uploadImage(f, 'verify');
      await db.rpc('request_verification', params: {'p_doc': u});
      if (mounted) toast(context, 'تم إرسال طلب التوثيق');
      load();
    } catch (e) {
      if (mounted) toast(context, 'تعذر إرسال الطلب');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('خدمة العملاء'), actions: [TextButton.icon(onPressed: verify, icon: const Icon(Icons.verified, color: Color(0xFF1D9BF0)), label: const Text('طلب توثيق', style: TextStyle(color: ink)))]),
        body: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(10), children: [
              for (final m in msgs) MsgBubble(m: m, mine: m['from_admin'] != true, senderName: m['from_admin'] == true ? 'خدمة العملاء' : null),
            ]),
          ),
          SafeArea(child: Padding(padding: const EdgeInsets.all(8), child: Row(children: [Expanded(child: TextField(controller: ctl, decoration: const InputDecoration(hintText: 'اكتب رسالة...', isDense: true))), IconButton(icon: const Icon(Icons.send, color: gold), onPressed: send)]))),
        ]),
      );
}
