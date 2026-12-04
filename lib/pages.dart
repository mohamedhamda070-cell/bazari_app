import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'core.dart';
import 'feed.dart';
import 'newpost.dart';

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
  final feedKey = GlobalKey<FeedPageState>();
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
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> toggle() async {
    if (liked) {
      await db.from('page_likes').delete().eq('page_id', widget.pageId).eq('user_id', me);
    } else {
      await db.from('page_likes').insert({'page_id': widget.pageId, 'user_id': me});
    }
    load();
  }

  @override
  Widget build(BuildContext context) {
    final x = p;
    final mine = x != null && x['owner_id'] == me;
    return Scaffold(
      appBar: AppBar(title: const Text('الصفحة')),
      body: x == null
          ? const Center(child: CircularProgressIndicator(color: gold))
          : ListView(children: [
              const SizedBox(height: 14),
              Center(child: Avatar(x['avatar_url'], r: 44)),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text(x['name'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)), const SizedBox(width: 6), VerifiedBadge(x['verified'] == true, s: 20)]),
              if (x['verified'] == true) const Center(child: Text('صفحة موثّقة', style: TextStyle(color: Color(0xFF1D9BF0), fontSize: 12))),
              if ((x['about'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(x['about'], textAlign: TextAlign.center)),
              Center(child: Text('$likes إعجاب')),
              Padding(
                padding: const EdgeInsets.all(16),
                child: mine
                    ? FilledButton(
                        onPressed: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => Directionality(textDirection: TextDirection.rtl, child: NewPostPage(pageId: widget.pageId))));
                          feedKey.currentState?.reload();
                        },
                        child: const Text('منشور جديد باسم الصفحة'))
                    : (liked ? OutlinedButton(onPressed: toggle, child: const Text('إلغاء الإعجاب')) : FilledButton(onPressed: toggle, child: const Text('أعجبني بالصفحة'))),
              ),
              const Divider(),
              SizedBox(height: 700, child: FeedPage(key: feedKey, pageId: widget.pageId)),
            ]),
    );
  }
}
