import 'package:flutter/material.dart';
import 'core.dart';
import 'feed.dart';
import 'search.dart';
import 'newpost.dart';
import 'profile.dart';
import 'notifs.dart';
import 'chat.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;
  final feedKey = GlobalKey<FeedPageState>();
  @override
  void initState() {
    super.initState();
    loadMyRole().then((_) {
      if (mounted) setState(() {});
    });
    db.rpc('mark_delivered');
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      FeedPage(key: feedKey),
      const SearchPage(),
      const SizedBox.shrink(),
      ProfilePage(userId: me),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('بازاري', style: TextStyle(fontWeight: FontWeight.bold, color: gold)),
          actions: [
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () => setState(() => tab = 1),
            ),
            IconButton(icon: const Icon(Icons.chat_bubble_outline), onPressed: () => pushPage(context, const ConversationsPage())),
            const BellButton(),
          ],
        ),
        body: IndexedStack(index: tab == 2 ? 0 : tab, children: pages),
        bottomNavigationBar: NavigationBar(
          backgroundColor: Colors.white,
          indicatorColor: goldLight.withOpacity(.5),
          selectedIndex: tab,
          onDestinationSelected: (i) async {
            if (i == 2) {
              final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const NewPostPage()));
              if (ok == true) {
                setState(() => tab = 0);
                feedKey.currentState?.reload();
              }
              return;
            }
            setState(() => tab = i);
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: gold), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(Icons.search), label: 'بحث'),
            NavigationDestination(icon: Icon(Icons.add_circle_outline), selectedIcon: Icon(Icons.add_circle, color: gold), label: 'منشور'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: gold), label: 'حسابي'),
          ],
        ),
      ),
    );
  }
}
