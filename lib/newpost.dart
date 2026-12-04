import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'core.dart';

class NewPostPage extends StatefulWidget {
  final String? pageId;
  const NewPostPage({super.key, this.pageId});
  @override
  State<NewPostPage> createState() => _NewPostPageState();
}

class _NewPostPageState extends State<NewPostPage> {
  String cat = 'market';
  final title = TextEditingController();
  final details = TextEditingController();
  final price = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  List<XFile> imgs = [];
  bool busy = false;

  Future<void> pick() async {
    final left = 7 - imgs.length;
    if (left <= 0) {
      toast(context, 'الحد الأقصى 7 صور');
      return;
    }
    final f = await ImagePicker().pickMultiImage(maxWidth: 1400, imageQuality: 80, limit: left);
    if (f.isNotEmpty) setState(() => imgs = [...imgs, ...f].take(7).toList());
  }

  Future<void> publish() async {
    if (title.text.trim().isEmpty) {
      toast(context, 'اكتب عنوان المنشور');
      return;
    }
    setState(() => busy = true);
    try {
      final urls = <String>[];
      for (final f in imgs) {
        urls.add(await uploadImage(f, 'posts'));
      }
      await db.from('posts').insert({
        'user_id': me,
        'category': cat,
        'title': title.text.trim(),
        'details': details.text.trim(),
        'price': num.tryParse(price.text.trim()),
        'phone': phone.text.trim(),
        'address': address.text.trim(),
        'images': urls,
        'page_id': widget.pageId,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, 'تعذر النشر: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('منشور جديد')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Wrap(spacing: 8, children: [
              for (final e in cats.entries)
                ChoiceChip(avatar: Icon(catIcons[e.key], size: 16, color: gold), label: Text(e.value), selected: cat == e.key, selectedColor: goldLight, onSelected: (_) => setState(() => cat = e.key)),
            ]),
            const SizedBox(height: 14),
            SizedBox(
              height: 90,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                GestureDetector(
                  onTap: pick,
                  child: Container(width: 90, margin: const EdgeInsets.only(left: 8), decoration: card3d(), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.add_photo_alternate, color: gold, size: 30), Text('${imgs.length}/7', style: const TextStyle(fontSize: 12))])),
                ),
                for (int i = 0; i < imgs.length; i++)
                  Stack(children: [
                    Container(
                      width: 90,
                      margin: const EdgeInsets.only(left: 8),
                      decoration: card3d(),
                      clipBehavior: Clip.antiAlias,
                      child: FutureBuilder(future: imgs[i].readAsBytes(), builder: (c, s) => s.hasData ? Image.memory(s.data!, fit: BoxFit.cover) : const SizedBox()),
                    ),
                    Positioned(top: 0, right: 0, child: GestureDetector(onTap: () => setState(() => imgs.removeAt(i)), child: const CircleAvatar(radius: 10, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 12, color: Colors.white)))),
                  ]),
              ]),
            ),
            const SizedBox(height: 14),
            TextField(controller: title, decoration: const InputDecoration(labelText: 'العنوان')),
            const SizedBox(height: 10),
            TextField(controller: details, maxLines: 4, decoration: const InputDecoration(labelText: 'التفاصيل')),
            const SizedBox(height: 10),
            TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر (اختياري)')),
            const SizedBox(height: 10),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم التواصل')),
            const SizedBox(height: 10),
            TextField(controller: address, decoration: const InputDecoration(labelText: 'العنوان')),
            const SizedBox(height: 20),
            FilledButton(onPressed: busy ? null : publish, child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('نشر')),
          ]),
        ),
      );
}
