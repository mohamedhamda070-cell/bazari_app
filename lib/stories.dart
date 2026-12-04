import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'core.dart';

class StoriesBar extends StatefulWidget {
  const StoriesBar({super.key});
  @override
  State<StoriesBar> createState() => StoriesBarState();
}

class StoriesBarState extends State<StoriesBar> {
  Map<String, List<Map<String, dynamic>>> byUser = {};
  Map<String, Map<String, dynamic>> users = {};
  Set<String> seen = {};
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = List<Map<String, dynamic>>.from(await db.from('stories').select('*, profiles!stories_user_id_fkey(id,name,avatar_url)').gt('expires_at', DateTime.now().toUtc().toIso8601String()).order('created_at'));
      final m = <String, List<Map<String, dynamic>>>{};
      final u = <String, Map<String, dynamic>>{};
      for (final s in r) {
        m.putIfAbsent(s['user_id'], () => []).add(s);
        u[s['user_id']] = Map<String, dynamic>.from(s['profiles'] ?? {});
      }
      final v = await db.from('story_views').select('story_id').eq('viewer_id', me);
      seen = {for (final x in v) x['story_id'] as String};
      byUser = m;
      users = u;
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> addStory() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 80);
    if (f == null) return;
    try {
      final u = await uploadImage(f, 'stories');
      await db.from('stories').insert({'user_id': me, 'image_url': u});
      if (mounted) toast(context, 'تم نشر القصة لمدة 24 ساعة');
      load();
    } catch (_) {
      if (mounted) toast(context, 'تعذر نشر القصة');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ids = byUser.keys.where((k) => k != me).toList();
    return SizedBox(
      height: 92,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), children: [
        GestureDetector(
          onTap: addStory,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Column(children: [
              Stack(alignment: Alignment.bottomLeft, children: [
                Avatar(users[me]?['avatar_url'], r: 27),
                const CircleAvatar(radius: 9, backgroundColor: gold, child: Icon(Icons.add, size: 14, color: Colors.white)),
              ]),
              const Text('قصتك', style: TextStyle(fontSize: 11)),
            ]),
          ),
        ),
        for (final id in [if (byUser.containsKey(me)) me, ...ids])
          GestureDetector(
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => Directionality(textDirection: TextDirection.rtl, child: StoryViewer(stories: byUser[id]!, user: users[id] ?? {}))));
              load();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: byUser[id]!.every((s) => seen.contains(s['id'])) ? const LinearGradient(colors: [Colors.black26, Colors.black12]) : const LinearGradient(colors: [goldLight, gold])),
                  child: Avatar(users[id]?['avatar_url'], r: 25),
                ),
                SizedBox(width: 60, child: Text(id == me ? 'قصتي' : (users[id]?['name'] ?? ''), overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
              ]),
            ),
          ),
      ]),
    );
  }
}

class StoryViewer extends StatefulWidget {
  final List<Map<String, dynamic>> stories;
  final Map<String, dynamic> user;
  const StoryViewer({super.key, required this.stories, required this.user});
  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<StoryViewer> {
  int i = 0;
  int viewers = 0;
  @override
  void initState() {
    super.initState();
    mark();
  }

  Future<void> mark() async {
    final s = widget.stories[i];
    if (s['user_id'] != me) {
      try {
        await db.from('story_views').upsert({'story_id': s['id'], 'viewer_id': me});
      } catch (_) {}
    } else {
      try {
        viewers = await db.from('story_views').count(CountOption.exact).eq('story_id', s['id']);
        if (mounted) setState(() {});
      } catch (_) {}
    }
  }

  void next() {
    if (i + 1 >= widget.stories.length) {
      Navigator.pop(context);
    } else {
      setState(() => i++);
      mark();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stories[i];
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: next,
        child: Stack(fit: StackFit.expand, children: [
          Image.network(s['image_url'], fit: BoxFit.contain),
          SafeArea(
            child: Column(children: [
              Row(children: [for (int k = 0; k < widget.stories.length; k++) Expanded(child: Container(height: 3, margin: const EdgeInsets.all(3), color: k <= i ? goldLight : Colors.white24))]),
              ListTile(leading: Avatar(widget.user['avatar_url'], r: 18), title: Text(widget.user['name'] ?? '', style: const TextStyle(color: Colors.white)), subtitle: Text(hhmm(s['created_at']), style: const TextStyle(color: Colors.white70)), trailing: s['user_id'] == me ? IconButton(icon: const Icon(Icons.delete, color: Colors.white), onPressed: () async {
                await db.from('stories').delete().eq('id', s['id']);
                if (mounted) Navigator.pop(context);
              }) : null),
              const Spacer(),
              if (s['user_id'] == me) Padding(padding: const EdgeInsets.all(16), child: Text('المشاهدات: $viewers', style: const TextStyle(color: Colors.white))),
            ]),
          ),
        ]),
      ),
    );
  }
}
