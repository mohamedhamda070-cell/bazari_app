import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'core.dart';
import 'posttools.dart';
import 'postpage.dart';
import 'profile.dart';
import 'stories.dart';
import 'usermenu.dart';
import 'pages.dart';

class FeedPage extends StatefulWidget {
  final String? userId;
  final String? pageId;
  const FeedPage({super.key, this.userId, this.pageId});
  @override
  State<FeedPage> createState() => FeedPageState();
}

class FeedPageState extends State<FeedPage> {
  String? cat;
  List<Map<String, dynamic>> posts = [];
  List<Map<String, dynamic>> banners = [];
  List<Map<String, dynamic>> newUsers = [];
  Set<String> liked = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() => loading = true);
    try {
      var q = db.from('posts').select('*, profiles!posts_user_id_fkey(id,name,avatar_url,verified,public_id), pages(id,name,avatar_url,verified), likes(count), comments(count)');
      if (cat != null) q = q.eq('category', cat!);
      if (widget.userId != null) q = q.eq('user_id', widget.userId!).filter('page_id', 'is', null);
      if (widget.pageId != null) q = q.eq('page_id', widget.pageId!);
      final res = await q.order('created_at', ascending: false).limit(60);
      posts = List<Map<String, dynamic>>.from(res);
      final nowT = DateTime.now().toUtc();
      bool sp(Map<String, dynamic> x) => x['sponsored_until'] != null && (DateTime.tryParse(x['sponsored_until']) ?? nowT).isAfter(nowT);
      if (widget.userId == null && widget.pageId == null) posts.sort((a, b) => (sp(b) ? 1 : 0) - (sp(a) ? 1 : 0));
      if (widget.userId == null) {
        banners = List<Map<String, dynamic>>.from(
            await db.from('banners').select().eq('active', true).order('sort').limit(10));
        newUsers = List<Map<String, dynamic>>.from(await db
            .from('profiles')
            .select('id,name,avatar_url,verified')
            .eq('banned', false)
            .order('created_at', ascending: false)
            .limit(12));
      }
      final ids = posts.map((p) => p['id']).toList();
      if (ids.isNotEmpty) {
        final l = await db.from('likes').select('post_id').eq('user_id', me).inFilter('post_id', ids);
        liked = {for (final r in l) r['post_id'] as String};
      }
    } catch (e) {
      if (mounted) toast(context, 'تعذر التحميل: $e');
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> toggleLike(Map<String, dynamic> p) async {
    final id = p['id'] as String;
    final was = liked.contains(id);
    if (!was) SystemSound.play(SystemSoundType.click);
    setState(() {
      was ? liked.remove(id) : liked.add(id);
      final c = (p['likes'] as List).isNotEmpty ? p['likes'][0]['count'] as int : 0;
      p['likes'] = [
        {'count': was ? c - 1 : c + 1}
      ];
    });
    try {
      await db.rpc('toggle_like', params: {'p_post': id});
    } catch (e) {
      if (mounted) {
        toast(context, 'تعذر الإعجاب');
        reload();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: gold,
      onRefresh: reload,
      child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
        if (widget.userId == null) ...[
          SizedBox(
            height: 78,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), children: [
              for (final u in newUsers)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(userId: u['id'], standalone: true))),
                    child: Column(children: [
                      Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [goldLight, gold])),
                          child: Avatar(u['avatar_url'], r: 20)),
                      SizedBox(width: 54, child: Text(u['name'] ?? '', overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10))),
                    ]),
                  ),
                ),
            ]),
          ),
          if (banners.isNotEmpty) BannerCarousel(banners: banners),
          const StoriesBar(),
          SizedBox(
            height: 56,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(label: const Text('الكل'), selected: cat == null, selectedColor: goldLight, onSelected: (_) { cat = null; reload(); }),
              ),
              for (final e in cats.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                      avatar: Icon(catIcons[e.key], size: 16, color: gold),
                      label: Text(e.value),
                      selected: cat == e.key,
                      selectedColor: goldLight,
                      onSelected: (_) { cat = e.key; reload(); }),
                ),
            ]),
          ),
        ],
        if (loading && posts.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: gold))),
        if (!loading && posts.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('لا توجد منشورات بعد'))),
        for (final p in posts) PostCard(p: p, liked: liked.contains(p['id']), onLike: () => toggleLike(p), onChanged: reload),
      ]),
    );
  }
}

