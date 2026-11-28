import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
    sessionFuture = _hasValidSession();
  }

  Future<bool> _hasValidSession() async {
    final token = await readToken();
    if (token == null || token.isEmpty) return false;

    final prefs = await SharedPreferences.getInstance();
    final expiryString = prefs.getString('session_expiry');

    if (expiryString == null) {
      // Jika tidak ada waktu kadaluarsa, anggap valid (untuk kompatibilitas data lama)
      return true; 
    }

    final expiryDate = DateTime.tryParse(expiryString);
    if (expiryDate == null) return true;

    if (DateTime.now().isAfter(expiryDate)) {
      // Session sudah lewat 12 jam
      await prefs.remove('token');
      await prefs.remove('user_data');
      await prefs.remove('session_expiry');
      return false;
    }

    return true;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: sessionFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return snapshot.data == true 
      ? const DashboardScreen() 
      : const LoginScreen();
    },
  );
}