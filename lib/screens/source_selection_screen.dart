import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import '../models/helpers.dart';
import 'source_history_screen.dart';

class SourceSelectionScreen extends StatefulWidget {
  const SourceSelectionScreen({super.key});
  @override
  State<SourceSelectionScreen> createState() => _SourceSelectionScreenState();
}

class _SourceSelectionScreenState extends State<SourceSelectionScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> sources = [];
  static const allowed = ['GU1', 'GU2', 'GC1', 'SBT', 'WBA'];

  String codeOf(Map<String, dynamic> item) {
    final code = (item['kd_sumber'] ?? item['kode_sumber'] ?? item['nm_sumber'] ?? '').toString().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    return allowed.firstWhere((v) => code.contains(v), orElse: () => code);
  }

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final response = await apiGet('/profile');
      final user = response['user'] is Map ? Map<String, dynamic>.from(response['user']) : response;
      final raw = user['akses_sumber'];
      final list = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
      final filtered = list.where((e) => allowed.contains(codeOf(e))).toList();
      if (!mounted) return;
      setState(() { sources = filtered; loading = false; });
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('user_data');
      if (raw != null) {
        try {
          final user = Map<String, dynamic>.from(jsonDecode(raw));
          final list = user['akses_sumber'];
          if (list is List) sources = list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).where((e) => allowed.contains(codeOf(e))).toList();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() { loading = false; error = e.toString(); });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pilih Lokasi Sumber')),
    body: loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('PILIH LOKASI SUMBER', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: darkColor)),
        const SizedBox(height: 6),
        const Text('Pilih sumber untuk melihat riwayat pencatatannya.', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 16),
        if (error != null) Text('Mode cache: $error', style: const TextStyle(color: Colors.deepOrange)),
        if (sources.isEmpty) const Padding(padding: EdgeInsets.only(top: 50), child: Center(child: Text('Daftar sumber GU1, GU2, GC1, SBT, atau WBA belum tersedia pada akses akun.'))),
        ...sources.map((source) {
          final code = codeOf(source);
          final label = source['nm_sumber']?.toString() ?? source['kd_sumber']?.toString() ?? code;
          return Card(elevation: 0, child: ListTile(
            leading: Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFFE4F4F0), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.water_drop_rounded, color: primaryColor)),
            title: Text(code, style: const TextStyle(fontWeight: FontWeight.w900, color: darkColor)),
            subtitle: Text(label), trailing: const Icon(Icons.chevron_right_rounded, color: primaryColor),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SourceHistoryScreen(source: source))),
          ));
        }),
      ]),
    ),
  );
}