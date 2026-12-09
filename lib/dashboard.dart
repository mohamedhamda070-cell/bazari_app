import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core.dart';
import 'posttools.dart';
import 'chat.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});
  @override
  Widget build(BuildContext context) {
    final owner = myRole == 'owner';
    return DefaultTabController(
      length: owner ? 8 : 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('لوحة التحكم'),
          bottom: TabBar(isScrollable: true, labelColor: gold, indicatorColor: gold, tabs: [
            const Tab(text: 'التوثيق'),
            const Tab(text: 'طلبات التوثيق'),
            const Tab(text: 'الإشعارات'),
            const Tab(text: 'البانرات'),
            if (owner) ...[const Tab(text: 'البلاغات'), const Tab(text: 'الإعلانات'), const Tab(text: 'الصفحات'), const Tab(text: 'الدعم')],
          ]),
        ),
        body: TabBarView(children: [
          const UsersTab(),
          const VerifyReqTab(),
          const BroadcastTab(),
          const BannersTab(),
          if (owner) ...[const ReportsTab(), const AdsTab(), const PagesTab(), const SupportInbox()],
        ]),
      ),
    );
  }
}

class UsersTab extends StatefulWidget {
  const UsersTab({super.key});
  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> {
  List<Map<String, dynamic>> rows = [];
  final q = TextEditingController();
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      rows = List<Map<String, dynamic>>.from(await db.rpc('admin_users', params: {'p_q': q.text.trim()}));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> act(Future<dynamic> f) async {
    try {
      await f;
      await load();
    } catch (e) {
      if (mounted) toast(context, 'تعذر التنفيذ');
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(padding: const EdgeInsets.all(10), child: TextField(controller: q, onSubmitted: (_) => load(), decoration: InputDecoration(hintText: 'بحث بالاسم أو رقم الحساب', prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(icon: const Icon(Icons.arrow_back), onPressed: load)))),
        Expanded(
          child: ListView(children: [
            for (final u in rows)
              ExpansionTile(
                leading: Avatar(u['avatar_url']),
                title: Row(children: [Flexible(child: Text(u['name'] ?? '')), const SizedBox(width: 4), VerifiedBadge(u['verified'] == true)]),
                subtitle: Text('ID: ${u['special_id'] ?? u['public_id']}${u['banned'] == true ? '  (محظور)' : ''}'),
                children: [
                  SwitchListTile(title: const Text('توثيق الحساب'), value: u['verified'] == true, activeColor: gold, onChanged: (v) => act(db.rpc('admin_set_verified', params: {'p_user': u['id'], 'p_value': v}))),
                  SwitchListTile(title: const Text('إيقاف الحساب'), value: u['banned'] == true, activeColor: Colors.red, onChanged: (v) => act(db.rpc('admin_set_banned', params: {'p_user': u['id'], 'p_value': v}))),
                  ListTile(
                    title: const Text('إرسال رقم مميز'),
                    trailing: const Icon(Icons.edit),
                    onTap: () async {
                      final c = TextEditingController(text: u['special_id'] ?? '');
                      final ok = await showDialog<bool>(context: context, builder: (_) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(title: const Text('رقم مميز'), content: TextField(controller: c), actions: [TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ'))])));
                      if (ok == true) act(db.rpc('admin_set_special_id', params: {'p_user': u['id'], 'p_special': c.text}));
                    },
                  ),
                  if (myRole == 'owner' && u['role'] != 'owner')
                    ListTile(
                      leading: const Icon(Icons.delete_forever, color: Colors.red),
                      title: const Text('حذف الحساب نهائياً', style: TextStyle(color: Colors.red)),
                      onTap: () async {
                        final c = TextEditingController();
                        final ok = await showDialog<bool>(
                            context: context,
                            builder: (_) => Directionality(
                                textDirection: TextDirection.rtl,
                                child: AlertDialog(
                                  title: Text('حذف حساب ${u['name']}'),
                                  content: Column(mainAxisSize: MainAxisSize.min, children: [const Text('سيُحذف الحساب وكل بياناته نهائياً. للتأكيد اكتب DELETE'), TextField(controller: c, textDirection: TextDirection.ltr)]),
                                  actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف', style: TextStyle(color: Colors.red)))],
                                )));
                        if (ok == true) act(db.rpc('owner_delete_user', params: {'p_user': u['id'], 'p_confirm': c.text.trim()}));
                      },
                    ),
                ],
              ),
          ]),
        ),
      ]);
}

class VerifyReqTab extends StatefulWidget {
  const VerifyReqTab({super.key});
  @override
  State<VerifyReqTab> createState() => _VerifyReqTabState();
}

class _VerifyReqTabState extends State<VerifyReqTab> {
  List<Map<String, dynamic>> rows = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      rows = List<Map<String, dynamic>>.from(await db.from('verification_requests').select('*, profiles(name,avatar_url,public_id)').eq('status', 'pending').order('created_at'));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
        if (rows.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('لا توجد طلبات'))),
        for (final r in rows)
          Card(
            margin: const EdgeInsets.all(10),
            child: Column(children: [
              ListTile(leading: Avatar(r['profiles']?['avatar_url']), title: Text(r['profiles']?['name'] ?? ''), subtitle: Text('ID: ${r['profiles']?['public_id']}')),
              if (r['doc_url'] != null) Image.network(r['doc_url'], height: 200),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                TextButton(onPressed: () async { await db.rpc('admin_decide_verification', params: {'p_req': r['id'], 'p_approve': true}); load(); }, child: const Text('قبول وتوثيق', style: TextStyle(color: Colors.green))),
                TextButton(onPressed: () async { await db.rpc('admin_decide_verification', params: {'p_req': r['id'], 'p_approve': false}); load(); }, child: const Text('رفض', style: TextStyle(color: Colors.red))),
              ]),
            ]),
          ),
      ]);
}