class PostCard extends StatelessWidget {
  final Map<String, dynamic> p;
  final bool liked;
  final VoidCallback onLike;
  final VoidCallback? onChanged;
  const PostCard({super.key, required this.p, required this.liked, required this.onLike, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final u = (p['pages'] ?? p['profiles'] ?? {}) as Map;
    final ownerP = p['profiles'] ?? {};
    final isAd = p['sponsored_until'] != null && (DateTime.tryParse(p['sponsored_until']) ?? DateTime(2000)).isAfter(DateTime.now().toUtc());
    final imgs = List<String>.from(p['images'] ?? []);
    final lc = (p['likes'] as List?)?.isNotEmpty == true ? p['likes'][0]['count'] : 0;
    final cc = (p['comments'] as List?)?.isNotEmpty == true ? p['comments'][0]['count'] : 0;
    void open() => Navigator.push(context, MaterialPageRoute(builder: (_) => PostPage(postId: p['id']))).then((_) => onChanged?.call());
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: card3d(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ListTile(
          onTap: () => p['pages'] != null ? pushPage(context, PageView2(pageId: p['page_id'])) : Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(userId: p['user_id'], standalone: true))),
          trailing: p['user_id'] == me
              ? PostOwnerMenu(post: p, onChanged: onChanged)
              : UserMenu(userId: p['user_id'], publicId: ownerP['public_id'], postId: p['id']),
          leading: Avatar(u['avatar_url']),
          title: Row(children: [Flexible(child: Text(u['name'] ?? '', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold))), const SizedBox(width: 4), VerifiedBadge(u['verified'] == true)]),
          subtitle: Row(children: [Text(cats[p['category']] ?? ''), if (p['repost_of'] != null) const Text('  ·  إعادة نشر', style: TextStyle(color: Colors.black54)), if (isAd) Container(margin: const EdgeInsets.only(right: 8), padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(color: goldLight, borderRadius: BorderRadius.circular(8)), child: const Text('إعلان ممول', style: TextStyle(fontSize: 10, color: ink)))]),
        ),
        if (imgs.isNotEmpty)
          GestureDetector(
            onTap: open,
            child: SizedBox(
              height: 220,
              child: PageView(children: [for (final i in imgs) Image.network(i, fit: BoxFit.cover, width: double.infinity)]),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: GestureDetector(
            onTap: open,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p['title'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              if ((p['details'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(p['details'], maxLines: 3, overflow: TextOverflow.ellipsis)),
              if (p['price'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${p['price']} ج.م', style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16))),
            ]),
          ),
        ),
        Row(children: [
          IconButton(onPressed: onLike, icon: Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? Colors.red : ink)),
          Text('$lc'),
          IconButton(onPressed: open, icon: const Icon(Icons.mode_comment_outlined)),
          Text('$cc'),
          IconButton(onPressed: () => showShareSheet(context, p), icon: const Icon(Icons.share_outlined)),
          const Spacer(),
          if ((p['phone'] ?? '').toString().isNotEmpty)
            TextButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${p['phone']}')), icon: const Icon(Icons.call, color: gold, size: 18), label: const Text('اتصل', style: TextStyle(color: gold))),
        ]),
      ]),
    );
  }
}


/// Banners strip that advances on its own, pauses when the user drags it,
/// and resumes a few seconds later. One banner simply sits still.
class BannerCarousel extends StatefulWidget {
  final List<Map<String, dynamic>> banners;
  const BannerCarousel({super.key, required this.banners});
  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  final PageController _pc = PageController(viewportFraction: 0.92);
  Timer? _auto;
  Timer? _resume;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _startAuto();
  }

  @override
  void didUpdateWidget(covariant BannerCarousel old) {
    super.didUpdateWidget(old);
    if (old.banners.length != widget.banners.length) {
      _i = 0;
      _startAuto();
    }
  }

  void _startAuto() {
    _auto?.cancel();
    if (widget.banners.length < 2) return;
    _auto = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pc.hasClients) return;
      _i = (_i + 1) % widget.banners.length;
      _pc.animateToPage(_i, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
    });
  }

  void _pauseForUser() {
    _auto?.cancel();
    _resume?.cancel();
    _resume = Timer(const Duration(seconds: 8), () {
      if (mounted) _startAuto();
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    _resume?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.banners;
    return SizedBox(
      height: 130,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n is ScrollStartNotification && n.dragDetails != null) _pauseForUser();
          return false;
        },
        child: PageView(
          controller: _pc,
          onPageChanged: (i) => setState(() => _i = i),
          children: [
            for (final b in list)
              GestureDetector(
                onTap: () {
                  if (b['post_id'] != null) {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => PostPage(postId: b['post_id'])));
                  }
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: gold, width: 1.2),
                    image: DecorationImage(image: NetworkImage(b['image_url']), fit: BoxFit.cover),
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [Colors.black.withOpacity(.45), Colors.transparent, Colors.black.withOpacity(.25)],
                      ),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if ((b['title'] ?? '').toString().trim().isNotEmpty)
                        Text((b['title'] ?? '').toString().trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: goldLight, fontWeight: FontWeight.bold, fontSize: 15)),
                      if ((b['subtitle'] ?? '').toString().trim().isNotEmpty)
                        Text((b['subtitle'] ?? '').toString().trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
