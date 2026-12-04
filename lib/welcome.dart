import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'core.dart';

class WelcomeScreen extends StatefulWidget {
  final VoidCallback onDone;
  const WelcomeScreen({super.key, required this.onDone});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final player = AudioPlayer();
  bool done = false;
  @override
  void initState() {
    super.initState();
    _play();
    Future.delayed(const Duration(seconds: 8), finish);
  }

  Future<void> _play() async {
    try {
      player.onPlayerComplete.listen((_) => Future.delayed(const Duration(milliseconds: 600), finish));
      await player.play(AssetSource('welcome.wav'));
    } catch (_) {
      Future.delayed(const Duration(seconds: 3), finish);
    }
  }

  void finish() {
    if (done || !mounted) return;
    done = true;
    player.dispose();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: GestureDetector(
            onTap: finish,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ivory, ivory2])),
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: gold.withOpacity(.4), blurRadius: 30, offset: const Offset(0, 12))]),
                  child: ClipOval(child: Image.asset('assets/icon.png', fit: BoxFit.cover)),
                ),
                const SizedBox(height: 28),
                const Text('أهلاً بكم في بازاري', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: gold)),
                const SizedBox(height: 14),
                const Text('برنامج عربي تأسس ليساعد أصحاب المشاريع الصغيرة يوصلوا للمستقبل', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, height: 1.6, color: ink)),
                const SizedBox(height: 30),
                const Text('اضغط للمتابعة', style: TextStyle(color: Colors.black38, fontSize: 12)),
              ]),
            ),
          ),
        ),
      );
}
