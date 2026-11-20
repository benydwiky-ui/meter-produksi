import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Alamat API dapat diubah dari halaman Profil > Pengaturan Server.
String baseUrl = 'http://172.18.10.58:8000/api';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  baseUrl = prefs.getString('api_base_url') ?? baseUrl;
  runApp(const PetugasApp());
}

const Color primaryColor = Color(0xFF008F89);
const Color darkColor = Color(0xFF173F49);
const Color pageColor = Color(0xFFF3F6F7);

class PetugasApp extends StatelessWidget {
  const PetugasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pencatatan Meter Produksi Air',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          primary: primaryColor,
          secondary: const Color(0xFF39B7AE),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFFF2F7F7),
        appBarTheme: const AppBarTheme(
          backgroundColor: darkColor,
          foregroundColor: Colors.white,
          centerTitle: false,
          elevation: 0,
          titleTextStyle: TextStyle(
            color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700,
          ),
          iconTheme: IconThemeData(color: Colors.white),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 2,
          shadowColor: const Color(0xFF173F49).withValues(alpha: 0.08),
          margin: const EdgeInsets.symmetric(vertical: 7),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE7EEEE)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF7FAFA),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
          labelStyle: const TextStyle(color: Color(0xFF637A7D)),
          prefixIconColor: primaryColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFFE1EAEA)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: primaryColor, width: 1.7),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size(0, 52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: .3),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: primaryColor,
            side: const BorderSide(color: primaryColor),
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      home: const StartupScreen(),
    );
  }
}

Future<String?> readToken() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('token');
}

Future<List<Map<String, dynamic>>> apiGetList(String path) async {
  final token = await readToken();
  final response = await http.get(
    Uri.parse('$baseUrl$path'),
    headers: {
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    },
  ).timeout(const Duration(seconds: 30));

  dynamic body;
  try {
    body = jsonDecode(response.body);
  } catch (_) {
    throw Exception('Respons $path bukan JSON yang valid.');
  }

  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception(body is Map
        ? (body['message'] ?? response.body)
        : response.body);
  }

  dynamic rows = body;
  if (body is Map) {
    rows = body['data'] ?? body['master_meteran'] ?? body['meteran'] ?? [];
  }

  if (rows is! List) {
    throw Exception('Format daftar $path tidak sesuai. Server harus mengirim array data.');
  }

  return rows
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

Future<Map<String, dynamic>> apiGet(String path) async {
  final token = await readToken();
  final response = await http.get(
    Uri.parse('$baseUrl$path'),
    headers: {
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    },
  ).timeout(const Duration(seconds: 30));

  final dynamic body = jsonDecode(response.body);
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception(body is Map ? (body['message'] ?? response.body) : response.body);
  }
  if (body is Map<String, dynamic>) return body;
  throw Exception('Format respons server tidak sesuai.');
}

String? resolveFkPetugasSumber(Map<String, dynamic> user) {
  final directKeys = [
    'fk_petugas_sumber',
    'kd_petugas_sumber',
    'kode_petugas_sumber',
  ];

  for (final key in directKeys) {
    final value = user[key];
    if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString().trim();
    }
  }

  final relation = user['petugas_sumber'];
  if (relation is Map) {
    for (final key in [
      'fk_petugas_sumber',
      'kd_petugas_sumber',
      'kode_petugas_sumber',
      'kd_sumber',
    ]) {
      final value = relation[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
  }

  final aksesSumber = user['akses_sumber'];
  if (aksesSumber is List) {
    for (final item in aksesSumber.whereType<Map>()) {
      for (final key in [
        'fk_petugas_sumber',
        'kd_petugas_sumber',
        'kode_petugas_sumber',
        'kd_sumber',
      ]) {
        final value = item[key];
        if (value != null && value.toString().trim().isNotEmpty) {
          return value.toString().trim();
        }
      }
    }
  }

  return null;
}

String formatDate(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return '-';
  const months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

void showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
    ),
  );
}

// PENYIMPANAN LOKAL UNTUK MODE OFFLINE
const String offlineQueueKey = 'pencatatan_offline_queue';

// Menyimpan alasan terakhir pengiriman ke server gagal agar mudah diperiksa.
String? lastSyncError;

Future<List<Map<String, dynamic>>> getOfflineQueue() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(offlineQueueKey);
  if (raw == null || raw.isEmpty) return [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
  } catch (_) {}
  return [];
}

Future<void> saveOfflineQueue(List<Map<String, dynamic>> queue) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(offlineQueueKey, jsonEncode(queue));
}

Future<void> addOfflineRecord(Map<String, dynamic> record) async {
  final queue = await getOfflineQueue();
  queue.add(record);
  await saveOfflineQueue(queue);
}

// Mengirim satu catatan beserta foto ke Laravel.
Future<void> sendRecordToServer(Map<String, dynamic> record) async {
  final token = await readToken();
  if (token == null || token.isEmpty) {
    throw Exception('Sesi login tidak ditemukan. Login kembali untuk sinkronisasi.');
  }
  final prefs = await SharedPreferences.getInstance();
  final rawUser = prefs.getString('user_data');
  if (record['owner_email'] != null && rawUser != null) {
    try {
      final currentUser = jsonDecode(rawUser);
      final currentEmail = currentUser is Map ? currentUser['email']?.toString() : null;
      if (currentEmail != null && currentEmail != record['owner_email'].toString()) {
        throw Exception('Antrean ini dibuat oleh akun petugas lain. Login dengan akun asal untuk sinkronisasi.');
      }
    } catch (e) {
      if (e.toString().contains('Antrean ini dibuat')) rethrow;
    }
  }
  final imageBytes = base64Decode(record['foto_base64'].toString());
  final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/pencatatan/sync'));
  request.headers.addAll({
    'Accept': 'application/json',
    'Authorization': 'Bearer $token',
  });
  request.fields['fk_petugas_sumber'] = record['fk_petugas_sumber'].toString();
  request.fields['fk_n_engine'] = record['fk_n_engine'].toString();
  request.fields['m3_awal'] = record['m3_awal'].toString();
  request.fields['m3_akhir'] = record['m3_akhir'].toString();
  request.fields['m3_angkat'] = (record['m3_angkat'] ?? record['m3_angkut'] ?? 0).toString();
  request.fields['tgl_baca_meter'] = record['tgl_baca_meter'].toString();
  request.files.add(http.MultipartFile.fromBytes(
    'foto_meteran', imageBytes,
    filename: (record['foto_nama'] ?? 'foto_meteran.jpg').toString(),
  ));
  final streamed = await request.send().timeout(const Duration(seconds: 60));
  final response = await http.Response.fromStream(streamed);
  if (response.statusCode != 200 && response.statusCode != 201) {
    dynamic body;
    try { body = jsonDecode(response.body); } catch (_) { body = response.body; }
    final message = body is Map ? (body['message'] ?? response.body) : response.body;
    throw Exception('HTTP ${response.statusCode}: $message');
  }
}