class BroadcastTab extends StatefulWidget {
  const BroadcastTab({super.key});
  @override
  State<BroadcastTab> createState() => _BroadcastTabState();
}

class _BroadcastTabState extends State<BroadcastTab> {
  final title = TextEditingController();
  final body = TextEditingController();
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('يظهر الإشعار لكل المستخدمين فوراً بدون تحديث التطبيق'),
        const SizedBox(height: 10),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'العنوان')),
        const SizedBox(height: 10),
        TextField(controller: body, maxLines: 3, decoration: const InputDecoration(labelText: 'النص')),
        const SizedBox(height: 14),
        FilledButton(
            onPressed: () async {
              if (title.text.trim().isEmpty) return;
              try {
                await db.rpc('admin_broadcast', params: {'p_title': title.text.trim(), 'p_body': body.text.trim(), 'p_image': null});
                title.clear();
                body.clear();
                if (mounted) toast(context, 'تم إرسال الإشعار للجميع');
              } catch (_) {
                if (mounted) toast(context, 'تعذر الإرسال');
              }
            },
            child: const Text('إرسال للجميع')),
      ]);
}

class BannersTab extends StatefulWidget {
  const BannersTab({super.key});
  @override
  State<BannersTab> createState() => _BannersTabState();
}

class _BannersTabState extends State<BannersTab> {
  List<Map<String, dynamic>> rows = [];
  List<Map<String, dynamic>> posts = [];
  bool busy = false;
  int done = 0;
  int total = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  void say(String m) {
    if (mounted) toast(context, m);
  }

  Future<void> load() async {
    try {
      final r = List<Map<String, dynamic>>.from(await db.from('banners').select().order('sort'));
      rows = r;
    } catch (e) {
      say('تعذر تحميل البانرات: $e');
    }
    if (mounted) setState(() {});
  }

