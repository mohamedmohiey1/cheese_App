import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // لازم عشان kIsWeb
import '../main.dart'; // AuthGate

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _opacity = Tween(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    _controller.forward();

    Timer(const Duration(milliseconds: 1300), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AuthGate()),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // لو الويب، نعرض صفحة بسيطة بدون السبلاش الطويل
    if (kIsWeb) {
      return const Scaffold(
        body: Center(
          child: Text(
            "Welcome",
            style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    // للموبايل
    return Scaffold(
      body: AnimatedBuilder(
        animation: _controller,
        builder: (_, child) {
          return Opacity(
            opacity: _opacity.value,
            child: child,
          );
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final boxFit = constraints.maxWidth > 800
                ? BoxFit.contain
                : BoxFit.cover;

            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                image: DecorationImage(
                  image: const AssetImage('assets/images/logo.jpeg'),
                  fit: boxFit,
                  alignment: Alignment.center,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}