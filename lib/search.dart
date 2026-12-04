import 'package:flutter/material.dart';
import 'core.dart';
import 'profile.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final ctl = TextEditingController();
  List<Map<String, dynamic>> res = [];
  bool busy = false;

  Future<void> go(String q) async {
    q = q.trim();
    if (q.isEmpty) {
      setState(() => res = []);
      return;
    }
    setState(() => busy = true);
    try {
      res = List<Map<String, dynamic>>.from(await db.rpc('search_profiles', params: {'p_q': q}));
    } catch (e) {
      if (mounted) toast(context, 'تعذر البحث');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: ctl,
            textInputAction: TextInputAction.search,
            onSubmitted: go,
            decoration: InputDecoration(hintText: 'ابحث بالاسم أو رقم الحساب', prefixIcon: const Icon(Icons.search, color: gold), suffixIcon: IconButton(icon: const Icon(Icons.arrow_back, color: gold), onPressed: () => go(ctl.text))),
          ),
        ),
        if (busy) const LinearProgressIndicator(color: gold),
        Expanded(
          child: ListView(children: [
            for (final u in res)
              ListTile(
                leading: Avatar(u['avatar_url']),
                title: Row(children: [Flexible(child: Text(u['name'] ?? '', overflow: TextOverflow.ellipsis)), const SizedBox(width: 4), VerifiedBadge(u['verified'] == true)]),
                subtitle: Text('رقم الحساب: ${u['special_id'] ?? u['public_id']}'),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(userId: u['id'], standalone: true))),
              ),
          ]),
        ),
      ]);
}
