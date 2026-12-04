import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'core.dart';
import 'chat.dart';

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});
  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> {
  List<Map<String, dynamic>> groups = [];
  List<Map<String, dynamic>> suggested = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await db.from('group_members').select('role, groups(id,name,avatar_url)').eq('user_id', me);
      groups = [for (final x in r) if (x['groups'] != null) Map<String, dynamic>.from(x['groups'])];
      suggested = List<Map<String, dynamic>>.from(await db.rpc('suggested_groups'));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('المجموعات')),
        floatingActionButton: FloatingActionButton(
          backgroundColor: gold,
          onPressed: () async {
            await pushPage(context, const NewGroupPage());
            load();
          },
          child: const Icon(Icons.group_add, color: Colors.white),
        ),
        body: ListView(children: [
          if (groups.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('لا توجد مجموعات بعد'))),
          for (final g in groups)
            ListTile(
              leading: CircleAvatar(backgroundColor: ivory2, backgroundImage: g['avatar_url'] != null ? NetworkImage(g['avatar_url']) : null, child: g['avatar_url'] == null ? const Icon(Icons.groups, color: gold) : null),
              title: Text(g['name'] ?? ''),
              onTap: () async {
                await pushPage(context, GroupChatPage(group: g));
                load();
              },
            ),
          if (suggested.isNotEmpty) ...[
            const Padding(padding: EdgeInsets.fromLTRB(16, 20, 16, 4), child: Text('مجموعات مقترحة', style: TextStyle(fontWeight: FontWeight.bold, color: gold))),
            for (final g in suggested)
              ListTile(
                leading: const CircleAvatar(backgroundColor: ivory2, child: Icon(Icons.groups, color: gold)),
                title: Text(g['name'] ?? ''),
                subtitle: Text('${g['members']} عضو'),
                trailing: OutlinedButton(
                    onPressed: () async {
                      try {
                        await db.rpc('join_public_group', params: {'p_group': g['id']});
                        load();
                      } catch (_) {
                        if (mounted) toast(context, 'غير متاح');
                      }
                    },
                    child: const Text('انضمام')),
              ),
          ],
        ]),
      );
}

class NewGroupPage extends StatefulWidget {
  const NewGroupPage({super.key});
  @override
  State<NewGroupPage> createState() => _NewGroupPageState();
}

class _NewGroupPageState extends State<NewGroupPage> {
  final name = TextEditingController();
  List<Map<String, dynamic>> friends = [];
  final sel = <String>{};
  bool pub = false;
  @override
  void initState() {
    super.initState();
    loadFriends().then((v) {
      if (mounted) setState(() => friends = v);
    });
  }

  Future<void> create() async {
    if (name.text.trim().isEmpty) {
      toast(context, 'اكتب اسم المجموعة');
      return;
    }
    try {
      final id = await db.rpc('create_group', params: {'p_name': name.text.trim(), 'p_members': sel.toList()});
      if (pub) await db.rpc('set_group_public', params: {'p_group': id, 'p_value': true});
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, 'تعذر إنشاء المجموعة');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('مجموعة جديدة')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم المجموعة')),
          const SizedBox(height: 8),
          const Text('أضف أصدقاءك', style: TextStyle(fontWeight: FontWeight.bold)),
          if (friends.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('لا يوجد أصدقاء بعد. أضف أصدقاء من البروفايل أولاً.')),
          for (final f in friends)
            CheckboxListTile(
              value: sel.contains(f['id']),
              onChanged: (v) => setState(() => v == true ? sel.add(f['id']) : sel.remove(f['id'])),
              secondary: Avatar(f['avatar_url']),
              title: Text(f['name'] ?? ''),
              activeColor: gold,
            ),
          const SizedBox(height: 14),
          FilledButton(onPressed: create, child: const Text('إنشاء المجموعة')),
        ]),
      );
}

Future<List<Map<String, dynamic>>> loadFriends() async {
  final f = await db.from('friendships').select().eq('status', 'accepted').or('requester_id.eq.$me,addressee_id.eq.$me');
  final ids = [for (final r in f) (r['requester_id'] == me ? r['addressee_id'] : r['requester_id']) as String];
  if (ids.isEmpty) return [];
  return List<Map<String, dynamic>>.from(await db.from('profiles').select('id,name,avatar_url,verified').inFilter('id', ids));
}

class GroupChatPage extends StatefulWidget {
  final Map<String, dynamic> group;
  const GroupChatPage({super.key, required this.group});
  @override
  State<GroupChatPage> createState() => _GroupChatPageState();
}

