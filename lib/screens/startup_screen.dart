import 'package:flutter/material.dart';
import '../config.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});
  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  late Future<bool> sessionFuture;

  @override
  void initState() {
    super.initState();
    sessionFuture = _hasSession();
  }

  Future<bool> _hasSession() async {
    final token = await readToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: sessionFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return snapshot.data == true 
      ? DashboardScreen() 
      : const LoginScreen();
    },
  );
}