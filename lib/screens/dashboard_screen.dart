import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import '../models/helpers.dart';
import '../services/offline_service.dart';
import 'source_selection_screen.dart';
import 'history_screen.dart';
import 'profile_screen.dart';
import 'login_screen.dart';
import 'package:http/http.dart' as http;

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with WidgetsBindingObserver {
  Map<String, dynamic> profile = {};
  List<dynamic> records = [];
  bool loading = true;
  String? error;
  Timer? syncTimer;
  bool syncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadData();
    syncQueueInBackground();
    syncTimer = Timer.periodic(const Duration(seconds: 30), (_) => syncQueueInBackground());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      syncQueueInBackground();
    }
  }

  Future<void> syncQueueInBackground() async {
    if (syncing) return;
    syncing = true;
    try {
      final before = await getOfflineQueue();
      if (before.isEmpty) return;
      final sent = await syncPendingRecords();
      if (mounted && sent > 0) await loadData(showLoader: false);
    } catch (_) {
    } finally {
      syncing = false;
    }
  }

  Future<void> loadData({bool showLoader = true}) async {
    if (showLoader) setState(() { loading = true; error = null; });
    try {
      final results = await Future.wait([
        apiGet('/profile'),
        apiGet('/pencatatan/riwayat'),
      ]);
      final user = results[0]['user'];
      final historyResponse = results[1];
      final dynamic history = historyResponse['data'] ??
          historyResponse['riwayat'] ?? historyResponse['pencatatan'] ?? [];
      final pending = await getOfflineQueue();
      
      final serverIds = (history is List) 
          ? history.whereType<Map>().map((e) => e['id']?.toString()).whereType<String>().toSet() 
          : <String>{};
      
      final pendingForDisplay = pending
          .where((item) => !serverIds.contains(item['local_id']?.toString()))
          .map((item) => <String, dynamic>{
            ...item,
            'id': item['local_id'],
            'status_sinkronisasi': 'Tertunda (offline)',
          }).toList();
          
      if (!mounted) return;
      setState(() {
        profile = user is Map ? Map<String, dynamic>.from(user) : {};
        records = [...pendingForDisplay, ...(history is List ? history : [])];
        loading = false;
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_data', jsonEncode(profile));
    } catch (e) {
      if (!mounted) return;
      final pending = await getOfflineQueue();
      setState(() {
        loading = false;
        error = e.toString();
        records = pending.map((e) => <String, dynamic>{
          ...e, 'id': e['local_id'], 'status_sinkronisasi': 'Tertunda (offline)',
        }).toList();
      });
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('user_data');
      if (raw != null) {
        try {
          final cachedProfile = Map<String, dynamic>.from(jsonDecode(raw));
          if (mounted) setState(() => profile = cachedProfile);
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    syncTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> logout() async {
    final token = await readToken();
    try {
      if (token != null) {
        await http.post( // Perlu import http
          Uri.parse('$baseUrl/logout'),
          headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 12));
      }
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('user_data');
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context, MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false,
    );
  }

  void open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page))
      .then((_) => loadData());
  }

  @override
  Widget build(BuildContext context) {
    final name = profile['name']?.toString() ?? 'Petugas';
    final sourceList = profile['akses_sumber'] is List
        ? profile['akses_sumber'] as List : [];
    final sourceName = sourceList.isNotEmpty && sourceList.first is Map
        ? (sourceList.first['nm_sumber']?.toString() ?? '-') : '-';
    final pendingCount = records.where((item) {
      if (item is! Map) return false;
      final status = item['status_sinkronisasi']?.toString().toLowerCase() ?? '';
      return status.contains('tertunda') || status.contains('offline');
    }).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Petugas'),
        actions: [
          IconButton(
            tooltip: 'Sinkronkan data tertunda',
            onPressed: syncQueueInBackground,
            icon: const Icon(Icons.sync_rounded),
          ),
          IconButton(onPressed: () => open(const ProfileScreen()), icon: const Icon(Icons.account_circle_outlined)),
          IconButton(onPressed: logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: RefreshIndicator(
          onRefresh: loadData,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (loading)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(minHeight: 3),
              ),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF087F80), Color(0xFF173F49)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [BoxShadow(color: darkColor.withValues(alpha: .14),
                  blurRadius: 18, offset: const Offset(0, 8))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.waving_hand_rounded, color: Color(0xFFFFD166), size: 19),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('SELAMAT BERTUGAS!',
                    style: TextStyle(color: Colors.white70, fontSize: 12,
                      fontWeight: FontWeight.w800, letterSpacing: 1.1))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(30)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.verified_rounded, color: Color(0xFF9BE7D9), size: 14),
                      SizedBox(width: 5),
                      Text('PETUGAS', style: TextStyle(color: Colors.white,
                        fontSize: 10, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white,
                    fontSize: 25, fontWeight: FontWeight.w900, height: 1.1)),
                const SizedBox(height: 8),
                Text('Siap melakukan pencatatan meter hari ini?',
                  style: TextStyle(color: Colors.white.withValues(alpha: .82), fontSize: 12)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: Colors.white.withValues(alpha: .16))),
                  child: Row(children: [
                    const Icon(Icons.water_drop_rounded, color: Colors.white, size: 17),
                    const SizedBox(width: 8),
                    Expanded(child: Text(sourceName, maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12,
                        fontWeight: FontWeight.w600))),
                    const Icon(Icons.location_on_outlined, color: Colors.white70, size: 15),
                  ]),
                ),
              ]),
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Text('Info server: $error', style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: _stat('Total pencatatan', '${records.length}',
                Icons.receipt_long_rounded)),
              const SizedBox(width: 10),
              Expanded(child: _stat('Sumber aktif', '${sourceList.length}',
                Icons.water_drop_rounded)),
            ]),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: pendingCount > 0 ? const Color(0xFFFFF5E6) : const Color(0xFFE8F6F2),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: pendingCount > 0
                  ? const Color(0xFFFFD99B) : const Color(0xFFCBE9DF)),
              ),
              child: Row(children: [
                Container(width: 42, height: 42,
                  decoration: BoxDecoration(
                    color: pendingCount > 0 ? const Color(0xFFFFE6BE) : const Color(0xFFD5EFE6),
                    borderRadius: BorderRadius.circular(13)),
                  child: Icon(pendingCount > 0 ? Icons.cloud_upload_outlined
                    : Icons.cloud_done_rounded,
                    color: pendingCount > 0 ? const Color(0xFFAD6900) : const Color(0xFF16866F)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(pendingCount > 0 ? '$pendingCount data menunggu sinkronisasi'
                    : 'Semua data sudah tersinkron',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: darkColor)),
                  const SizedBox(height: 3),
                  Text(
                    pendingCount > 0
                      ? (lastSyncError == null
                          ? 'Aplikasi akan mencoba mengirim ulang otomatis.'
                          : 'Gagal mengirim: $lastSyncError')
                      : 'Data pencatatan tersimpan pada server.',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Color(0xFF718487)),
                  ),
                ])),
                if (pendingCount > 0)
                  IconButton(
                    tooltip: 'Sinkronkan sekarang',
                    onPressed: syncing ? null : syncQueueInBackground,
                    icon: const Icon(Icons.sync_rounded, color: Color(0xFFAD6900)),
                  ),
              ]),
            ),
            const SizedBox(height: 22),
            Row(children: [
              const Expanded(child: Text('Menu Utama',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: darkColor))),
              Text('3 MENU', style: const TextStyle(fontSize: 10,
                color: Color(0xFF829496), fontWeight: FontWeight.w800, letterSpacing: .8)),
            ]),
            const SizedBox(height: 8),
            Row(
              children: [
                _quickMenu(Icons.add_a_photo_rounded, 'Input Meteran',
                  'Catat angka dan foto meter', () => open(const SourceSelectionScreen())),
                const SizedBox(width: 12),
                _quickMenu(Icons.history_rounded, 'Riwayat',
                  'Lihat pencatatan berdasarkan tanggal', () => open(const HistoryScreen())),
              ],
            ),
            const SizedBox(height: 12),
            _menu(Icons.manage_accounts_rounded, 'Profil Petugas',
              'Edit informasi akun, foto petugas, dan pengaturan server API',
              () => open(const ProfileScreen())),
            const SizedBox(height: 10),
            const Center(child: Text(
              'PERUMDA AIR MINUM TIRTA SAGO • KOTA PAYAKUMBUH',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 9, color: Color(0xFF9AA9AA),
                fontWeight: FontWeight.w700, letterSpacing: .5))),
          ]),
        ),
    );
  }

  Widget _stat(String title, String value, IconData icon) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE2ECEB))),
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFE2F5F1), Color(0xFFF0FAF8)]),
            borderRadius: BorderRadius.circular(13)),
          child: Icon(icon, color: primaryColor, size: 22),
        ),
        const SizedBox(height: 12),
        Text(value, style: const TextStyle(fontSize: 25,
          fontWeight: FontWeight.w900, color: darkColor)),
        const SizedBox(height: 2),
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Color(0xFF718487), fontSize: 11,
            fontWeight: FontWeight.w600)),
      ]),
    ),
  );

  Widget _quickMenu(IconData icon, String title, String subtitle, VoidCallback onTap) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(19),
      child: Container(
        constraints: const BoxConstraints(minHeight: 142),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: const Color(0xFFE2ECEB)),
          boxShadow: [
            BoxShadow(color: darkColor.withValues(alpha: .035),
              blurRadius: 12, offset: const Offset(0, 5)),
          ],
        ),
        height: 142,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 45, height: 45,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0B9C94), Color(0xFF14515D)],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: Colors.white, size: 23),
            ),
            const SizedBox(height: 17),
            Text(title, style: const TextStyle(
              color: darkColor, fontSize: 14, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF718487), fontSize: 10, height: 1.35)),
          ],
        ),
      ),
    ),
  );

  Widget _menu(IconData icon, String title, String subtitle, VoidCallback onTap) => Card(
    elevation: 0,
    margin: const EdgeInsets.symmetric(vertical: 6),
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE2ECEB))),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(children: [
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE0F4EF), Color(0xFFF0FAF8)],
                begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: primaryColor, size: 27),
          ),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800,
              color: darkColor, fontSize: 14)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(fontSize: 11,
              height: 1.35, color: Color(0xFF718487))),
          ])),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_forward_ios_rounded, size: 15, color: primaryColor),
        ]),
      ),
    ),
  );
}