class _GroupChatPageState extends State<GroupChatPage> {
  List<Map<String, dynamic>> msgs = [];
  Map<String, String> names = {};
  final ctl = TextEditingController();
  final scroll = ScrollController();
  Timer? t;
  @override
  void initState() {
    super.initState();
    load();
    t = Timer.periodic(const Duration(seconds: 3), (_) => load());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final m = List<Map<String, dynamic>>.from(await db.rpc('group_messages_for_me', params: {'p_group': widget.group['id']}));
      final ids = {for (final x in m) x['sender_id'] as String}.toList();
      if (ids.isNotEmpty) {
        final ps = await db.from('profiles').select('id,name').inFilter('id', ids);
        names = {for (final p in ps) p['id'] as String: (p['name'] ?? '') as String};
      }
      final grew = m.length != msgs.length;
      msgs = m;
      if (mounted) setState(() {});
      if (grew) Future.delayed(const Duration(milliseconds: 100), () {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });
    } catch (_) {}
  }

  Future<void> send({String? image, String? audio, int? secs}) async {
    final txt = ctl.text.trim();
    if (txt.isEmpty && image == null && audio == null) return;
    ctl.clear();
    try {
      await db.rpc('group_send', params: {'p_group': widget.group['id'], 'p_body': txt, 'p_image': image, 'p_audio': audio, 'p_secs': secs});
      await load();
    } catch (_) {
      if (mounted) toast(context, 'تعذر الإرسال');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.group['name'] ?? ''), actions: [
          IconButton(icon: const Icon(Icons.group), onPressed: () => pushPage(context, GroupMembersPage(groupId: widget.group['id']))),
        ]),
        body: Column(children: [
          Expanded(child: ListView(controller: scroll, padding: const EdgeInsets.all(10), children: [for (final m in msgs) MsgBubble(m: m, mine: m['sender_id'] == me, senderName: names[m['sender_id']], showTicks: false)])),
          Composer(ctl: ctl, onSend: () => send(), onImage: (u) => send(image: u), onAudio: (u, s) => send(audio: u, secs: s)),
        ]),
      );
}

class GroupMembersPage extends StatefulWidget {
  final String groupId;
  const GroupMembersPage({super.key, required this.groupId});
  @override
  State<GroupMembersPage> createState() => _GroupMembersPageState();
}

class _GroupMembersPageState extends State<GroupMembersPage> {
  List<Map<String, dynamic>> members = [];
  bool admin = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await db.from('group_members').select('user_id, role, profiles(id,name,avatar_url,verified)').eq('group_id', widget.groupId);
      members = List<Map<String, dynamic>>.from(r);
      admin = members.any((m) => m['user_id'] == me && m['role'] == 'admin');
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> add() async {
    final fr = await loadFriends();
    final have = members.map((m) => m['user_id']).toSet();
    final cands = fr.where((f) => !have.contains(f['id'])).toList();
    if (!mounted) return;
    final pick = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        builder: (_) => Directionality(
            textDirection: TextDirection.rtl,
            child: ListView(children: [
              if (cands.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('لا يوجد أصدقاء لإضافتهم')),
              for (final f in cands) ListTile(leading: Avatar(f['avatar_url']), title: Text(f['name'] ?? ''), onTap: () => Navigator.pop(context, f)),
            ])));
    if (pick == null) return;
    try {
      await db.rpc('group_add_member', params: {'p_group': widget.groupId, 'p_user': pick['id']});
      load();
    } catch (_) {
      if (mounted) toast(context, 'غير مسموح');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الأعضاء'), actions: [if (admin) IconButton(icon: const Icon(Icons.person_add), onPressed: add)]),
        body: ListView(children: [
          for (final m in members)
            ListTile(
              leading: Avatar(m['profiles']?['avatar_url']),
              title: Row(children: [Text(m['profiles']?['name'] ?? ''), const SizedBox(width: 4), VerifiedBadge(m['profiles']?['verified'] == true)]),
              subtitle: Text(m['role'] == 'admin' ? 'مشرف' : 'عضو'),
              trailing: (admin && m['user_id'] != me)
                  ? PopupMenuButton<String>(
                      onSelected: (v) async {
                        try {
                          if (v == 'remove') await db.rpc('group_remove_member', params: {'p_group': widget.groupId, 'p_user': m['user_id']});
                          if (v == 'admin') await db.rpc('group_set_role', params: {'p_group': widget.groupId, 'p_user': m['user_id'], 'p_role': 'admin'});
                          load();
                        } catch (_) {}
                      },
                      itemBuilder: (_) => const [PopupMenuItem(value: 'admin', child: Text('تعيين مشرف')), PopupMenuItem(value: 'remove', child: Text('إزالة من المجموعة'))])
                  : null,
            ),
          if (members.any((m) => m['user_id'] == me))
            TextButton(
                onPressed: () async {
                  if (await confirm(context, 'تريد مغادرة المجموعة؟', ok: 'مغادرة')) {
                    await db.rpc('group_remove_member', params: {'p_group': widget.groupId, 'p_user': me});
                    if (mounted) {
                      Navigator.pop(context);
                      Navigator.pop(context);
                    }
                  }
                },
                child: const Text('مغادرة المجموعة', style: TextStyle(color: Colors.red))),
        ]),
      );
}
