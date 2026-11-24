import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/helpers.dart';
import 'dashboard_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool loading = false;
  bool obscure = true;

  Future<void> login() async {
    if (email.text.trim().isEmpty || password.text.isEmpty) {
      showMessage(context, 'Email dan password harus diisi.', error: true);
      return;
    }
    setState(() => loading = true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Accept': 'application/json', 'Content-Type': 'application/json'},
        body: jsonEncode({'email': email.text.trim(), 'password': password.text}),
      ).timeout(const Duration(seconds: 30));

      final dynamic data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map) {
        final token = data['access_token'] ?? data['token'];
        if (token == null || token.toString().isEmpty) {
          throw Exception('Token tidak ditemukan pada respons login.');
        }
        final prefs = await SharedPreferences.getInstance(); // <-- Perlu import
        await prefs.setString('token', token.toString());
        if (data['user'] is Map) {
          await prefs.setString('user_data', jsonEncode(data['user']));
        }
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const DashboardScreen()));
      } else {
        throw Exception(data is Map ? (data['message'] ?? 'Login gagal') : 'Login gagal');
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Login gagal: $e', error: true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF2F7F7),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 30, 24, 34),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF087F80), Color(0xFF14515D)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [BoxShadow(color: darkColor.withValues(alpha: .18), blurRadius: 24, offset: const Offset(0, 12))],
                  ),
                  child: Column(
                    children: [
                      Container(width: 86, height: 86, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .15), borderRadius: BorderRadius.circular(26), border: Border.all(color: Colors.white.withValues(alpha: .35))), child: const Icon(Icons.water_drop_rounded, size: 52, color: Colors.white)),
                      const SizedBox(height: 17),
                      const Text('TIRTA SAGO', style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                      const SizedBox(height: 5),
                      const Text('PENCATATAN METER PRODUKSI AIR', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
                      const SizedBox(height: 13),
                      Text('Pencatatan meter dengan kamera dan sinkronisasi offline', textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: .82), fontSize: 13, height: 1.4)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  elevation: 1, margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: Color(0xFFE5EEEE))),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 25, 22, 23),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Selamat Datang!', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: darkColor)),
                        const SizedBox(height: 6),
                        const Text('Silakan masuk menggunakan akun petugas Anda.', style: TextStyle(color: Color(0xFF718487), height: 1.4)),
                        const SizedBox(height: 24),
                        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', hintText: 'Masukkan email terdaftar', prefixIcon: Icon(Icons.alternate_email_rounded))),
                        const SizedBox(height: 15),
                        TextField(controller: password, obscureText: obscure, onSubmitted: (_) => loading ? null : login(), decoration: InputDecoration(labelText: 'Password', hintText: 'Masukkan password', prefixIcon: const Icon(Icons.lock_outline_rounded), suffixIcon: IconButton(onPressed: () => setState(() => obscure = !obscure), icon: Icon(obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded)))),
                        const SizedBox(height: 23),
                        SizedBox(height: 54, child: ElevatedButton(onPressed: loading ? null : login, child: loading ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.login_rounded, size: 20), SizedBox(width: 9), Text('MASUK KE APLIKASI')]))),
                        const SizedBox(height: 17),
                        const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.verified_user_outlined, size: 15, color: primaryColor), SizedBox(width: 6), Text('Akses khusus petugas terdaftar', style: TextStyle(fontSize: 12, color: Color(0xFF718487)))]),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('PERUMDA AIR MINUM TIRTA SAGO • KOTA PAYAKUMBUH', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Color(0xFF849697), fontWeight: FontWeight.w700, letterSpacing: .5)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}