  Future<void> loadPosts() async {
    if (posts.isNotEmpty) return;
    try {
      posts = List<Map<String, dynamic>>.from(
          await db.from('posts').select('id,title').order('created_at', ascending: false).limit(60));
    } catch (e) {
      posts = [];
      say('تعذر تحميل المنشورات: $e');
    }
  }

  /// Picks several images at once and uploads them one after another.
  Future<void> addMany() async {
    List<XFile> files = [];
    try {
      files = await ImagePicker().pickMultiImage(maxWidth: 1280, imageQuality: 80);
    } catch (_) {
      try {
        files = await ImagePicker().pickMultiImage();
      } catch (e) {
        say('تعذر فتح صور الموبايل: $e');
        return;
      }
    }
    if (files.isEmpty) return;
    if (mounted) {
      setState(() {
        busy = true;
        total = files.length;
        done = 0;
      });
    }
    var ok = 0;
    var sort = rows.length;
    for (final f in files) {
      try {
        final bytes = await tryBytes(f);
        if (bytes == null || bytes.isEmpty) {
          say('صورة مش مقروءة، اتخطت: ${f.name}');
        } else if (bytes.length > 10 * 1024 * 1024) {
          say('صورة أكبر من 10 ميجا، اتخطت: ${f.name}');
        } else {
          final u = await uploadBytes(bytes, f.name, 'banners');
          await db.from('banners').insert({'image_url': u, 'post_id': null, 'sort': sort, 'active': true});
          sort++;
          ok++;
        }
      } catch (e) {
        say('فشل رفع صورة: $e');
      }
      if (mounted) setState(() => done++);
    }
    if (mounted) setState(() => busy = false);
    say(ok == 0 ? 'مفيش صورة اترفعت' : 'تم رفع $ok من ${files.length} صورة ✓');
    load();
  }

  /// Rewrites sort = 0..n-1 so ordering stays stable after a move.
  Future<void> move(int i, int dir) async {
    final j = i + dir;
    if (j < 0 || j >= rows.length) return;
    final list = [...rows];
    final item = list.removeAt(i);
    list.insert(j, item);
    setState(() => rows = list);
    try {
      for (var k = 0; k < list.length; k++) {
        await db.from('banners').update({'sort': k}).eq('id', list[k]['id']);
      }
    } catch (e) {
      say('تعذر ترتيب البانرات: $e');
    }
    load();
  }

  Future<void> toggle(Map<String, dynamic> b, bool v) async {
    try {
      await db.from('banners').update({'active': v}).eq('id', b['id']);
    } catch (e) {
      say('تعذر تغيير حالة البانر: $e');
    }
    load();
  }

  Future<void> remove(Map<String, dynamic> b) async {
    if (!await confirm(context, 'هيتشال البانر من الرئيسية نهائيًا. متأكد؟', ok: 'حذف')) return;
    try {
      await db.from('banners').delete().eq('id', b['id']);
      final paths = mediaPathsFrom([b['image_url']]);
      if (paths.isNotEmpty) {
        try {
          await db.storage.from('media').remove(paths);
        } catch (_) {}
      }
      say('تم حذف البانر');
    } catch (e) {
      say('تعذر حذف البانر: $e');
    }
    load();
  }

