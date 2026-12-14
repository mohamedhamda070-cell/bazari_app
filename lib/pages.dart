import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'core.dart';
import 'newpost.dart';
import 'chat.dart';
import 'postpage.dart';

class PagesPage extends StatefulWidget {
  const PagesPage({super.key});
  @override
  State<PagesPage> createState() => _PagesPageState();
}

class _PagesPageState extends State<PagesPage> {
  List<Map<String, dynamic>> mine = [], liked = [], suggested = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      mine = List<Map<String, dynamic>>.from(await db.from('pages').select().eq('owner_id', me));
      final l = await db.from('page_likes').select('pages(id,name,avatar_url,verified)').eq('user_id', me);
      liked = [for (final x in l) if (x['pages'] != null) Map<String, dynamic>.from(x['pages'])];
      suggested = List<Map<String, dynamic>>.from(await db.rpc('suggested_pages'));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Widget tile(Map<String, dynamic> p) => ListTile(
        leading: Avatar(p['avatar_url']),
        title: Row(children: [Flexible(child: Text(p['name'] ?? '', overflow: TextOverflow.ellipsis)), const SizedBox(width: 4), VerifiedBadge(p['verified'] == true)]),
        onTap: () async {
          await pushPage(context, PageView2(pageId: p['id']));
          load();
        },
      );

  Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold, color: gold)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الصفحات')),
        floatingActionButton: FloatingActionButton(
          backgroundColor: gold,
          onPressed: () async {
            await pushPage(context, const NewPageForm());
            load();
          },
          child: const Icon(Icons.add, color: Colors.white),
        ),
        body: ListView(children: [
          if (mine.isNotEmpty) head('صفحاتي'),
          for (final p in mine) tile(p),
          if (liked.isNotEmpty) head('صفحات أعجبتني'),
          for (final p in liked) tile(p),
          if (suggested.isNotEmpty) head('صفحات مقترحة'),
          for (final p in suggested) tile(p),
        ]),
      );
}

class NewPageForm extends StatefulWidget {
  const NewPageForm({super.key});
  @override
  State<NewPageForm> createState() => _NewPageFormState();
}

class _NewPageFormState extends State<NewPageForm> {
  final name = TextEditingController();
  final about = TextEditingController();
  XFile? img;
  bool busy = false;
  Future<void> save() async {
    if (name.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      String? av;
      if (img != null) av = await uploadImage(img!, 'pages');
      await db.from('pages').insert({'owner_id': me, 'name': name.text.trim(), 'about': about.text.trim(), 'avatar_url': av});
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) toast(context, 'تعذر إنشاء الصفحة');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('صفحة جديدة')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: GestureDetector(
              onTap: () async {
                final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 80);
                if (f != null) setState(() => img = f);
              },
              child: img == null ? const Avatar(null, r: 42) : FutureBuilder(future: img!.readAsBytes(), builder: (c, s) => CircleAvatar(radius: 42, backgroundImage: s.hasData ? MemoryImage(s.data!) : null)),
            ),
          ),
          const SizedBox(height: 14),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الصفحة')),
          const SizedBox(height: 10),
          TextField(controller: about, maxLines: 3, decoration: const InputDecoration(labelText: 'نبذة عن الصفحة / أعمالك')),
          const SizedBox(height: 20),
          FilledButton(onPressed: busy ? null : save, child: const Text('إنشاء الصفحة')),
        ]),
      );
}

class PageView2 extends StatefulWidget {
  final String pageId;
  const PageView2({super.key, required this.pageId});
  @override
  State<PageView2> createState() => _PageView2State();
}

