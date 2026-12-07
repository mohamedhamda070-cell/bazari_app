import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'core.dart';

/// Text used when a post is shared outside the app (no web links yet).
String postShareText(Map post) {
  final b = StringBuffer();
  final t = (post['title'] ?? '').toString().trim();
  final d = (post['details'] ?? '').toString().trim();
  final price = post['price'];
  b.writeln('شوف المنشور ده على بازاري:');
  if (t.isNotEmpty) b.writeln(t);
  if (price != null) b.writeln('السعر: $price ج.م');
  if (d.isNotEmpty) b.writeln(d.length > 120 ? d.substring(0, 120) : d);
  return b.toString().trim();
}

String postLink(Map post) => 'bazari://post/${post['id']}';

/// Turns public media URLs back into storage object paths.
List<String> mediaPathsFrom(List urls) {
  const marker = '/storage/v1/object/public/media/';
  final out = <String>[];
  for (final u in urls) {
    final s = u.toString();
    final i = s.indexOf(marker);
    if (i >= 0) out.add(Uri.decodeComponent(s.substring(i + marker.length)));
  }
  return out;
}

Future<void> deletePostRow(BuildContext c, Map post, {VoidCallback? onDeleted}) async {
  final ok = await confirm(c, 'هيتشال المنشور وكل تعليقاته وصوره. مش هينفع ترجع فيه تاني.', ok: 'حذف');
  if (!ok) return;
  try {
    await db.from('posts').delete().eq('id', post['id']);
    final paths = mediaPathsFrom(List.from(post['images'] ?? []));
    if (paths.isNotEmpty) {
      try {
        await db.storage.from('media').remove(paths);
      } catch (_) {}
    }
    if (c.mounted) toast(c, 'تم حذف المنشور');
    onDeleted?.call();
  } catch (e) {
    if (c.mounted) toast(c, 'تعذر حذف المنشور: $e');
  }
}

class PostOwnerMenu extends StatelessWidget {
  final Map post;
  final VoidCallback? onChanged;
  final VoidCallback? onDeleted;
  const PostOwnerMenu({super.key, required this.post, this.onChanged, this.onDeleted});

  Future<void> _run(BuildContext c, String v) async {
    switch (v) {
      case 'edit':
        final r = await Navigator.push<bool>(c, MaterialPageRoute(builder: (_) => EditPhotosPage(post: post)));
        if (r == true) onChanged?.call();
        break;
      case 'share':
        await showShareSheet(c, post);
        break;
      case 'delete':
        await deletePostRow(c, post, onDeleted: onDeleted ?? onChanged);
        break;
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert),
        onSelected: (v) => _run(context, v),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.photo_library, color: gold), title: Text('تعديل صور المنشور'))),
          PopupMenuItem(value: 'share', child: ListTile(leading: Icon(Icons.ios_share, color: gold), title: Text('مشاركة المنشور'))),
          PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('حذف المنشور', style: TextStyle(color: Colors.red)))),
        ],
      );
}