Future<int> syncPendingRecords() async {
  final queue = await getOfflineQueue();
  if (queue.isEmpty) return 0;
  final remaining = <Map<String, dynamic>>[];
  int sent = 0;
  for (final record in queue) {
    try {
      await sendRecordToServer(record);
      sent++;
    } catch (e) {
      lastSyncError = e.toString();
      remaining.add(record);
    }
  }
  await saveOfflineQueue(remaining);
  if (remaining.isEmpty) lastSyncError = null;
  return sent;
}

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
      return snapshot.data == true ? const DashboardScreen() : const LoginScreen();
    },
  );
}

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
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': email.text.trim(),
          'password': password.text,
        }),
      ).timeout(const Duration(seconds: 30));

      final dynamic data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map) {
        final token = data['access_token'] ?? data['token'];
        if (token == null || token.toString().isEmpty) {
          throw Exception('Token tidak ditemukan pada respons login.');
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', token.toString());
        if (data['user'] is Map) {
          await prefs.setString('user_data', jsonEncode(data['user']));
        }
        if (!mounted) return;
        Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const DashboardScreen()),
        );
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
                    gradient: const LinearGradient(
                      colors: [Color(0xFF087F80), Color(0xFF14515D)],
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(color: darkColor.withValues(alpha: .18),
                        blurRadius: 24, offset: const Offset(0, 12)),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 86, height: 86,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .15),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: Colors.white.withValues(alpha: .35)),
                        ),
                        child: const Icon(Icons.water_drop_rounded,
                          size: 52, color: Colors.white),
                      ),
                      const SizedBox(height: 17),
                      const Text('TIRTA SAGO',
                        style: TextStyle(color: Colors.white, fontSize: 25,
                          fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                      const SizedBox(height: 5),
                      const Text('PENCATATAN METER PRODUKSI AIR',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 12,
                          fontWeight: FontWeight.w700, letterSpacing: 1.1)),
                      const SizedBox(height: 13),
                      Text('Pencatatan meter dengan kamera dan sinkronisasi offline',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white.withValues(alpha: .82),
                          fontSize: 13, height: 1.4)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  elevation: 1,
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: const BorderSide(color: Color(0xFFE5EEEE)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 25, 22, 23),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Selamat Datang!',
                          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800,
                            color: darkColor)),
                        const SizedBox(height: 6),
                        const Text('Silakan masuk menggunakan akun petugas Anda.',
                          style: TextStyle(color: Color(0xFF718487), height: 1.4)),
                        const SizedBox(height: 24),
                        TextField(
                          controller: email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            hintText: 'Masukkan email terdaftar',
                            prefixIcon: Icon(Icons.alternate_email_rounded),
                          ),
                        ),
                        const SizedBox(height: 15),
                        TextField(
                          controller: password,
                          obscureText: obscure,
                          onSubmitted: (_) => loading ? null : login(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            hintText: 'Masukkan password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => obscure = !obscure),
                              icon: Icon(obscure
                                ? Icons.visibility_rounded
                                : Icons.visibility_off_rounded),
                            ),
                          ),
                        ),
                        const SizedBox(height: 23),
                        SizedBox(
                          height: 54,
                          child: ElevatedButton(
                            onPressed: loading ? null : login,
                            child: loading
                              ? const SizedBox(width: 22, height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5, color: Colors.white))
                              : const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.login_rounded, size: 20),
                                    SizedBox(width: 9),
                                    Text('MASUK KE APLIKASI'),
                                  ],
                                ),
                          ),
                        ),
                        const SizedBox(height: 17),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.verified_user_outlined,
                              size: 15, color: primaryColor),
                            SizedBox(width: 6),
                            Text('Akses khusus petugas terdaftar',
                              style: TextStyle(fontSize: 12, color: Color(0xFF718487))),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('PERUMDA AIR MINUM TIRTA SAGO • KOTA PAYAKUMBUH',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: Color(0xFF849697),
                    fontWeight: FontWeight.w700, letterSpacing: .5)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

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
      
      // Filter: Hanya tampilkan data lokal yang BENAR-BENAR belum terkirim ke server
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
        await http.post(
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

class SourceHistoryScreen extends StatefulWidget {
  final Map<String, dynamic> source;
  const SourceHistoryScreen({super.key, required this.source});
  @override
  State<SourceHistoryScreen> createState() => _SourceHistoryScreenState();
}

class _SourceHistoryScreenState extends State<SourceHistoryScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> records = [];
  String get sourceName => (widget.source['nm_sumber'] ?? widget.source['kd_sumber'] ?? '').toString();
  String get sourceId => (widget.source['id_sumber'] ?? '').toString();

      bool belongs(Map<String, dynamic> item) {
    // Ambil kode sumber dari halaman yang sedang dibuka (misal: GU2, GC1)
    final sourceKd = (widget.source['kd_sumber'] ?? '').toString().toUpperCase();
    final sourceNm = (widget.source['nm_sumber'] ?? '').toString().toLowerCase();

    // Ambil data dari item riwayat
    final itemKdSumber = (item['kd_sumber'] ?? '').toString().toUpperCase();
    final itemNmSumber = (item['nm_sumber'] ?? '').toString().toLowerCase();
    
    // Jika data dari API sudah memiliki kd_sumber / nm_sumber, cocokkan langsung
    if (itemKdSumber.isNotEmpty && itemKdSumber == sourceKd) return true;
    if (itemNmSumber.isNotEmpty && itemNmSumber == sourceNm) return true;

    // Trik Cadangan (Fallback): Jika di data riwayat tidak ada kd_sumber,
    // kita cocokkan berdasarkan meteran yang terhubung ke sumber tersebut.
    
    // Di sumber GU2 (Sumber Utama 2), meternya adalah ID 6, 7, 8, 9
    if (sourceKd == 'GU2' && ['6', '7', '8', '9'].contains(item['fk_n_engine']?.toString())) {
      return true;
    }
    // Di sumber GC1 (Sumber Cadangan 1), meternya adalah ID 10, 11
    if (sourceKd == 'GC1' && ['10', '11'].contains(item['fk_n_engine']?.toString())) {
      return true;
    }
    // Di sumber SBT (Sbr. Batang Tabik), meternya adalah ID 12
    if (sourceKd == 'SBT' && ['12'].contains(item['fk_n_engine']?.toString())) {
      return true;
    }
    // Di sumber WBA (WTP. Batang Agam), meternya adalah ID 13
    if (sourceKd == 'WBA' && ['13'].contains(item['fk_n_engine']?.toString())) {
      return true;
    }

    return false;
  }

  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final response = await apiGet('/pencatatan/riwayat');
      final raw = response['data'] ?? response['riwayat'] ?? response['pencatatan'] ?? [];
      final pending = await getOfflineQueue();
      final all = <Map<String, dynamic>>[
        ...pending.map((e) => {...e, 'id': e['local_id'], 'status_sinkronisasi': 'Tertunda (offline)'}),
        if (raw is List) ...raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      ];
      final filtered = all.where(belongs).toList()..sort((a,b) {
        final da = DateTime.tryParse(a['tgl_baca_meter']?.toString() ?? '') ?? DateTime(1970);
        final db = DateTime.tryParse(b['tgl_baca_meter']?.toString() ?? '') ?? DateTime(1970);
        return db.compareTo(da);
      });
      if (!mounted) return;
      setState(() { records = filtered; loading = false; });
    } catch (e) {
      final pending = await getOfflineQueue();
      if (!mounted) return;
      setState(() { error = e.toString(); records = pending.where(belongs).toList()..sort((a,b) => (DateTime.tryParse(b['tgl_baca_meter']?.toString() ?? '') ?? DateTime(1970)).compareTo(DateTime.tryParse(a['tgl_baca_meter']?.toString() ?? '') ?? DateTime(1970))); loading = false; });
    }
  }

  String monthLabel(DateTime d) { const m = ['Januari','Februari','Maret','April','Mei','Juni','Juli','Agustus','September','Oktober','November','Desember']; return '${m[d.month-1]} ${d.year}'; }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final item in records) {
      final d = DateTime.tryParse(item['tgl_baca_meter']?.toString() ?? '')?.toLocal() ?? DateTime(1970);
      groups.putIfAbsent(monthLabel(d), () => []).add(item);
    }
    return Scaffold(
      appBar: AppBar(title: Text('Riwayat $sourceName'), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
      body: loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(14,14,14,100), children: [
        if (error != null) Card(color: const Color(0xFFFFF3E0), child: Padding(padding: const EdgeInsets.all(12), child: Text('Server tidak terhubung. Menampilkan antrean offline jika tersedia. $error'))),
        if (records.isEmpty) const Padding(padding: EdgeInsets.only(top: 100), child: Center(child: Text('Belum ada riwayat pencatatan untuk sumber ini.'))),
        ...groups.entries.map((group) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 12,bottom: 6), child: Text(group.key.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900, color: primaryColor, letterSpacing: .7))),
          ...group.value.map((item) {
            final d = DateTime.tryParse(item['tgl_baca_meter']?.toString() ?? '')?.toLocal() ?? DateTime(1970);
            return Card(elevation: 0, child: ListTile(
              leading: const CircleAvatar(backgroundColor: Color(0xFFE6F4F1), child: Icon(Icons.speed, color: primaryColor)),
              title: Text('${d.day} ${monthLabel(d)}', style: const TextStyle(fontWeight: FontWeight.w800, color: darkColor)),
              subtitle: Text('Meter ${item['no_meteran'] ?? item['fk_n_engine'] ?? '-'}  •  Awal ${item['m3_awal'] ?? '-'}  •  Akhir ${item['m3_akhir'] ?? '-'}\nM3 Angkat ${item['m3_angkat'] ?? '-'}'),
              isThreeLine: true, trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecordDetailScreen(record: item))),
            ));
          }),
        ])),
      ])),
      bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16,8,16,12), child: SizedBox(height: 52, child: ElevatedButton.icon(
        onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => FormInputScreen(initialSource: widget.source))); await load(); },
        icon: const Icon(Icons.add), label: const Text('TAMBAH PENCATATAN'),
      )))),
    );
  }
}

