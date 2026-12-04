import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';

/// 3-dot menu for another user's profile / post.
class UserMenu extends StatelessWidget {
  final String userId;
  final int? publicId;
  final String? postId;
  final VoidCallback? onChanged;
  const UserMenu({super.key, required this.userId, this.publicId, this.postId, this.onChanged});

  Future<void> run(BuildContext c, String v) async {
    try {
      switch (v) {
        case 'follow':
          await db.rpc('toggle_follow', params: {'p_user': userId});
          if (c.mounted) toast(c, 'تم');
          break;
        case 'friend':
          await db.rpc('send_friend_request', params: {'p_user': userId});
          if (c.mounted) toast(c, 'تم إرسال طلب الصداقة');
          break;
        case 'copy':
          await Clipboard.setData(ClipboardData(text: 'bazari://user/${publicId ?? userId}'));
          if (c.mounted) toast(c, 'تم نسخ رابط الحساب');
          break;
        case 'repost':
          if (postId != null) await db.rpc('repost', params: {'p_post': postId});
          if (c.mounted) toast(c, 'تمت إعادة النشر على صفحتك');
          break;
        case 'report':
          final ctl = TextEditingController();
          final ok = await showDialog<bool>(
              context: c,
              builder: (_) => Directionality(
                  textDirection: TextDirection.rtl,
                  child: AlertDialog(
                    title: const Text('إبلاغ للإدارة'),
                    content: TextField(controller: ctl, maxLines: 3, decoration: const InputDecoration(hintText: 'سبب البلاغ')),
                    actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('إرسال'))],
                  )));
          if (ok == true) {
            await db.rpc('report_target', params: {'p_user': userId, 'p_post': postId, 'p_reason': ctl.text.trim()});
            if (c.mounted) toast(c, 'تم إرسال البلاغ للإدارة');
          }
          break;
        case 'block':
          if (await confirm(c, 'سيتم حظر هذا الحساب ولن يظهر لك ولن يستطيع مراسلتك. متأكد؟', ok: 'حظر')) {
            await db.rpc('block_user', params: {'p_user': userId});
            if (c.mounted) toast(c, 'تم الحظر');
          }
          break;
      }
      onChanged?.call();
    } catch (_) {
      if (c.mounted) toast(c, 'غير متاح');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (userId == me) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      onSelected: (v) => run(context, v),
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'follow', child: ListTile(leading: Icon(Icons.person_add_alt, color: gold), title: Text('متابعة / إلغاء المتابعة'))),
        const PopupMenuItem(value: 'friend', child: ListTile(leading: Icon(Icons.people, color: gold), title: Text('إضافة صديق'))),
        if (postId != null) const PopupMenuItem(value: 'repost', child: ListTile(leading: Icon(Icons.repeat, color: gold), title: Text('إعادة نشر'))),
        const PopupMenuItem(value: 'copy', child: ListTile(leading: Icon(Icons.link, color: gold), title: Text('نسخ رابط الحساب'))),
        const PopupMenuItem(value: 'report', child: ListTile(leading: Icon(Icons.flag, color: Colors.orange), title: Text('إبلاغ للإدارة'))),
        const PopupMenuItem(value: 'block', child: ListTile(leading: Icon(Icons.block, color: Colors.red), title: Text('حظر'))),
      ],
    );
  }
}