  /// Title, subtitle and visibility, the way the altloo dashboard does it.
  Future<void> edit(Map<String, dynamic> b) async {
    final res = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ivory,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => BannerEditSheet(banner: b),
    );
    if (res == null) return;
    try {
      await db.from('banners').update(res).eq('id', b['id']);
      say('تم الحفظ ✓');
    } catch (e) {
      say('تعذر الحفظ: $e');
    }
    load();
  }

  Future<void> linkPost(Map<String, dynamic> b) async {
    await loadPosts();
    if (!mounted) return;
    final pick = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ivory,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => BannerPickSheet(posts: posts, current: b['post_id']),
    );
    if (pick == null) return;
    try {
      await db.from('banners').update({'post_id': pick.isEmpty ? null : pick}).eq('id', b['id']);
      say('تم الحفظ ✓');
    } catch (e) {
      say('تعذر ربط المنشور: $e');
    }
    load();
  }

  String linkLabel(Map<String, dynamic> b) {
    final pid = b['post_id'];
    if (pid == null) return 'بدون منشور (صورة فقط)';
    for (final p in posts) {
      if (p['id'] == pid) return 'يفتح: ${p['title'] ?? ''}';
    }
    return 'يفتح منشور';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: gold,
          onPressed: busy ? null : addMany,
          icon: busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.add, color: Colors.white),
          label: Text(busy ? '$done / $total' : 'بانر جديد', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
        body: rows.isEmpty && !busy
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.photo_size_select_actual_outlined, size: 64, color: goldLight),
                    SizedBox(height: 12),
                    Text('مفيش بانرات لسه', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: ink)),
                    SizedBox(height: 8),
                    Text('اضغط زر «بانر جديد» واختار كذا صورة مرة واحدة. هتظهر في الرئيسية على طول.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, height: 1.6)),
                  ]),
                ),
              )
            : ListView(children: [
                if (busy)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(children: [
                      LinearProgressIndicator(value: total == 0 ? null : done / total, color: gold, backgroundColor: goldLight.withOpacity(.4)),
                      const SizedBox(height: 6),
                      Text('بيترفع $done من $total', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Row(children: [
                    Text('${rows.length} بانر', style: const TextStyle(fontWeight: FontWeight.bold, color: ink)),
                    const SizedBox(width: 6),
                    Text('· الظاهر منها ${rows.where((r) => r['active'] == true).length}',
                        style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  ]),
                ),
                for (var i = 0; i < rows.length; i++) _card(rows[i], i),
                const SizedBox(height: 90),
              ]),
      );

  Widget _card(Map<String, dynamic> b, int i) {
    final on = b['active'] == true;
    final title = (b['title'] ?? '').toString().trim();
    final sub = (b['subtitle'] ?? '').toString().trim();
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 6, 4),
        child: Column(children: [
          Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 64,
                height: 44,
                child: Image.network(b['image_url'], fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(color: ivory2, alignment: Alignment.center, child: const Icon(Icons.broken_image, size: 18, color: gold))),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title.isEmpty ? 'بانر ${i + 1}' : title,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: ink)),
                if (sub.isNotEmpty)
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.black54)),
                const SizedBox(height: 2),
                Text(on ? 'ظاهر' : 'مخفي',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: on ? const Color(0xFF2E7D32) : const Color(0xFFC62828))),
              ]),
            ),
            IconButton(tooltip: 'حذف', icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red), onPressed: busy ? null : () => remove(b)),
          ]),
          const Divider(height: 10),
          Row(children: [
            IconButton(tooltip: 'تعديل', icon: const Icon(Icons.edit_outlined, size: 19, color: gold), onPressed: busy ? null : () => edit(b)),
            IconButton(tooltip: 'اربط بمنشور', icon: const Icon(Icons.link, size: 19, color: gold), onPressed: busy ? null : () => linkPost(b)),
            IconButton(tooltip: 'لأعلى', icon: Icon(Icons.arrow_upward, size: 19, color: i == 0 ? Colors.black26 : ink), onPressed: (busy || i == 0) ? null : () => move(i, -1)),
            IconButton(tooltip: 'لأسفل', icon: Icon(Icons.arrow_downward, size: 19, color: i == rows.length - 1 ? Colors.black26 : ink), onPressed: (busy || i == rows.length - 1) ? null : () => move(i, 1)),
            const Spacer(),
            Switch(value: on, activeColor: gold, onChanged: busy ? null : (v) => toggle(b, v)),
          ]),
        ]),
      ),
    );
  }
}

