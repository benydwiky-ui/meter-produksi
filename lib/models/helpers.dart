import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config.dart';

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
    throw Exception(body is Map ? (body['message'] ?? response.body) : response.body);
  }

  dynamic rows = body;
  if (body is Map) {
    rows = body['data'] ?? body['master_meteran'] ?? body['meteran'] ?? [];
  }

  if (rows is! List) {
    throw Exception('Format daftar $path tidak sesuai.');
  }

  return rows.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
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
  final directKeys = ['fk_petugas_sumber', 'kd_petugas_sumber', 'kode_petugas_sumber'];
  for (final key in directKeys) {
    final value = user[key];
    if (value != null && value.toString().trim().isNotEmpty) return value.toString().trim();
  }
  final relation = user['petugas_sumber'];
  if (relation is Map) {
    for (final key in ['fk_petugas_sumber', 'kd_petugas_sumber', 'kode_petugas_sumber', 'kd_sumber']) {
      final value = relation[key];
      if (value != null && value.toString().trim().isNotEmpty) return value.toString().trim();
    }
  }
  final aksesSumber = user['akses_sumber'];
  if (aksesSumber is List) {
    for (final item in aksesSumber.whereType<Map>()) {
      for (final key in ['fk_petugas_sumber', 'kd_petugas_sumber', 'kode_petugas_sumber', 'kd_sumber']) {
        final value = item[key];
        if (value != null && value.toString().trim().isNotEmpty) return value.toString().trim();
      }
    }
  }
  return null;
}

String formatDate(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return '-';
  const months = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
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