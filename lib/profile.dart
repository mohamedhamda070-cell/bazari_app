import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core.dart';
import 'feed.dart';
import 'usermenu.dart';
import 'chat.dart';
import 'groups.dart';
import 'pages.dart';
import 'support.dart';
import 'ads.dart';
import 'dashboard.dart';

class ProfilePage extends StatefulWidget {
  final String userId;
  final bool standalone;
  const ProfilePage({super.key, required this.userId, this.standalone = false});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic>? u;
  int followers = 0, following = 0;
  bool isFollowing = false;
  bool get mine => widget.userId == me;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      u = await db.from('profiles').select('id,name,avatar_url,bio,verified,public_id,special_id').eq('id', widget.userId).single();
      followers = await db.from('follows').count(CountOption.exact).eq('following_id', widget.userId);
      following = await db.from('follows').count(CountOption.exact).eq('follower_id', widget.userId);
      final f = await db.from('follows').select('follower_id').eq('follower_id', me).eq('following_id', widget.userId);
      isFollowing = f.isNotEmpty;
    } catch (e) {
      if (mounted) toast(context, 'تعذر تحميل الحساب');
    }
    if (mounted) setState(() {});
  }

  Future<void> follow() async {
    try {
      await db.rpc('toggle_follow', params: {'p_user': widget.userId});
      await load();
    } catch (e) {
      if (mounted) toast(context, 'غير متاح');
    }
  }

  @override
  Widget build(BuildContext context) {
    final x = u;
    final body = x == null
        ? const Center(child: CircularProgressIndicator(color: gold))
        : ListView(children: [
            const SizedBox(height: 16),
            Center(child: Avatar(x['avatar_url'], r: 46)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text(x['name'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)), const SizedBox(width: 6), VerifiedBadge(x['verified'] == true, s: 20)]),
            if (x['verified'] == true) const Center(child: Text('حساب موثّق', style: TextStyle(color: Color(0xFF1D9BF0), fontSize: 12))),
            Center(child: Text('رقم الحساب: ${x['special_id'] ?? x['public_id']}', style: const TextStyle(color: Colors.black54))),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Column(children: [Text('$followers', style: const TextStyle(fontWeight: FontWeight.bold)), const Text('متابِع')]),
              Column(children: [Text('$following', style: const TextStyle(fontWeight: FontWeight.bold)), const Text('يتابع')]),
            ]),
            Padding(
              padding: const EdgeInsets.all(16),
              child: mine
                  ? Column(children: [
                      ListTile(leading: const Icon(Icons.chat, color: gold), title: const Text('الرسائل'), onTap: () => pushPage(context, const ConversationsPage())),
                      ListTile(leading: const Icon(Icons.groups, color: gold), title: const Text('المجموعات'), onTap: () => pushPage(context, const GroupsPage())),
                      ListTile(leading: const Icon(Icons.flag_circle, color: gold), title: const Text('الصفحات'), onTap: () => pushPage(context, const PagesPage())),
                      ListTile(leading: const Icon(Icons.campaign, color: gold), title: const Text('إعلان ممول'), onTap: () => pushPage(context, const AdRequestPage())),
                      ListTile(leading: const Icon(Icons.support_agent, color: gold), title: const Text('خدمة العملاء وطلب التوثيق'), onTap: () => pushPage(context, const SupportPage())),
                      if (myRole == 'owner' || myRole == 'admin') ListTile(leading: const Icon(Icons.dashboard, color: gold), title: const Text('لوحة التحكم'), onTap: () => pushPage(context, const DashboardPage())),
                      OutlinedButton(onPressed: () => db.auth.signOut(), child: const Text('تسجيل الخروج')),
                    ])
                  : isFollowing
                      ? OutlinedButton(onPressed: follow, child: const Text('إلغاء المتابعة'))
                      : FilledButton(onPressed: follow, child: const Text('متابعة')),
            ),
            if (!mine) Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OutlinedButton.icon(onPressed: () => pushPage(context, ChatPage(otherId: widget.userId)), icon: const Icon(Icons.chat_bubble_outline, color: gold), label: const Text('مراسلة')),
            ),
            const Divider(),
            SizedBox(height: 700, child: FeedPage(userId: widget.userId)),
          ]);
    if (widget.standalone) {
      return Directionality(textDirection: TextDirection.rtl, child: Scaffold(appBar: AppBar(title: const Text('الحساب'), actions: [UserMenu(userId: widget.userId, publicId: x?['public_id'] as int?, onChanged: load)]), body: body));
    }
    return body;
  }
}
