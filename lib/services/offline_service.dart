import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import 'database_service.dart';

const String offlineQueueKey = 'pencatatan_offline_queue';
String? lastSyncError;

// =========================================================
// FUNGSI LAMA (SharedPreferences) - Bisa dihapus jika migrasi penuh
// =========================================================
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

// =========================================================
// FUNGSI PENGIRIMAN DATA (SUDAH DIPERBAIKI UNTUK INTEGER)
// =========================================================
Future<void> sendRecordToServer(Map<String, dynamic> record) async {
  final token = await readToken();
  if (token == null || token.isEmpty) {
    throw Exception('Sesi login tidak ditemukan.');
  }
  final prefs = await SharedPreferences.getInstance();
  final rawUser = prefs.getString('user_data');
  if (record['owner_email'] != null && rawUser != null) {
    try {
      final currentUser = jsonDecode(rawUser);
      final currentEmail = currentUser is Map ? currentUser['email']?.toString() : null;
      if (currentEmail != null && currentEmail != record['owner_email'].toString()) {
        throw Exception('Antrean ini dibuat oleh akun petugas lain.');
      }
    } catch (e) {
      if (e.toString().contains('Antrean ini dibuat')) rethrow;
    }
  }

  final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/pencatatan/sync'));
  request.headers.addAll({
    'Accept': 'application/json',
    'Authorization': 'Bearer $token',
  });
  
  // --- PERBAIKAN: GUNAKAN .round() AGAR MENJADI INTEGER ---
  request.fields['fk_petugas_sumber'] = record['fk_petugas_sumber'].toString();
  request.fields['fk_n_engine'] = record['fk_n_engine'].toString();
  
  // Konversi ke num dulu, baru di-round, baru di-toString
  final valAwal = (record['m3_awal'] as num?)?.round() ?? 0;
  final valAkhir = (record['m3_akhir'] as num?)?.round() ?? 0;
  final valAngkat = (record['m3_angkat'] as num? ?? 0).round();
  
  request.fields['m3_awal'] = valAwal.toString();
  request.fields['m3_akhir'] = valAkhir.toString();
  request.fields['m3_angkat'] = valAngkat.toString();
  request.fields['tgl_baca_meter'] = record['tgl_baca_meter'].toString();
  // ---------------------------------------------------------

  // Handle Foto
  if (record.containsKey('foto_path')) {
    final file = File(record['foto_path'].toString());
    if (await file.exists()) {
      request.files.add(await http.MultipartFile.fromPath(
        'foto_meteran', 
        file.path,
        filename: (record['foto_nama'] ?? 'foto_meteran.jpg').toString(),
      ));
    } else {
      throw Exception('File foto tidak ditemukan di perangkat.');
    }
  } else if (record.containsKey('foto_base64')) {
    final imageBytes = base64Decode(record['foto_base64'].toString());
    request.files.add(http.MultipartFile.fromBytes(
      'foto_meteran', imageBytes,
      filename: (record['foto_nama'] ?? 'foto_meteran.jpg').toString(),
    ));
  }

  final streamed = await request.send().timeout(const Duration(seconds: 60));
  final response = await http.Response.fromStream(streamed);
  if (response.statusCode != 200 && response.statusCode != 201) {
    dynamic body;
    try { body = jsonDecode(response.body); } catch (_) { body = response.body; }
    final message = body is Map ? (body['message'] ?? response.body) : response.body;
    throw Exception('HTTP ${response.statusCode}: $message');
  }
}

// =========================================================
// FUNGSI SINKRONISASI (SQLITE)
// =========================================================
Future<int> syncPendingRecords() async {
  final dbService = DatabaseService.instance;
  final queue = await dbService.getAntrean();
  
  if (queue.isEmpty) {
    lastSyncError = "Tidak ada data di antrean offline.";
    return 0;
  }

  int sent = 0;
  lastSyncError = null;

  for (final record in queue) {
    try {
      await sendRecordToServer(record);
      await dbService.deleteAntrean(record['local_id'].toString());
      sent++;
    } catch (e) {
      lastSyncError = e.toString();
    }
  }
  
  return sent;
}