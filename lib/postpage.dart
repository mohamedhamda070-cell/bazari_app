import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'core.dart';
import 'posttools.dart';
import 'profile.dart';

class PostPage extends StatefulWidget {
  final String postId;
  const PostPage({super.key, required this.postId});
  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  Map<String, dynamic>? p;
  List<Map<String, dynamic>> comments = [];
  Set<String> likedComments = {};
  bool liked = false;
  final ctl = TextEditingController();
  String? replyTo;
  String? replyName;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      p = await db.from('posts').select('*, profiles!posts_user_id_fkey(id,name,avatar_url,verified), likes(count)').eq('id', widget.postId).single();
      final l = await db.from('likes').select('post_id').eq('user_id', me).eq('post_id', widget.postId);
      liked = l.isNotEmpty;
      comments = List<Map<String, dynamic>>.from(await db
          .from('comments')
          .select('*, profiles!comments_user_id_fkey(id,name,avatar_url,verified), comment_likes(count)')
          .eq('post_id', widget.postId)
          .order('created_at'));
      final ids = comments.map((c) => c['id']).toList();
      if (ids.isNotEmpty) {
        final cl = await db.from('comment_likes').select('comment_id').eq('user_id', me).inFilter('comment_id', ids);
        likedComments = {for (final r in cl) r['comment_id'] as String};
      }
    } catch (e) {
      if (mounted) toast(context, 'تعذر التحميل');
    }
    if (mounted) setState(() {});
  }

  Future<void> send() async {
    final t = ctl.text.trim();
    if (t.isEmpty) return;
    ctl.clear();
    try {
      await db.from('comments').insert({'post_id': widget.postId, 'user_id': me, 'body': t, 'parent_id': replyTo});
      replyTo = null;
      replyName = null;
      await load();
    } catch (e) {
      if (mounted) toast(context, 'تعذر إرسال التعليق');
    }
  }

  Future<void> likeComment(Map<String, dynamic> c) async {
    final id = c['id'] as String;
    try {
      if (likedComments.contains(id)) {
        await db.from('comment_likes').delete().eq('comment_id', id).eq('user_id', me);
      } else {
        await db.from('comment_likes').insert({'comment_id': id, 'user_id': me});
      }
      await load();
    } catch (_) {}
  }

  Future<void> like() async {
    if (!liked) SystemSound.play(SystemSoundType.click);
    await db.rpc('toggle_like', params: {'p_post': widget.postId});
    load();
  }

  Widget commentTile(Map<String, dynamic> c, {bool reply = false}) {
    final u = c['profiles'] ?? {};
    final n = (c['comment_likes'] as List?)?.isNotEmpty == true ? c['comment_likes'][0]['count'] : 0;
    final id = c['id'] as String;
    return Padding(
      padding: EdgeInsets.only(right: reply ? 44 : 0),
      child: ListTile(
        leading: Avatar(u['avatar_url'], r: reply ? 14 : 18),
        title: Row(children: [Text(u['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), const SizedBox(width: 4), VerifiedBadge(u['verified'] == true, s: 14)]),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c['body'] ?? ''),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(10, 24)),
            onPressed: () => setState(() {
              replyTo = c['parent_id'] ?? id;
              replyName = u['name'];
            }),
            child: const Text('رد', style: TextStyle(color: gold, fontSize: 12)),
          ),
        ]),
        trailing: Column(mainAxisSize: MainAxisSize.min, children: [
          GestureDetector(onTap: () => likeComment(c), child: Icon(likedComments.contains(id) ? Icons.favorite : Icons.favorite_border, size: 18, color: likedComments.contains(id) ? Colors.red : ink)),
          Text('$n', style: const TextStyle(fontSize: 11)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final post = p;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('المنشور'),
          actions: [
            if (post != null && post['user_id'] == me)
              PostOwnerMenu(
                post: post,
                onChanged: load,
                onDeleted: () => Navigator.pop(context),
              ),
          ],
        ),
        body: post == null
            ? const Center(child: CircularProgressIndicator(color: gold))
            : Column(children: [
                Expanded(
                  child: ListView(children: [
                    ListTile(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(userId: post['user_id'], standalone: true))),
                      leading: Avatar(post['profiles']?['avatar_url']),
                      title: Row(children: [Text(post['profiles']?['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(width: 4), VerifiedBadge(post['profiles']?['verified'] == true)]),
                      subtitle: Text(cats[post['category']] ?? ''),
                    ),
                    if ((post['images'] as List).isNotEmpty)
                      SizedBox(height: 300, child: PageView(children: [for (final i in post['images']) Image.network(i, fit: BoxFit.cover)])),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(post['title'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        if (post['price'] != null) Text('${post['price']} ج.م', style: const TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(post['details'] ?? ''),
                        if ((post['address'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [const Icon(Icons.place, color: gold, size: 18), const SizedBox(width: 6), Expanded(child: Text(post['address']))])),
                        if ((post['phone'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${post['phone']}')), icon: const Icon(Icons.call, color: gold), label: Text('${post['phone']}', textDirection: TextDirection.ltr))),
                        Row(children: [
                          IconButton(onPressed: like, icon: Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? Colors.red : ink)),
                          Text('${(post['likes'] as List).isNotEmpty ? post['likes'][0]['count'] : 0}'),
                        ]),
                      ]),
                    ),
                    const Divider(),
                    for (final c in comments.where((c) => c['parent_id'] == null)) ...[
                      commentTile(c),
                      for (final r in comments.where((r) => r['parent_id'] == c['id'])) commentTile(r, reply: true),
                    ],
                  ]),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      if (replyName != null)
                        Row(children: [Text('رد على $replyName', style: const TextStyle(color: gold, fontSize: 12)), IconButton(onPressed: () => setState(() { replyTo = null; replyName = null; }), icon: const Icon(Icons.close, size: 16))]),
                      Row(children: [
                        Expanded(child: TextField(controller: ctl, decoration: const InputDecoration(hintText: 'اكتب تعليقاً...', isDense: true))),
                        IconButton(onPressed: send, icon: const Icon(Icons.send, color: gold)),
                      ]),
                    ]),
                  ),
                ),
              ]),
      ),
    );
  }
}