class _PageView2State extends State<PageView2> {
  Map<String, dynamic>? p;
  int likes = 0;
  bool liked = false;
  bool busy = false;
  int tab = 0;
  List<Map<String, dynamic>> posts = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      p = await db.from('pages').select().eq('id', widget.pageId).single();
      likes = await db.from('page_likes').count(CountOption.exact).eq('page_id', widget.pageId);
      final l = await db.from('page_likes').select('page_id').eq('page_id', widget.pageId).eq('user_id', me);
      liked = l.isNotEmpty;
      posts = List<Map<String, dynamic>>.from(await db
          .from('posts')
          .select()
          .eq('page_id', widget.pageId)
          .order('created_at', ascending: false)
          .limit(60));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> toggle() async {
    try {
      if (liked) {
        await db.from('page_likes').delete().eq('page_id', widget.pageId).eq('user_id', me);
      } else {
        await db.from('page_likes').insert({'page_id': widget.pageId, 'user_id': me});
      }
    } catch (_) {
      if (mounted) toast(context, 'تعذر تحديث المتابعة');
    }
    load();
  }

  Future<void> pickCover() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 80);
      if (f == null) return;
      if (mounted) setState(() => busy = true);
      final u = await uploadImage(f, 'covers');
      await db.from('pages').update({'cover_url': u}).eq('id', widget.pageId);
      if (mounted) toast(context, 'تم تحديث الغلاف ✓');
    } catch (_) {
      if (mounted) toast(context, 'تعذر تحديث الغلاف');
    }
    if (mounted) setState(() => busy = false);
    load();
  }

  bool _isVideo(String u) =>
      RegExp(r'\.(mp4|mov|m4v|webm)(\?|$)', caseSensitive: false).hasMatch(u);

  List<String> _imgs(Map<String, dynamic> post) {
    final raw = post['images'];
    if (raw is List) return [for (final e in raw) e.toString()];
    return const [];
  }

  List<Map<String, dynamic>> get _shown {
    if (tab == 1) return posts.where((x) => _imgs(x).any((u) => !_isVideo(u))).toList();
    if (tab == 2) return posts.where((x) => _imgs(x).any(_isVideo)).toList();
    return posts;
  }

  @override
  Widget build(BuildContext context) {
    final x = p;
    final owner = x != null && x['owner_id'] == me;
    return Scaffold(
      appBar: AppBar(title: Text((x?['name'] ?? 'الصفحة').toString(), overflow: TextOverflow.ellipsis)),
      floatingActionButton: owner
          ? FloatingActionButton.extended(
              backgroundColor: gold,
              onPressed: () async {
                await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => Directionality(
                            textDirection: TextDirection.rtl, child: NewPostPage(pageId: widget.pageId))));
                load();
              },
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('منشور جديد', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            )
          : null,
      body: x == null
          ? const Center(child: CircularProgressIndicator(color: gold))
          : CustomScrollView(slivers: [
              SliverToBoxAdapter(child: _header(x, owner)),
              SliverToBoxAdapter(child: _tabs()),
              if (_shown.isEmpty)
                SliverToBoxAdapter(child: _empty())
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (c, i) => _postCard(_shown[i], x),
                    childCount: _shown.length,
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 96)),
            ]),
    );
  }

  Widget _header(Map<String, dynamic> x, bool owner) {
    final cover = (x['cover_url'] ?? '').toString();
    final name = (x['name'] ?? '').toString();
    final about = (x['about'] ?? '').toString();
    return Column(children: [
      GestureDetector(
        onTap: owner && !busy ? pickCover : null,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
          Container(
            height: 150,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [ivory2, ivory], begin: Alignment.topLeft, end: Alignment.bottomRight),
              image: cover.isEmpty ? null : DecorationImage(image: NetworkImage(cover), fit: BoxFit.cover),
            ),
            child: cover.isEmpty ? CustomPaint(painter: const _CoverPattern()) : null,
          ),
          if (owner)
            Positioned(
              top: 8,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(20)),
                child: const Row(children: [
                  Icon(Icons.photo_camera, size: 13, color: Colors.white),
                  SizedBox(width: 4),
                  Text('غيّر الغلاف', style: TextStyle(color: Colors.white, fontSize: 10.5)),
                ]),
              ),
            ),
          Positioned(bottom: -36, child: _logo(x, name)),
        ]),
      ),
      const SizedBox(height: 44),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: ink))),
        const SizedBox(width: 6),
        VerifiedBadge(x['verified'] == true, s: 20),
      ]),
      const SizedBox(height: 4),
      Text('$likes متابع · ${posts.length} منشور', style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
      if (about.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: Text(about, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, height: 1.5, color: ink)),
        ),
      if (!owner)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Row(children: [
            Expanded(
              child: SizedBox(
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: gold,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: () => pushPage(context, ChatPage(otherId: x['owner_id'])),
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text('مراسلة', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 46,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: gold,
                      side: const BorderSide(color: gold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: toggle,
                  child: Text(liked ? 'متابع' : 'متابعة', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ]),
        ),
    ]);
  }

  Widget _logo(Map<String, dynamic> x, String name) => SizedBox(
        width: 96,
        height: 96,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 92,
            height: 92,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [goldLight, gold, goldLight], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: Container(
              decoration: const BoxDecoration(shape: BoxShape.circle, color: ivory),
              child: ClipOval(
                child: (x['avatar_url'] ?? '').toString().isEmpty
                    ? Center(
                        child: Text(name.isEmpty ? '؟' : name.substring(0, 1),
                            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: gold)))
                    : Image.network(x['avatar_url'], width: 86, height: 86, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(Icons.storefront, color: gold)),
              ),
            ),
          ),
          if (x['verified'] == true)
            Positioned(
              bottom: 0,
              left: 0,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(color: ivory, shape: BoxShape.circle),
                child: const Icon(Icons.verified, color: Color(0xFF1D9BF0), size: 20),
              ),
            ),
        ]),
      );

  Widget _tabs() => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x22000000)))),
        child: Row(children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => tab = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: tab == i ? gold : Colors.transparent, width: 2))),
                  child: Text(
                    ['الكل', 'الصور', 'ريلز'][i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontWeight: tab == i ? FontWeight.bold : FontWeight.normal,
                        color: tab == i ? gold : Colors.black54),
                  ),
                ),
              ),
            ),
        ]),
      );

  Widget _empty() => Padding(
        padding: const EdgeInsets.fromLTRB(28, 44, 28, 20),
        child: Column(children: [
          Icon(tab == 2 ? Icons.videocam_off_outlined : Icons.photo_library_outlined, size: 46, color: goldLight),
          const SizedBox(height: 10),
          Text(tab == 2 ? 'لسه مفيش ريلز للصفحة دي' : (tab == 1 ? 'لسه مفيش صور' : 'لسه مفيش منشورات'),
              style: const TextStyle(fontWeight: FontWeight.bold, color: ink)),
          const SizedBox(height: 6),
          const Text('أول ما الصفحة تنزل منشورات هتظهر هنا.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Colors.black54)),
        ]),
      );

  Widget _postCard(Map<String, dynamic> post, Map<String, dynamic> page) {
    final imgs = _imgs(post).where((u) => !_isVideo(u)).toList();
    final title = (post['title'] ?? '').toString();
    final price = post['price'];
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: InkWell(
        onTap: () => pushPage(context, PostPage(postId: post['id'])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (imgs.isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Image.network(imgs.first, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(color: ivory2, alignment: Alignment.center, child: const Icon(Icons.image, color: gold))),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title.isEmpty ? 'عرض' : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: ink)),
              const SizedBox(height: 6),
              Row(children: [
                if (price != null)
                  Text('$price ج.م', style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16)),
                const Spacer(),
                SizedBox(
                  height: 34,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    onPressed: () => pushPage(context, ChatPage(otherId: page['owner_id'])),
                    child: const Text('اطلب', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Ivory cover with gold arcs on both sides, like the merchant page mockup.
class _CoverPattern extends CustomPainter {
  const _CoverPattern();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = goldLight.withOpacity(.55);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(0, size.height / 2), 44.0 + i * 26, p);
      canvas.drawCircle(Offset(size.width, size.height / 2), 44.0 + i * 26, p);
    }
    final q = Paint()
      ..color = goldLight.withOpacity(.16)
      ..strokeWidth = 1;
    for (double x = -size.height; x < size.width; x += 26) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), q);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