Future<void> showShareSheet(BuildContext c, Map post) async {
  final choice = await showModalBottomSheet<String>(
    context: c,
    isScrollControlled: true,
    backgroundColor: ivory,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 10, bottom: 8), decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(2))),
          const Padding(
              padding: EdgeInsets.fromLTRB(18, 2, 18, 8),
              child: Align(alignment: Alignment.centerRight, child: Text('مشاركة المنشور', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)))),
          ListTile(leading: const Icon(Icons.repeat, color: gold), title: const Text('إعادة نشر على صفحتي'), subtitle: const Text('المنشور يظهر لأصحابك باسمك'), onTap: () => Navigator.pop(ctx, 'repost')),
          ListTile(leading: const Icon(Icons.chat_bubble_outline, color: gold), title: const Text('إرسال في رسالة'), subtitle: const Text('ابعت المنشور لحد في الشات'), onTap: () => Navigator.pop(ctx, 'chat')),
          ListTile(leading: const Icon(Icons.link, color: gold), title: const Text('نسخ رابط المنشور'), subtitle: const Text('الصق اللينك في أي مكان'), onTap: () => Navigator.pop(ctx, 'link')),
          ListTile(leading: const Icon(Icons.ios_share, color: gold), title: const Text('مشاركة خارجية'), subtitle: const Text('واتساب أو نسخ النص'), onTap: () => Navigator.pop(ctx, 'outside')),
          const SizedBox(height: 8),
        ]),
      ),
    ),
  );
  if (choice == null || !c.mounted) return;
  final text = postShareText(post);
  try {
    if (choice == 'repost') {
      await db.rpc('repost', params: {'p_post': post['id']});
      if (c.mounted) toast(c, 'تمت إعادة النشر على صفحتك');
    } else if (choice == 'link') {
      await Clipboard.setData(ClipboardData(text: postLink(post)));
      if (c.mounted) toast(c, 'تم نسخ رابط المنشور');
    } else if (choice == 'outside') {
      await _outside(c, text);
    } else if (choice == 'chat') {
      await _sendInChat(c, text);
    }
  } catch (e) {
    if (c.mounted) toast(c, 'تعذر المشاركة: $e');
  }
}

Future<void> _outside(BuildContext c, String text) async {
  final mode = await showModalBottomSheet<String>(
    context: c,
    backgroundColor: ivory,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.chat, color: gold), title: const Text('واتساب'), onTap: () => Navigator.pop(ctx, 'wa')),
          ListTile(leading: const Icon(Icons.copy, color: gold), title: const Text('نسخ النص'), onTap: () => Navigator.pop(ctx, 'copy')),
        ]),
      ),
    ),
  );
  if (mode == null || !c.mounted) return;
  if (mode == 'copy') {
    await Clipboard.setData(ClipboardData(text: text));
    if (c.mounted) toast(c, 'تم نسخ نص المنشور');
    return;
  }
  final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && c.mounted) toast(c, 'مش لاقي واتساب على الموبايل');
  } catch (_) {
    if (c.mounted) toast(c, 'مش لاقي واتساب على الموبايل');
  }
}

Future<List<Map<String, dynamic>>> _chatCandidates() async {
  final ids = <String>{};
  try {
    final f = await db.from('follows').select('following_id').eq('follower_id', me).limit(200);
    for (final r in f) {
      ids.add(r['following_id'] as String);
    }
  } catch (_) {}
  try {
    final m = await db.from('messages').select('sender_id,receiver_id').or('sender_id.eq.$me,receiver_id.eq.$me').order('created_at', ascending: false).limit(200);
    for (final r in m) {
      final a = r['sender_id'] as String;
      final b = r['receiver_id'] as String;
      ids.add(a == me ? b : a);
    }
  } catch (_) {}
  ids.remove(me);
  if (ids.isEmpty) return [];
  final ps = await db.from('profiles').select('id,name,avatar_url,verified').inFilter('id', ids.toList());
  return List<Map<String, dynamic>>.from(ps);
}

Future<void> _sendInChat(BuildContext c, String text) async {
  List<Map<String, dynamic>> people = [];
  try {
    people = await _chatCandidates();
  } catch (e) {
    if (c.mounted) toast(c, 'تعذر تحميل قائمة الأشخاص: $e');
    return;
  }
  if (!c.mounted) return;
  if (people.isEmpty) {
    toast(c, 'مفيش حد في قايمة الرسايل. ابدأ محادثة الأول من صفحة أي حساب.');
    return;
  }
  final who = await showModalBottomSheet<Map<String, dynamic>>(
    context: c,
    isScrollControlled: true,
    backgroundColor: ivory,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 6),
              child: Align(alignment: Alignment.centerRight, child: Text('ابعت المنشور لمين؟', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)))),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.5),
            child: ListView(shrinkWrap: true, children: [
              for (final p in people)
                ListTile(
                  leading: Avatar(p['avatar_url'], r: 18),
                  title: Text(p['name'] ?? ''),
                  onTap: () => Navigator.pop(ctx, p),
                ),
            ]),
          ),
        ]),
      ),
    ),
  );
  if (who == null || !c.mounted) return;
  try {
    await db.rpc('send_message', params: {'p_to': who['id'], 'p_body': text, 'p_image': null});
    if (c.mounted) toast(c, 'تم إرسال المنشور إلى ${who['name'] ?? ''}');
  } catch (e) {
    if (c.mounted) toast(c, 'تعذر الإرسال: $e');
  }
}