/// Bottom sheet: title, subtitle and the "ظاهر للناس" switch.
class BannerEditSheet extends StatefulWidget {
  final Map<String, dynamic> banner;
  const BannerEditSheet({super.key, required this.banner});
  @override
  State<BannerEditSheet> createState() => _BannerEditSheetState();
}

class _BannerEditSheetState extends State<BannerEditSheet> {
  late final TextEditingController t = TextEditingController(text: (widget.banner['title'] ?? '').toString());
  late final TextEditingController s = TextEditingController(text: (widget.banner['subtitle'] ?? '').toString());
  late bool on = widget.banner['active'] == true;

  @override
  void dispose() {
    t.dispose();
    s.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(
                  child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(top: 10, bottom: 10),
                      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(2))),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 0, 18, 8),
                  child: Text('تعديل البانر', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: ink)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      height: 110,
                      width: double.infinity,
                      child: Image.network(widget.banner['image_url'], fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(color: ivory2, alignment: Alignment.center, child: const Icon(Icons.broken_image, color: gold))),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: TextField(
                    controller: t,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(labelText: 'العنوان (اختياري)', hintText: 'مثال: عرض آخر الأسبوع', border: OutlineInputBorder()),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: TextField(
                    controller: s,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(labelText: 'سطر تحت العنوان (اختياري)', hintText: 'مثال: خصم 20% لحد الجمعة', border: OutlineInputBorder()),
                  ),
                ),
                SwitchListTile(
                  title: const Text('ظاهر للناس', style: TextStyle(fontSize: 14)),
                  subtitle: const Text('لما تقفله، البانر يتشال من الرئيسية', style: TextStyle(fontSize: 11.5)),
                  value: on,
                  activeColor: gold,
                  onChanged: (v) => setState(() => on = v),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.white),
                      onPressed: () {
                        final tt = t.text.trim();
                        final ss = s.text.trim();
                        Navigator.pop(context, {'title': tt.isEmpty ? null : tt, 'subtitle': ss.isEmpty ? null : ss, 'active': on});
                      },
                      child: const Text('حفظ', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

class BannerPickSheet extends StatelessWidget {
  final List<Map<String, dynamic>> posts;
  final String? current;
  const BannerPickSheet({super.key, required this.posts, this.current});

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(2))),
            const Padding(
                padding: EdgeInsets.fromLTRB(18, 2, 18, 6),
                child: Align(
                    alignment: Alignment.centerRight,
                    child: Text('البانر يفتح على إيه؟',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: ink)))),
            ListTile(
                leading: const Icon(Icons.image, color: gold),
                title: const Text('بدون منشور (صورة فقط)'),
                subtitle: const Text('يظهر في الرئيسية، ومش بيفتح حاجة'),
                trailing: current == null ? const Icon(Icons.check, color: gold) : null,
                onTap: () => Navigator.pop(context, '')),
            const Divider(height: 1),
            if (posts.isEmpty)
              const Padding(
                  padding: EdgeInsets.fromLTRB(18, 18, 18, 28),
                  child: Text(
                      'مفيش منشورات عندك لسه، فمفيش منشور تختاره. اضغط "بدون منشور (صورة فقط)" فوق، أو انشر منشور الأول وبعدين اعمل بانر يفتح عليه.',
                      style: TextStyle(color: Colors.black54, height: 1.6)))
            else ...[
              const Padding(
                  padding: EdgeInsets.fromLTRB(18, 12, 18, 2),
                  child: Align(
                      alignment: Alignment.centerRight,
                      child: Text('أو اختار منشور يفتح لما حد يضغط على البانر',
                          style: TextStyle(color: Colors.black54, fontSize: 13)))),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
                child: ListView(shrinkWrap: true, children: [
                  for (final p in posts)
                    ListTile(
                        title: Text(p['title'] ?? ''),
                        subtitle: const Text('يفتح هذا المنشور'),
                        trailing: current == p['id'] ? const Icon(Icons.check, color: gold) : null,
                        onTap: () => Navigator.pop(context, p['id'])),
                ]),
              ),
            ],
          ]),
        ),
      );
}