class FormInputScreen extends StatefulWidget {
  final Map<String, dynamic>? initialSource;
  const FormInputScreen({super.key, this.initialSource});
  @override
  State<FormInputScreen> createState() => _FormInputScreenState();
}

class _FormInputScreenState extends State<FormInputScreen> {
  final awal = TextEditingController();
  final akhir = TextEditingController();
  final angkut = TextEditingController();
  final pakai = TextEditingController();
  final picker = ImagePicker();

  List<Map<String, dynamic>> sumber = [];
  Map<String, dynamic>? selectedSource;
  
  int? fkMeteranInduk; // ID meteran yang dipilih
  String? noMeteran;   // Nomor meteran untuk tampilan
  Map<String, dynamic>? selectedMeteran;
  List<Map<String, dynamic>> meteranTersedia = [];
  bool loadingMeteran = false;
  String? fkPetugasSumber;

  XFile? photo;
  Uint8List? photoBytes;
  bool loadingProfile = true;
  bool saving = false;
  DateTime selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    awal.addListener(calculate);
    akhir.addListener(calculate);
    angkut.addListener(calculate);
    loadSources();
  }

  Future<void> loadSources() async {
    try {
      final response = await apiGet('/profile');
      final user = response['user'] is Map
          ? Map<String, dynamic>.from(response['user'])
          : <String, dynamic>{};

      final dynamic list = user['akses_sumber'];
      final items = list is List
          ? list.whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];

      final resolvedPetugasSumber = resolveFkPetugasSumber(widget.initialSource ?? user) ?? resolveFkPetugasSumber(user);

      if (!mounted) return;
      setState(() {
        sumber = items;
        if (widget.initialSource != null) {
          selectedSource = sumber.firstWhere((e) => e['id_sumber']?.toString() == widget.initialSource!['id_sumber']?.toString(), orElse: () => widget.initialSource!);
        } else if (sumber.isNotEmpty) { selectedSource = sumber.first; }
        fkPetugasSumber = resolvedPetugasSumber;
        loadingProfile = false;
      });

      // Setelah sumber air didapat, cari meterannya
      await cariMeteranOtomatis();
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('user_data');
      List<Map<String, dynamic>> cachedSources = [];
      String? cachedFkPetugasSumber;

      if (raw != null) {
        try {
          final cachedUser = Map<String, dynamic>.from(jsonDecode(raw));
          final dynamic cachedList = cachedUser['akses_sumber'];
          if (cachedList is List) {
            cachedSources = cachedList.whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item)).toList();
          }
          cachedFkPetugasSumber = resolveFkPetugasSumber(cachedUser);
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        sumber = cachedSources;
        if (widget.initialSource != null) {
          selectedSource = sumber.firstWhere((e) => e['id_sumber']?.toString() == widget.initialSource!['id_sumber']?.toString(), orElse: () => widget.initialSource!);
        } else if (sumber.isNotEmpty) { selectedSource = sumber.first; }
        fkPetugasSumber = resolveFkPetugasSumber(widget.initialSource ?? <String, dynamic>{}) ?? cachedFkPetugasSumber;
        loadingProfile = false;
      });

      if (cachedSources.isEmpty) {
        showMessage(
          context,
          'Profil/sumber belum tersedia. Buka aplikasi saat online.',
          error: true,
        );
      }
      
      // Tetap coba cari meteran dari cache
      await cariMeteranOtomatis();
    }
  }

  Future<void> cariMeteranOtomatis() async {
    if (selectedSource == null) return;

    final idSumberTerpilih = selectedSource!['id_sumber']?.toString();
    if (idSumberTerpilih == null || idSumberTerpilih.isEmpty) return;

    setState(() {
      loadingMeteran = true;
      meteranTersedia = [];
      selectedMeteran = null;
      fkMeteranInduk = null;
      noMeteran = null;
    });

    try {
      final items = await apiGetList('/master-meteran');
      final cocok = items
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where((meter) =>
              meter['fk_master_sumber']?.toString() == idSumberTerpilih &&
              meter['id_master_meter_induk'] != null)
          .toList();

      if (!mounted) return;
      setState(() {
        meteranTersedia = cocok;
        if (cocok.isNotEmpty) {
          selectedMeteran = cocok.first;
          fkMeteranInduk = int.tryParse(
            cocok.first['id_master_meter_induk'].toString(),
          );
          noMeteran = cocok.first['no_meteran']?.toString();
        }
        loadingMeteran = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => loadingMeteran = false);
      showMessage(context, 'Gagal memuat daftar meteran: $e', error: true);
    }
  }

    void calculate() {
    final a = double.tryParse(awal.text.trim().replaceAll(',', '.')) ?? 0;
    final b = double.tryParse(akhir.text.trim().replaceAll(',', '.'));
    final c = double.tryParse(angkut.text.trim().replaceAll(',', '.'));

    if (b == null) {
      pakai.text = '';
      return;
    }

    double hasil = 0;
    
    // Jika M3 Angkat diisi (lebih dari 0)
    if (c != null && c > 0) {
      hasil = (c - a) + b;
    } else {
      // Jika M3 Angkat kosong, hitung normal
      hasil = b - a;
    }

    pakai.text = hasil.round().toString();
  }

  Future<void> chooseReadingDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: 'Pilih tanggal pencatatan',
      cancelText: 'BATAL',
      confirmText: 'PILIH',
    );
    if (picked != null && mounted) {
      setState(() => selectedDate = DateTime(
        picked.year, picked.month, picked.day,
        DateTime.now().hour, DateTime.now().minute,
      ));
    }
  }

  Future<void> choosePhoto(ImageSource source) async {
    try {
      final selected = await picker.pickImage(
        source: source,
        imageQuality: 55,
        maxWidth: 1600,
      );
      if (selected == null) return;
      final bytes = await selected.readAsBytes();
      if (!mounted) return;
      setState(() { photo = selected; photoBytes = bytes; });
    } catch (e) {
      if (mounted) showMessage(context, 'Gagal mengambil foto: $e', error: true);
    }
  }

  Future<void> showPhotoOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined, color: primaryColor),
            title: const Text('Ambil Foto dengan Kamera'),
            onTap: () {
              Navigator.pop(sheetContext);
              choosePhoto(ImageSource.camera);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: primaryColor),
            title: const Text('Pilih dari Galeri'),
            onTap: () {
              Navigator.pop(sheetContext);
              choosePhoto(ImageSource.gallery);
            },
          ),
        ]),
      ),
    );
  }

  Future<void> submit() async {
    if (saving) return;
    final a = double.tryParse(awal.text.trim().replaceAll(',', '.'));
    final b = double.tryParse(akhir.text.trim().replaceAll(',', '.'));
    if (selectedSource == null) {
      showMessage(context, 'Pilih sumber air terlebih dahulu.', error: true);
      return;
    }
    if (fkMeteranInduk == null) {
      showMessage(context, 'Meteran untuk sumber air ini belum disetel oleh Admin.', error: true);
      return;
    }
    if (fkPetugasSumber == null || fkPetugasSumber!.isEmpty) {
      showMessage(
        context,
        'Kode fk_petugas_sumber tidak ditemukan pada GET /profile untuk akun ini. Periksa data profil Laravel.',
        error: true,
      );
      return;
    }
    if (a == null || b == null || a < 0 || b < a) {
      showMessage(context, 'Periksa kembali M3 Awal dan M3 Akhir.', error: true);
      return;
    }
    if (photoBytes == null || photo == null) {
      showMessage(context, 'Ambil foto meteran terlebih dahulu.', error: true);
      return;
    }

    setState(() => saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawUser = prefs.getString('user_data');
      String? ownerEmail;
      if (rawUser != null) {
        try {
          final userData = jsonDecode(rawUser);
          if (userData is Map) ownerEmail = userData['email']?.toString();
        } catch (_) {}
      }

      final valAngkut = double.tryParse(angkut.text) ?? 0;
      final valPakai = double.tryParse(pakai.text) ?? 0;
      
      final localRecord = <String, dynamic>{
        'local_id': DateTime.now().microsecondsSinceEpoch.toString(),
        'owner_email': ownerEmail,
        'nm_sumber': selectedSource?['nm_sumber']?.toString() ?? '-',
        'fk_petugas_sumber': fkPetugasSumber,
        'fk_n_engine': fkMeteranInduk, // <--- Otomatis
        'no_meteran': noMeteran,       // <--- Otomatis
        'm3_awal': a.round(),
        'm3_akhir': b.round(),
        'm3_angkat': valAngkut.round(), // Samakan nama field dengan Laravel
        'm3_pakai': valPakai.round(), 
        'tgl_baca_meter': selectedDate.toIso8601String(),
        'foto_nama': photo!.name,
        'foto_base64': base64Encode(photoBytes!),
        'status_sinkronisasi': 'Tertunda',
      };
      await addOfflineRecord(localRecord);

      bool sent = false;
      try {
        await sendRecordToServer(localRecord);
        final queue = await getOfflineQueue();
        queue.removeWhere((item) => item['local_id'] == localRecord['local_id']);
        await saveOfflineQueue(queue);
        sent = true;
      } catch (e) {
        sent = false;
        lastSyncError = e.toString();
      }

      if (!mounted) return;
      showMessage(
        context,
        sent
            ? 'Data berhasil disimpan dan dikirim ke server.'
            : 'Data aman tersimpan di perangkat, tetapi pengiriman gagal: ${lastSyncError ?? "periksa API Laravel"}',
        error: !sent,
      );
      setState(() {
        awal.clear();
        akhir.clear();
        angkut.clear();
        photo = null;
        photoBytes = null;
      });
      // Kembali ke riwayat sumber; halaman riwayat akan memuat data terbaru.
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, 'Gagal menyimpan data offline: $e', error: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    awal.removeListener(calculate);
    akhir.removeListener(calculate);
    angkut.removeListener(calculate);

    awal.dispose();
    akhir.dispose();
    angkut.dispose();
    pakai.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Input Meteran'),
      actions: const [Padding(padding: EdgeInsets.only(right: 16),
        child: Icon(Icons.edit_note_rounded))],
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Row(children: [
                  Icon(Icons.assignment_rounded, color: primaryColor, size: 25),
                  SizedBox(width: 9),
                  Expanded(child: Text('FORM PENCATATAN METER',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800,
                      color: darkColor))),
                ]),
                const SizedBox(height: 8),
                const Text('Lengkapi data pembacaan meter dengan teliti sebelum menyimpan.',
                  style: TextStyle(color: Color(0xFF718487), height: 1.45)),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(color: const Color(0xFFEAF6F3),
                    borderRadius: BorderRadius.circular(14)),
                  child: const Row(children: [
                    Icon(Icons.info_outline_rounded, color: primaryColor, size: 20),
                    SizedBox(width: 9),
                    Expanded(child: Text('Pastikan angka meter dan foto terlihat jelas.',
                      style: TextStyle(fontSize: 12, color: darkColor,
                        fontWeight: FontWeight.w600))),
                  ]),
                ),
                const SizedBox(height: 18),
                
                // Sumber telah dipilih pada halaman Pilih Lokasi Sumber.
                if (loadingProfile)
                  const Center(child: CircularProgressIndicator())
                else
                  InputDecorator(
                    decoration: const InputDecoration(labelText: 'Lokasi Sumber', prefixIcon: Icon(Icons.water_drop_outlined)),
                    child: Text(selectedSource?['nm_sumber']?.toString() ?? selectedSource?['kd_sumber']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.w800, color: darkColor)),
                  ),
                const SizedBox(height: 14),
                // Meter yang ditampilkan hanya milik sumber terpilih.

                
                // Pilihan meteran sesuai sumber air yang dipilih
                if (loadingMeteran)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (meteranTersedia.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1EE),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFF2D5CE)),
                    ),
                    child: const Row(children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
                      SizedBox(width: 9),
                      Expanded(child: Text(
                        'Belum ada meteran yang terdaftar untuk sumber air ini. Hubungi Admin.',
                        style: TextStyle(fontSize: 12, color: darkColor,
                          fontWeight: FontWeight.w600),
                      )),
                    ]),
                  )
                else
                  DropdownButtonFormField<Map<String, dynamic>>(
                    initialValue: selectedMeteran,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Pilih Meteran',
                      prefixIcon: Icon(Icons.speed_rounded),
                    ),
                    items: meteranTersedia.map((meter) {
                      final nomor = meter['no_meteran']?.toString() ?? 'Meteran';
                      final nama = meter['nm_master_meter_induk']?.toString();
                      return DropdownMenuItem<Map<String, dynamic>>(
                        value: meter,
                        child: Text(
                          nama == null || nama.isEmpty ? nomor : '$nomor • $nama',
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: saving ? null : (value) {
                      if (value == null) return;
                      setState(() {
                        selectedMeteran = value;
                        fkMeteranInduk = int.tryParse(
                          value['id_master_meter_induk'].toString(),
                        );
                        noMeteran = value['no_meteran']?.toString();
                      });
                    },
                  ),
                const SizedBox(height: 14),
                
                InkWell(
                  onTap: saving ? null : chooseReadingDate,
                  borderRadius: BorderRadius.circular(15),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tanggal Pencatatan',
                      prefixIcon: Icon(Icons.calendar_month_rounded),
                      suffixIcon: Icon(Icons.arrow_drop_down_rounded),
                    ),
                    child: Text(formatDate(selectedDate.toIso8601String()),
                      style: const TextStyle(color: darkColor, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: TextField(
                    controller: awal,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'M3 Awal', prefixIcon: Icon(Icons.water_outlined)),
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: TextField(
                    controller: akhir,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'M3 Akhir', prefixIcon: Icon(Icons.water)),
                  )),
                ]),
                const SizedBox(height: 14),
                TextField(
                  controller: angkut,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'M3 Angkat (Opsional)',
                    prefixIcon: Icon(Icons.water_damage_outlined),
                    helperText: 'Isi jika ada meteran angkat / pindah lokasi.',
                  ),
                ),
                const SizedBox(height: 14),
                const Row(children: [
                  Icon(Icons.photo_camera_back_rounded, color: primaryColor, size: 21),
                  SizedBox(width: 8),
                  Text('Foto Dokumentasi Meter',
                    style: TextStyle(fontWeight: FontWeight.w800, color: darkColor)),
                  Spacer(),
                  Text('WAJIB', style: TextStyle(fontSize: 10, color: Color(0xFFB45A37),
                    fontWeight: FontWeight.w900, letterSpacing: .7)),
                ]),
                const SizedBox(height: 10),

                TextField(
                  controller: pakai,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'M3 Pakai (Otomatis)',
                    prefixIcon: Icon(Icons.calculate_outlined),
                    helperText: 'Hasil perhitungan otomatis.',
                  ),
                ),
                Container(
                  height: 220,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F7F6),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: const Color(0xFFD9E8E5)),
                  ),
                  child: photoBytes == null
                    ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.add_a_photo_rounded, size: 43, color: primaryColor),
                        SizedBox(height: 9),
                        Text('Belum ada foto meteran',
                          style: TextStyle(color: darkColor, fontWeight: FontWeight.w700)),
                        SizedBox(height: 4),
                        Text('Tekan tombol di bawah untuk mengambil foto',
                          style: TextStyle(color: Color(0xFF718487), fontSize: 11)),
                      ]))
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.memory(photoBytes!, fit: BoxFit.contain)),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: saving ? null : showPhotoOptions,
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(photoBytes == null ? 'AMBIL FOTO / PILIH GALERI' : 'GANTI FOTO METER'),
                ),
                if (photo != null) Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(photo!.name, textAlign: TextAlign.center),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: saving || loadingProfile ? null : submit,
                    style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                    icon: saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.cloud_upload_outlined),
                    label: Text(saving ? 'MENYIMPAN DATA...' : 'SIMPAN PENCATATAN'),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Data disimpan terlebih dahulu di perangkat. Jika offline, data akan menunggu hingga dapat disinkronkan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<dynamic> records = [];
  bool loading = true;
  String? error;

  @override
  void initState() { super.initState(); load(); }

  Future<void> syncNow() async {
    try {
      final sent = await syncPendingRecords();
      if (!mounted) return;
      showMessage(
        context,
        sent > 0
            ? '$sent pencatatan berhasil disinkronkan.'
            : 'Belum ada data yang berhasil dikirim. Periksa koneksi dan server.',
        error: sent == 0,
      );
      await load();
    } catch (e) {
      if (mounted) showMessage(context, 'Sinkronisasi gagal: $e', error: true);
    }
  }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final response = await apiGet('/pencatatan/riwayat');
      final dynamic list = response['data'] ?? response['riwayat'] ?? response['pencatatan'] ?? [];
      final pending = await getOfflineQueue();
      
      // Filter: Hanya tampilkan data lokal yang BENAR-BENAR belum terkirim ke server
      final serverIds = (list is List) 
          ? list.whereType<Map>().map((e) => e['id']?.toString()).whereType<String>().toSet() 
          : <String>{};
          
      final local = pending
          .where((e) => !serverIds.contains(e['local_id']?.toString()))
          .map((e) => <String, dynamic>{
            ...e, 'id': e['local_id'], 'status_sinkronisasi': 'Tertunda (offline)',
          }).toList();
          
      final combined = [...local, ...(list is List ? list : [])];
      combined.sort((a, b) {
        final da = DateTime.tryParse((a is Map ? a['tgl_baca_meter'] : null)?.toString() ?? '') ?? DateTime(1970);
        final db = DateTime.tryParse((b is Map ? b['tgl_baca_meter'] : null)?.toString() ?? '') ?? DateTime(1970);
        return db.compareTo(da);
      });
      if (!mounted) return;
      setState(() { records = combined; loading = false; });
    } catch (e) {
      final pending = await getOfflineQueue();
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString();
        records = pending.map((item) => <String, dynamic>{
          ...item, 'id': item['local_id'], 'status_sinkronisasi': 'Tertunda (offline)',
        }).toList()..sort((a, b) {
          final da = DateTime.tryParse(a['tgl_baca_meter']?.toString() ?? '') ?? DateTime(1970);
          final db = DateTime.tryParse(b['tgl_baca_meter']?.toString() ?? '') ?? DateTime(1970);
          return db.compareTo(da);
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Riwayat Pencatatan'),
      actions: [
        IconButton(
          tooltip: 'Kirim data tertunda',
          onPressed: syncNow,
          icon: const Icon(Icons.sync_rounded),
        ),
        IconButton(onPressed: load, icon: const Icon(Icons.refresh_rounded)),
      ],
    ),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (error != null)
                Card(
                  color: const Color(0xFFFFF4E5),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Server belum dapat dijangkau. Data tertunda tetap tersimpan di perangkat.\n$error',
                      style: const TextStyle(color: Color(0xFF805000)),
                    ),
                  ),
                ),
              if (records.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 150),
                  child: Center(child: Text('Belum ada riwayat pencatatan.')),
                )
              else
                ...records.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value is Map
                      ? Map<String, dynamic>.from(entry.value)
                      : <String, dynamic>{};
                  final status = item['status_sinkronisasi']?.toString() ?? 'Terkirim ke server';
                  final isPending = status.toLowerCase().contains('tertunda') ||
                    status.toLowerCase().contains('offline');
                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                      side: const BorderSide(color: Color(0xFFE2ECEB))),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      leading: Container(width: 45, height: 45,
                        decoration: BoxDecoration(color: const Color(0xFFE7F5F1),
                          borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.receipt_long_rounded, color: primaryColor)),
                      title: Text('Pencatatan ${item['id'] ?? item['fk_n_engine'] ?? (index + 1)}',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: darkColor)),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(formatDate(item['tgl_baca_meter']),
                            style: const TextStyle(fontSize: 11, color: Color(0xFF718487))),
                          const SizedBox(height: 5),
                          Text('Awal ${item['m3_awal'] ?? '-'}  •  Akhir ${item['m3_akhir'] ?? '-'}',
                            style: const TextStyle(fontSize: 11, color: darkColor,
                              fontWeight: FontWeight.w600)),
                          const SizedBox(height: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isPending ? const Color(0xFFFFF1D9) : const Color(0xFFE5F5EF),
                              borderRadius: BorderRadius.circular(20)),
                            child: Text(status, style: TextStyle(fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isPending ? const Color(0xFF9A6200) : const Color(0xFF16866F))),
                          ),
                        ]),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: primaryColor),
                      onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => RecordDetailScreen(record: item))),
                    ),
                  );
                }),
            ],
          ),
        ),
  );
}