class EditPhotosPage extends StatefulWidget {
  final Map post;
  const EditPhotosPage({super.key, required this.post});
  @override
  State<EditPhotosPage> createState() => _EditPhotosPageState();
}

class _EditPhotosPageState extends State<EditPhotosPage> {
  late List<String> urls = List<String>.from(widget.post['images'] ?? []);
  final List<String> removed = [];
  final List<String> added = [];
  bool busy = false;

  void say(String m) {
    if (mounted) toast(context, m);
  }

  Future<void> addPhoto() async {
    if (urls.length >= 7) {
      say('أقصى عدد صور 7');
      return;
    }
    XFile? f;
    try {
      f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    } catch (_) {
      try {
        f = await ImagePicker().pickImage(source: ImageSource.gallery);
      } catch (e) {
        say('تعذر فتح صور الموبايل: $e');
        return;
      }
    }
    if (f == null) return;
    final bytes = await tryBytes(f);
    if (bytes == null || bytes.isEmpty) {
      say('مش عارف أقرأ الصورة، جرب صورة تانية');
      return;
    }
    setState(() => busy = true);
    try {
      final u = await uploadBytes(bytes, f.name, 'posts');
      setState(() {
        urls = [...urls, u];
        added.add(u);
      });
    } catch (e) {
      say('فشل رفع الصورة: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  void drop(String u) {
    setState(() {
      urls = urls.where((x) => x != u).toList();
      if (added.remove(u) == false) removed.add(u);
    });
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      await db.from('posts').update({'images': urls}).eq('id', widget.post['id']);
    } catch (e) {
      say('تعذر حفظ التعديلات: $e');
      if (mounted) setState(() => busy = false);
      return;
    }
    final paths = mediaPathsFrom(removed);
    if (paths.isNotEmpty) {
      try {
        await db.storage.from('media').remove(paths);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, urls.isEmpty ? 'تم حفظ التعديلات، المنشور بقى من غير صور' : 'تم حفظ التعديلات');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('تعديل صور المنشور')),
          body: ListView(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Text('الصور: ${urls.length} من 7', style: const TextStyle(color: Colors.black54)),
            ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.25,
              children: [
                for (final u in urls)
                  Stack(children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(u, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(color: ivory2, alignment: Alignment.center, child: const Text('الصورة مش ظاهرة'))),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: GestureDetector(
                        onTap: () => drop(u),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                          child: const Icon(Icons.close, color: Colors.white, size: 16),
                        ),
                      ),
                    ),
                  ]),
                if (urls.length < 7)
                  GestureDetector(
                    onTap: busy ? null : addPhoto,
                    child: Container(
                      decoration: BoxDecoration(border: Border.all(color: goldLight, width: 2), borderRadius: BorderRadius.circular(12)),
                      child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.add_a_photo, color: gold),
                        SizedBox(height: 4),
                        Text('أضف صورة', style: TextStyle(color: gold, fontSize: 12)),
                      ]),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                urls.isEmpty ? 'لو شلت كل الصور، المنشور هيفضل موجود كنص من غير صور.' : 'اضغط ✕ على الصورة اللي عايز تشيلها. التغيير بيتم لما تضغط حفظ.',
                style: const TextStyle(color: Colors.black54, height: 1.6),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: busy ? null : save,
                child: busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('حفظ التعديلات'),
              ),
            ),
          ]),
        ),
      );
}