class ReportsTab extends StatefulWidget {
  const ReportsTab({super.key});
  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> {
  List<Map<String, dynamic>> rows = [];
  Map<String, Map<String, dynamic>> profs = {};
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      rows = List<Map<String, dynamic>>.from(await db.from('reports').select().eq('status', 'open').order('created_at', ascending: false));
      final ids = <String>{for (final r in rows) ...[r['reporter_id'] as String, if (r['target_user_id'] != null) r['target_user_id'] as String]}.toList();
      if (ids.isNotEmpty) {
        final ps = await db.from('profiles').select('id,name,public_id').inFilter('id', ids);
        profs = {for (final p in ps) p['id'] as String: Map<String, dynamic>.from(p)};
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
        if (rows.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('لا توجد بلاغات'))),
        for (final r in rows)
          Card(
            margin: const EdgeInsets.all(10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('المُبلَّغ عنه: ${profs[r['target_user_id']]?['name'] ?? '-'} (ID ${profs[r['target_user_id']]?['public_id'] ?? '-'})', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('من: ${profs[r['reporter_id']]?['name'] ?? ''}'),
                if ((r['reason'] ?? '').toString().isNotEmpty) Text('السبب: ${r['reason']}'),
                Row(children: [
                  TextButton(onPressed: () async { await db.from('reports').update({'status': 'done'}).eq('id', r['id']); load(); }, child: const Text('تم')),
                  if (r['target_user_id'] != null && myRole == 'owner')
                    TextButton(
                        onPressed: () async {
                          final c = TextEditingController();
                          final ok = await showDialog<bool>(context: context, builder: (_) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(title: const Text('حذف الحساب المخالف'), content: Column(mainAxisSize: MainAxisSize.min, children: [const Text('للتأكيد اكتب DELETE'), TextField(controller: c, textDirection: TextDirection.ltr)]), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف', style: TextStyle(color: Colors.red)))])));
                          if (ok == true) {
                            try {
                              await db.rpc('owner_delete_user', params: {'p_user': r['target_user_id'], 'p_confirm': c.text.trim(), 'p_report': r['id']});
                              load();
                            } catch (_) {
                              if (mounted) toast(context, 'تعذر الحذف');
                            }
                          }
                        },
                        child: const Text('حذف الحساب', style: TextStyle(color: Colors.red))),
                ]),
              ]),
            ),
          ),
      ]);
}

class AdsTab extends StatefulWidget {
  const AdsTab({super.key});
  @override
  State<AdsTab> createState() => _AdsTabState();
}

class _AdsTabState extends State<AdsTab> {
  List<Map<String, dynamic>> rows = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      rows = List<Map<String, dynamic>>.from(await db.from('ad_requests').select('*, profiles(name), posts(title)').eq('status', 'pending').order('created_at'));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  static const mn = {'vodafone_cash': 'فودافون كاش', 'etisalat_cash': 'اتصالات كاش', 'fawry': 'فوري'};
  @override
  Widget build(BuildContext context) => ListView(children: [
        if (rows.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('لا توجد طلبات إعلان'))),
        for (final r in rows)
          Card(
            margin: const EdgeInsets.all(10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${r['profiles']?['name'] ?? ''}: ${r['posts']?['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('${r['days']} يوم، الدفع: ${mn[r['payment_method']] ?? ''}'),
                if ((r['payment_note'] ?? '').toString().isNotEmpty) Text('ملاحظة: ${r['payment_note']}'),
                Row(children: [
                  TextButton(onPressed: () async { await db.rpc('owner_decide_ad', params: {'p_req': r['id'], 'p_approve': true}); load(); }, child: const Text('تأكيد الدفع وتفعيل', style: TextStyle(color: Colors.green))),
                  TextButton(onPressed: () async { await db.rpc('owner_decide_ad', params: {'p_req': r['id'], 'p_approve': false}); load(); }, child: const Text('رفض', style: TextStyle(color: Colors.red))),
                ]),
              ]),
            ),
          ),
      ]);
}

