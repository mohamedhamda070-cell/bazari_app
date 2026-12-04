import 'package:flutter/material.dart';
import 'core.dart';
import 'support.dart';

class AdRequestPage extends StatefulWidget {
  const AdRequestPage({super.key});
  @override
  State<AdRequestPage> createState() => _AdRequestPageState();
}

class _AdRequestPageState extends State<AdRequestPage> {
  List<Map<String, dynamic>> posts = [];
  String? postId;
  int days = 7;
  String method = 'vodafone_cash';
  final note = TextEditingController();
  bool busy = false;
  @override
  void initState() {
    super.initState();
    db.from('posts').select('id,title').eq('user_id', me).isFilter('repost_of', null).order('created_at', ascending: false).limit(50).then((v) {
      if (mounted) setState(() => posts = List<Map<String, dynamic>>.from(v));
    });
  }

  Future<void> submit() async {
    if (postId == null) {
      toast(context, 'اختر المنشور');
      return;
    }
    setState(() => busy = true);
    try {
      await db.rpc('request_ad', params: {'p_post': postId, 'p_days': days, 'p_method': method, 'p_note': note.text.trim()});
      if (!mounted) return;
      toast(context, 'تم إرسال الطلب. سيتواصل معك المالك في خدمة العملاء لترتيب الدفع');
      Navigator.pop(context);
      pushPage(context, const SupportPage());
    } catch (_) {
      if (mounted) toast(context, 'تعذر إرسال الطلب');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('إعلان ممول')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('اجعل منشورك يظهر للجميع بعلامة "إعلان ممول". بعد إرسال الطلب سيتواصل معك المالك في خدمة العملاء لترتيب الدفع، وبعد التأكد يتم تفعيل الإعلان.'),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: postId,
            decoration: const InputDecoration(labelText: 'المنشور'),
            items: [for (final p in posts) DropdownMenuItem(value: p['id'] as String, child: Text(p['title'] ?? '', overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => postId = v),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            value: days,
            decoration: const InputDecoration(labelText: 'مدة الإعلان'),
            items: [for (final d in [3, 7, 14, 30]) DropdownMenuItem(value: d, child: Text('$d يوم'))],
            onChanged: (v) => setState(() => days = v ?? 7),
          ),
          const SizedBox(height: 14),
          const Text('وسيلة الدفع المفضلة', style: TextStyle(fontWeight: FontWeight.bold)),
          RadioListTile<String>(value: 'vodafone_cash', groupValue: method, activeColor: gold, title: const Text('فودافون كاش'), onChanged: (v) => setState(() => method = v!)),
          RadioListTile<String>(value: 'etisalat_cash', groupValue: method, activeColor: gold, title: const Text('اتصالات كاش'), onChanged: (v) => setState(() => method = v!)),
          RadioListTile<String>(value: 'fawry', groupValue: method, activeColor: gold, title: const Text('تحويل من أي فرع فوري'), onChanged: (v) => setState(() => method = v!)),
          TextField(controller: note, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
          const SizedBox(height: 18),
          FilledButton(onPressed: busy ? null : submit, child: const Text('إرسال الطلب')),
        ]),
      );
}
