import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

const String offlineQueueKey = 'pencatatan_offline_queue';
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