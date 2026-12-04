import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'core.dart';
import 'profile.dart';

class ConversationsPage extends StatefulWidget {
  const ConversationsPage({super.key});
  @override
  State<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends State<ConversationsPage> {
  List<Map<String, dynamic>> rows = [];
  Map<String, Map<String, dynamic>> profs = {};
  Timer? t;
  @override
  void initState() {
    super.initState();
    load();
    t = Timer.periodic(const Duration(seconds: 6), (_) => load());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final m = List<Map<String, dynamic>>.from(await db.from('messages').select().or('sender_id.eq.$me,receiver_id.eq.$me').order('created_at', ascending: false).limit(300));
      final seen = <String, Map<String, dynamic>>{};
      final unread = <String, int>{};
      for (final x in m) {
        final o = (x['sender_id'] == me ? x['receiver_id'] : x['sender_id']) as String;
        seen.putIfAbsent(o, () => x);
        if (x['receiver_id'] == me && x['read_at'] == null) unread[o] = (unread[o] ?? 0) + 1;
      }
      final ids = seen.keys.toList();
      if (ids.isNotEmpty) {
        final ps = await db.from('profiles').select('id,name,avatar_url,verified').inFilter('id', ids);
        profs = {for (final p in ps) p['id'] as String: Map<String, dynamic>.from(p)};
      }
      rows = [for (final e in seen.entries) {...e.value, 'other': e.key, 'unread': unread[e.key] ?? 0}];
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الرسائل')),
        body: rows.isEmpty
            ? const Center(child: Text('لا توجد محادثات بعد'))
            : ListView(children: [
                for (final r in rows)
                  ListTile(
                    leading: Avatar(profs[r['other']]?['avatar_url']),
                    title: Row(children: [Flexible(child: Text(profs[r['other']]?['name'] ?? '', overflow: TextOverflow.ellipsis)), const SizedBox(width: 4), VerifiedBadge(profs[r['other']]?['verified'] == true)]),
                    subtitle: Text(r['audio_url'] != null ? '🎤 رسالة صوتية' : (r['image_url'] != null && r['body'] == null ? '📷 صورة' : (r['body'] ?? '')), maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: r['unread'] > 0 ? CircleAvatar(radius: 11, backgroundColor: gold, child: Text('${r['unread']}', style: const TextStyle(color: Colors.white, fontSize: 12))) : Text(hhmm(r['created_at']), style: const TextStyle(fontSize: 11)),
                    onTap: () async {
                      await pushPage(context, ChatPage(otherId: r['other']));
                      load();
                    },
                  ),
              ]),
      );
}

class ChatPage extends StatefulWidget {
  final String otherId;
  const ChatPage({super.key, required this.otherId});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  List<Map<String, dynamic>> msgs = [];
  Map<String, dynamic>? other;
  final ctl = TextEditingController();
  final scroll = ScrollController();
  Timer? t;
  @override
  void initState() {
    super.initState();
    db.from('profiles').select('id,name,avatar_url,verified').eq('id', widget.otherId).single().then((v) {
      if (mounted) setState(() => other = v);
    });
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
      await db.rpc('mark_chat_read', params: {'p_other': widget.otherId});
      final o = widget.otherId;
      final m = await db.from('messages').select().or('and(sender_id.eq.$me,receiver_id.eq.$o),and(sender_id.eq.$o,receiver_id.eq.$me)').order('created_at').limit(300);
      final n = List<Map<String, dynamic>>.from(m);
      final grew = n.length != msgs.length;
      msgs = n;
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
      await db.rpc('send_message', params: {'p_to': widget.otherId, 'p_body': txt, 'p_image': image, 'p_audio': audio, 'p_secs': secs});
      await load();
    } catch (_) {
      if (mounted) toast(context, 'لا يمكن إرسال الرسالة');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: GestureDetector(
            onTap: () => pushPage(context, ProfilePage(userId: widget.otherId, standalone: true)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Avatar(other?['avatar_url'], r: 16), const SizedBox(width: 8), Text(other?['name'] ?? ''), const SizedBox(width: 4), VerifiedBadge(other?['verified'] == true)]),
          ),
        ),
        body: Column(children: [
          Expanded(
            child: ListView(controller: scroll, padding: const EdgeInsets.all(10), children: [for (final m in msgs) MsgBubble(m: m, mine: m['sender_id'] == me)]),
          ),
          Composer(ctl: ctl, onSend: () => send(), onImage: (u) => send(image: u), onAudio: (u, s) => send(audio: u, secs: s)),
        ]),
      );
}

int tickState(Map<String, dynamic> m) => m['read_at'] != null ? 2 : (m['delivered_at'] != null ? 1 : 0);

class MsgBubble extends StatelessWidget {
  final Map<String, dynamic> m;
  final bool mine;
  final String? senderName;
  final bool showTicks;
  const MsgBubble({super.key, required this.m, required this.mine, this.senderName, this.showTicks = true});
  @override
  Widget build(BuildContext context) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.all(8),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .75),
          decoration: BoxDecoration(
            color: mine ? goldLight.withOpacity(.55) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: goldLight.withOpacity(.6)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (senderName != null && !mine) Text(senderName!, style: const TextStyle(color: gold, fontSize: 12, fontWeight: FontWeight.bold)),
            if (m['image_url'] != null) ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(m['image_url'], width: 220, fit: BoxFit.cover)),
            if (m['audio_url'] != null) AudioBubble(url: m['audio_url'], secs: m['audio_secs']),
            if ((m['body'] ?? '').toString().isNotEmpty) Text(m['body']),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(hhmm(m['created_at']), style: const TextStyle(fontSize: 10, color: Colors.black54)),
              if (mine && showTicks) ...[const SizedBox(width: 6), Ticks(tickState(m))],
            ]),
          ]),
        ),
      );
}

class Composer extends StatelessWidget {
  final TextEditingController ctl;
  final VoidCallback onSend;
  final void Function(String url) onImage;
  final void Function(String url, int secs) onAudio;
  const Composer({super.key, required this.ctl, required this.onSend, required this.onImage, required this.onAudio});
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            IconButton(
                icon: const Icon(Icons.photo, color: gold),
                onPressed: () async {
                  final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 80);
                  if (f == null) return;
                  try {
                    onImage(await uploadImage(f, 'chat'));
                  } catch (_) {
                    if (context.mounted) toast(context, 'تعذر رفع الصورة');
                  }
                }),
            Expanded(child: TextField(controller: ctl, decoration: const InputDecoration(hintText: 'اكتب رسالة...', isDense: true))),
            IconButton(icon: const Icon(Icons.send, color: gold), onPressed: onSend),
          ]),
        ),
      );
}

// Voice notes are added in a later step; placeholder player keeps old rows renderable.
class AudioBubble extends StatelessWidget {
  final String url;
  final int? secs;
  const AudioBubble({super.key, required this.url, this.secs});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.mic, color: gold), Text(' رسالة صوتية ${secs ?? 0}ث')]);
}