class PagesTab extends StatefulWidget {
  const PagesTab({super.key});
  @override
  State<PagesTab> createState() => _PagesTabState();
}

class _PagesTabState extends State<PagesTab> {
  List<Map<String, dynamic>> rows = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      rows = List<Map<String, dynamic>>.from(await db.from('pages').select('id,name,avatar_url,verified').order('created_at', ascending: false).limit(100));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
        for (final p in rows)
          SwitchListTile(
            secondary: Avatar(p['avatar_url']),
            title: Row(children: [Flexible(child: Text(p['name'] ?? '')), const SizedBox(width: 4), VerifiedBadge(p['verified'] == true)]),
            subtitle: const Text('توثيق الصفحة'),
            value: p['verified'] == true,
            activeColor: gold,
            onChanged: (v) async {
              await db.rpc('owner_set_page_verified', params: {'p_page': p['id'], 'p_value': v});
              load();
            },
          ),
      ]);
}

class SupportInbox extends StatefulWidget {
  const SupportInbox({super.key});
  @override
  State<SupportInbox> createState() => _SupportInboxState();
}

class _SupportInboxState extends State<SupportInbox> {
  List<Map<String, dynamic>> users = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final m = List<Map<String, dynamic>>.from(await db.from('support_messages').select('user_id, body, created_at, from_admin').order('created_at', ascending: false).limit(200));
      final seen = <String, Map<String, dynamic>>{};
      for (final x in m) {
        seen.putIfAbsent(x['user_id'], () => x);
      }
      final ids = seen.keys.toList();
      if (ids.isNotEmpty) {
        final ps = await db.from('profiles').select('id,name,avatar_url').inFilter('id', ids);
        users = [for (final p in ps) {...Map<String, dynamic>.from(p), 'last': seen[p['id']]!['body']}];
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
        if (users.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('لا توجد رسائل'))),
        for (final u in users) ListTile(leading: Avatar(u['avatar_url']), title: Text(u['name'] ?? ''), subtitle: Text(u['last'] ?? '', maxLines: 1), onTap: () => pushPage(context, AdminSupportChat(userId: u['id'], name: u['name'] ?? ''))),
      ]);
}

class AdminSupportChat extends StatefulWidget {
  final String userId, name;
  const AdminSupportChat({super.key, required this.userId, required this.name});
  @override
  State<AdminSupportChat> createState() => _AdminSupportChatState();
}

class _AdminSupportChatState extends State<AdminSupportChat> {
  List<Map<String, dynamic>> msgs = [];
  final ctl = TextEditingController();
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      await db.rpc('admin_mark_support_read', params: {'p_user': widget.userId});
      msgs = List<Map<String, dynamic>>.from(await db.from('support_messages').select().eq('user_id', widget.userId).order('created_at'));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name)),
        body: Column(children: [
          Expanded(child: ListView(padding: const EdgeInsets.all(10), children: [for (final m in msgs) MsgBubble(m: m, mine: m['from_admin'] == true)])),
          SafeArea(child: Padding(padding: const EdgeInsets.all(8), child: Row(children: [
            Expanded(child: TextField(controller: ctl, decoration: const InputDecoration(hintText: 'رد...', isDense: true))),
            IconButton(icon: const Icon(Icons.send, color: gold), onPressed: () async {
              final t = ctl.text.trim();
              if (t.isEmpty) return;
              ctl.clear();
              await db.from('support_messages').insert({'user_id': widget.userId, 'from_admin': true, 'body': t, 'kind': 'text'});
              load();
            }),
          ]))),
        ]),
      );
}