class RecordDetailScreen extends StatelessWidget {
  final Map<String, dynamic> record;
  const RecordDetailScreen({super.key, required this.record});

    @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail Pencatatan')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Card(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          _row('ID Pencatatan', record['id']),
          _row('Sumber Air', record['nm_sumber'] ?? record['kd_sumber'] ?? '-'),
          _row('Tanggal Baca', formatDate(record['tgl_baca_meter'])),
          _row('M3 Awal', record['m3_awal']),
          _row('M3 Akhir', record['m3_akhir']),
          _row('M3 Angkat', record['m3_angkat'] ?? record['m3_angkut']),
          _row('Kode Petugas Sumber', record['fk_petugas_sumber']),
          _row('Nomor Engine (Meter ID)', record['fk_n_engine']),
          _row('Status Sinkronisasi', record['status_sinkronisasi'] ?? 'Terkirim ke server'),
        ]),
      )),
      
      const SizedBox(height: 20),
      // ▼▼▼ TAMBAHKAN INI UNTUK DEBUGGING ▼▼▼
      const Text('DEBUG DATA MENTAH:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
      const SizedBox(height: 8),
      Text(
        const JsonEncoder.withIndent('  ').convert(record),
        style: const TextStyle(fontSize: 10, fontFamily: 'monospace'),
      ),
      // ▲▲▲ SAMPAI SINI ▲▲▲
      
      const SizedBox(height: 10),
      const Text('Detail foto mengikuti data yang dikirim dan disimpan oleh server.'),
    ]),
  );

  Widget _row(String label, dynamic value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(color: Colors.black54))),
      const SizedBox(width: 10),
      Flexible(child: Text(value?.toString() ?? '-', textAlign: TextAlign.end,
        style: const TextStyle(fontWeight: FontWeight.w600))),
    ]),
  );
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final emailController = TextEditingController();

  bool loading = true;
  bool saving = false;
  String? profileError;
  int totalRecords = 0;
  int pendingRecords = 0;
  final ImagePicker profilePicker = ImagePicker();
  Uint8List? profilePhotoBytes;

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  Future<void> loadProfile() async {
    final localPrefs = await SharedPreferences.getInstance();
    final savedPhoto = localPrefs.getString('petugas_profile_photo_base64');
    if (savedPhoto != null) {
      try {
        profilePhotoBytes = base64Decode(savedPhoto);
      } catch (_) {
        profilePhotoBytes = null;
      }
    }
    if (mounted) {
      setState(() {
        loading = true;
        profileError = null;
      });
    }

    try {
      final response = await apiGet('/profile');
      final user = response['user'] is Map
          ? Map<String, dynamic>.from(response['user'])
          : <String, dynamic>{};

      if (!mounted) return;
      setState(() {
        name.text = user['name']?.toString() ?? '';
        phone.text = user['no_hp']?.toString() ?? '';
        emailController.text = user['email']?.toString() ?? '';
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_data', jsonEncode(user));
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('user_data');
      if (raw != null) {
        try {
          final cached = Map<String, dynamic>.from(jsonDecode(raw));
          if (mounted) {
            name.text = cached['name']?.toString() ?? '';
            phone.text = cached['no_hp']?.toString() ?? '';
            emailController.text = cached['email']?.toString() ?? '';
          }
        } catch (_) {}
      }
      if (mounted) profileError = e.toString();
    }

    try {
      final response = await apiGet('/pencatatan/riwayat');
      final dynamic list = response['data'] ??
          response['riwayat'] ??
          response['pencatatan'] ??
          [];
      if (mounted) {
        totalRecords = list is List ? list.length : 0;
      }
    } catch (_) {}

    final queue = await getOfflineQueue();
    if (!mounted) return;
    setState(() {
      pendingRecords = queue.length;
      loading = false;
    });
  }

  Future<void> chooseProfilePhoto() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42, height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD8E3E3),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Ganti Foto Petugas',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: darkColor)),
              const SizedBox(height: 5),
              const Text('Pilih foto dari kamera atau galeri perangkat.',
                style: TextStyle(fontSize: 12, color: Color(0xFF718487))),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE7F5F1),
                  child: Icon(Icons.camera_alt_rounded, color: primaryColor),
                ),
                title: const Text('Ambil foto sekarang', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Gunakan kamera perangkat'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickAndSaveProfilePhoto(ImageSource.camera);
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE7F5F1),
                  child: Icon(Icons.photo_library_rounded, color: primaryColor),
                ),
                title: const Text('Pilih dari galeri', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Gunakan foto yang sudah tersedia'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickAndSaveProfilePhoto(ImageSource.gallery);
                },
              ),
              if (profilePhotoBytes != null)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFFEEEE),
                    child: Icon(Icons.delete_outline_rounded, color: Colors.red),
                  ),
                  title: const Text('Hapus foto profil', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700)),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.remove('petugas_profile_photo_base64');
                    if (!mounted) return;
                    setState(() => profilePhotoBytes = null);
                    showMessage(context, 'Foto profil dihapus dari perangkat.');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndSaveProfilePhoto(ImageSource source) async {
    try {
      final picked = await profilePicker.pickImage(
        source: source,
        imageQuality: 82,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) throw Exception('File foto kosong.');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('petugas_profile_photo_base64', base64Encode(bytes));
      if (!mounted) return;
      setState(() => profilePhotoBytes = bytes);
      showMessage(context, 'Foto profil berhasil diganti dan disimpan di perangkat ini.');
    } catch (e) {
      if (mounted) {
        showMessage(context, 'Foto tidak dapat dipilih. Coba pilih dari galeri perangkat. Detail: $e', error: true);
      }
    }
  }

  Future<void> showApiSettings() async {
    final controller = TextEditingController(text: baseUrl);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Pengaturan Server API'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Masukkan alamat Laravel yang sedang menjalankan API.',
              style: TextStyle(fontSize: 12, color: Color(0xFF718487))),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Alamat API',
                hintText: 'http://127.0.0.1:8000/api',
                prefixIcon: Icon(Icons.link_rounded),
              ),
            ),
            const SizedBox(height: 8),
            const Text('Contoh: http://192.168.1.10:8000/api',
              style: TextStyle(fontSize: 10, color: Color(0xFF718487))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('BATAL')),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('SIMPAN ALAMAT')),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.trim().isEmpty) return;
    var value = result.trim().replaceAll(RegExp(r'/+$'), '');
    if (!value.endsWith('/api')) value = '$value/api';
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      if (mounted) showMessage(context, 'Alamat server tidak valid.', error: true);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base_url', value);
    baseUrl = value;
    if (!mounted) return;
    showMessage(context, 'Alamat server disimpan. Memuat ulang profil...');
    await loadProfile();
  }

  Future<void> saveProfile() async {
    if (name.text.trim().isEmpty) {
      showMessage(context, 'Nama tidak boleh kosong.', error: true);
      return;
    }

    setState(() => saving = true);
    try {
      final token = await readToken();
      final response = await http.post(
        Uri.parse('$baseUrl/profile/update'),
        headers: {
          'Accept': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: {
          'name': name.text.trim(),
          'no_hp': phone.text.trim(),
        },
      ).timeout(const Duration(seconds: 30));

      dynamic data;
      try {
        data = jsonDecode(response.body);
      } catch (_) {
        data = {};
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          data is Map ? (data['message'] ?? response.body) : response.body,
        );
      }

      if (!mounted) return;
      showMessage(context, 'Profil berhasil diperbarui.');
      await loadProfile();
    } catch (e) {
      if (mounted) {
        final detail = e.toString();
        final message = detail.contains('Failed to fetch') ||
                detail.contains('ClientException')
            ? 'Server Laravel tidak dapat dijangkau. Buka Pengaturan Server API dan pastikan alamat IP serta port 8000 benar. Pastikan Laravel aktif dan CORS mengizinkan aplikasi Flutter Web.'
            : 'Gagal memperbarui profil: $detail';
        showMessage(context, message, error: true);
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11, top: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: darkColor,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: Color(0xFF718487)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value,
      {String? helper}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFA),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE3ECEB)),
      ),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F4F1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: primaryColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF718487),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value.trim().isEmpty ? '-' : value,
                  style: const TextStyle(
                    fontSize: 13,
                    color: darkColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (helper != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    helper,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF849697),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(
    String title,
    String value,
    IconData icon, {
    required Color color,
    required Color background,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: color.withValues(alpha: .13)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 11),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 23,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF637A7D),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _settingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 2),
      leading: Container(
        width: 39,
        height: 39,
        decoration: BoxDecoration(
          color: const Color(0xFFE8F4F2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: primaryColor, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: darkColor,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 10, color: Color(0xFF718487)),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: Color(0xFF829596),
      ),
      onTap: onTap,
    );
  }

  void _showAboutApp() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Tentang Aplikasi'),
        content: const Text(
          'Aplikasi Pencatatan Meter Produksi Air berbasis Flutter '
          'digunakan untuk membantu petugas melakukan pencatatan meter, '
          'menyimpan dokumentasi foto, melihat riwayat, dan menyinkronkan '
          'data ketika koneksi internet tersedia.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('TUTUP'),
          ),
        ],
      ),
    );
  }

  void _showSecurityInfo() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Keamanan Akun'),
        content: const Text(
          'Aplikasi menggunakan token login untuk mengakses layanan akun. '
          'Jangan membagikan kata sandi atau token akun kepada orang lain. '
          'Pastikan keluar dari akun setelah menggunakan perangkat bersama.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('MENGERTI'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayName = name.text.trim().isEmpty ? 'Petugas' : name.text.trim();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Petugas'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan server API',
            onPressed: showApiSettings,
            icon: const Icon(Icons.dns_rounded),
          ),
          IconButton(
            tooltip: 'Muat ulang profil',
            onPressed: loading ? null : loadProfile,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 14),
            child: Icon(Icons.manage_accounts_rounded),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: loadProfile,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  if (profileError != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 13),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E5),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, color: Color(0xFF9A6200)),
                          SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'Data profil mungkin berasal dari penyimpanan terakhir '
                              'karena server belum dapat dihubungi. Tarik layar ke bawah '
                              'untuk mencoba kembali.',
                              style: TextStyle(
                                color: Color(0xFF805000),
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 22, 18, 19),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFE5F5F1), Colors.white],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(23),
                      border: Border.all(color: const Color(0xFFDCEBE8)),
                      boxShadow: [
                        BoxShadow(
                          color: darkColor.withValues(alpha: .05),
                          blurRadius: 15,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 112,
                              height: 112,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF0B9C94), Color(0xFF14515D)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(34),
                                border: Border.all(color: Colors.white, width: 4),
                                boxShadow: [
                                  BoxShadow(
                                    color: darkColor.withValues(alpha: .18),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(30),
                                child: profilePhotoBytes == null
                                    ? const Icon(Icons.person_rounded, size: 58, color: Colors.white)
                                    : Image.memory(profilePhotoBytes!, fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(
                                          Icons.person_rounded, size: 58, color: Colors.white)),
                              ),
                            ),
                            Positioned(
                              right: -3,
                              bottom: -3,
                              child: Material(
                                color: primaryColor,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: chooseProfilePhoto,
                                  child: const Padding(
                                    padding: EdgeInsets.all(10),
                                    child: Icon(Icons.camera_alt_rounded, color: Colors.white, size: 19),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        TextButton.icon(
                          onPressed: chooseProfilePhoto,
                          icon: const Icon(Icons.photo_camera_back_rounded, size: 17),
                          label: Text(profilePhotoBytes == null ? 'TAMBAH FOTO PETUGAS' : 'GANTI FOTO PETUGAS'),
                          style: TextButton.styleFrom(foregroundColor: primaryColor),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          displayName.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: darkColor,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F4E9),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 14,
                                color: Color(0xFF16866F),
                              ),
                              SizedBox(width: 5),
                              Text(
                                'PETUGAS',
                                style: TextStyle(
                                  color: Color(0xFF16866F),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: .6,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'AKUN PENCATATAN METER PRODUKSI AIR',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9,
                            letterSpacing: .8,
                            color: Color(0xFF718487),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),
                  _sectionTitle(
                    'Informasi Pribadi',
                    subtitle: 'Perbarui nama dan nomor telepon yang terdaftar',
                  ),
                  TextField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lengkap',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 11),
                  TextField(
                    controller: emailController,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      helperText: 'Email akun tidak dapat diubah dari halaman ini',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 11),
                  TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor HP',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),

                  const SizedBox(height: 21),
                  _sectionTitle(
                    'Informasi Pekerjaan',
                    subtitle: 'Informasi penggunaan aplikasi di lingkungan kerja',
                  ),
                  _infoTile(
                    Icons.badge_outlined,
                    'Peran Pengguna',
                    'Petugas Pencatatan Meter',
                  ),
                  _infoTile(
                    Icons.business_outlined,
                    'Instansi',
                    'Perumda Air Minum Tirta Sago',
                  ),
                  _infoTile(
                    Icons.location_city_outlined,
                    'Lokasi Instansi',
                    'Kota Payakumbuh, Sumatera Barat',
                  ),

                  const SizedBox(height: 12),
                  _sectionTitle(
                    'Aktivitas Pencatatan',
                    subtitle: 'Ringkasan data berdasarkan riwayat dan penyimpanan perangkat',
                  ),
                  Row(
                    children: [
                      _statCard(
                        'Data di server',
                        '$totalRecords',
                        Icons.cloud_done_rounded,
                        color: const Color(0xFF087F80),
                        background: const Color(0xFFE8F6F2),
                      ),
                      const SizedBox(width: 10),
                      _statCard(
                        'Belum tersinkron',
                        '$pendingRecords',
                        Icons.cloud_upload_outlined,
                        color: const Color(0xFFB47716),
                        background: const Color(0xFFFFF5E6),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F5F5),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: Color(0xFF668083),
                          size: 17,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Data yang belum tersinkron akan tetap tersimpan di perangkat '
                            'dan dapat dikirim kembali ketika koneksi tersedia.',
                            style: TextStyle(
                              color: Color(0xFF637A7D),
                              fontSize: 10,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 21),
                  _sectionTitle(
                    'Pengaturan Akun',
                    subtitle: 'Informasi dan keamanan penggunaan akun',
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: const Color(0xFFE3ECEB)),
                    ),
                    child: Column(
                      children: [
                        _settingTile(
                          icon: Icons.dns_rounded,
                          title: 'Pengaturan Server API',
                          subtitle: 'Ubah alamat IP server Laravel tanpa mengedit kode',
                          onTap: showApiSettings,
                        ),
                        const Divider(height: 1, indent: 62, endIndent: 12),
                        _settingTile(
                          icon: Icons.shield_outlined,
                          title: 'Keamanan Akun',
                          subtitle: 'Tips menjaga keamanan akun petugas',
                          onTap: _showSecurityInfo,
                        ),
                        const Divider(height: 1, indent: 62, endIndent: 12),
                        _settingTile(
                          icon: Icons.info_outline_rounded,
                          title: 'Tentang Aplikasi',
                          subtitle: 'Informasi aplikasi pencatatan meter',
                          onTap: _showAboutApp,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),
                  SizedBox(
                    height: 53,
                    child: ElevatedButton.icon(
                      onPressed: saving ? null : saveProfile,
                      icon: saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.save_rounded),
                      label: Text(
                        saving ? 'MENYIMPAN PERUBAHAN...' : 'SIMPAN PERUBAHAN',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      onPressed: loadProfile,
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: const Text('Muat ulang informasi profil'),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF668083),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Center(
                    child: Text(
                      'PENCATATAN METER PRODUKSI AIR',
                      style: TextStyle(
                        color: Color(0xFF9AA9AA),
                        fontSize: 9,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}