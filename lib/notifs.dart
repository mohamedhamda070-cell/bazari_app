import 'dart:async';
import 'package:flutter/material.dart';
import 'core.dart';

class BellButton extends StatefulWidget {
  const BellButton({super.key});
  @override
  State<BellButton> createState() => _BellButtonState();
}

class _BellButtonState extends State<BellButton> {
  int unread = 0;
  Timer? t;
  @override
  void initState() {
    super.initState();
    refresh();
    t = Timer.periodic(const Duration(seconds: 20), (_) => refresh());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    try {
      final seen = await db.from('notifications').select('id').eq('user_id', me).eq('read', false);
      final lastSeen = DateTime.tryParse(_seenAt ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bc = await db.from('notifications').select('id').filter('user_id', 'is', null).gt('created_at', lastSeen.toUtc().toIso8601String());
      if (mounted) setState(() => unread = seen.length + bc.length);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_none)),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotifsPage()));
          refresh();
        },
      );
}

String? _seenAt;

class NotifsPage extends StatefulWidget {
  const NotifsPage({super.key});
  @override
  State<NotifsPage> createState() => _NotifsPageState();
}

class _NotifsPageState extends State<NotifsPage> {
  List<Map<String, dynamic>> items = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      items = List<Map<String, dynamic>>.from(await db.from('notifications').select().order('created_at', ascending: false).limit(80));
      await db.from('notifications').update({'read': true}).eq('user_id', me).eq('read', false);
      _seenAt = DateTime.now().toUtc().toIso8601String();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('الإشعارات')),
          body: items.isEmpty
              ? const Center(child: Text('لا توجد إشعارات'))
              : ListView(children: [
                  for (final n in items)
                    ListTile(
                      leading: Icon(n['user_id'] == null ? Icons.campaign : Icons.notifications, color: gold),
                      title: Text(n['title'] ?? ''),
                      subtitle: (n['body'] ?? '').toString().isEmpty ? null : Text(n['body']),
                    ),
                ]),
        ),
      );
}
