import 'package:flutter/material.dart';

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

String? resolveFkPetugasSumber(Map<String, dynamic> user) {
  // 1. Cek jika API mengirim langsung di root (contoh: user['fk_petugas_sumber'])
  for (final key in ['fk_petugas_sumber', 'kd_petugas_sumber', 'kode_petugas_sumber']) {
    final value = user[key];
    if (value != null && value.toString().trim().isNotEmpty) return value.toString().trim();
  }

  // 2. Cek jika ada di dalam relasi 'petugas_sumber'
  final relation = user['petugas_sumber'];
  if (relation is Map) {
    for (final key in ['fk_petugas_sumber', 'kd_petugas_sumber', 'kode_petugas_sumber', 'id']) {
      final value = relation[key];
      if (value != null && value.toString().trim().isNotEmpty) return value.toString().trim();
    }
  }

  // 3. Cek jika ada di dalam array 'akses_sumber'
  final aksesSumber = user['akses_sumber'];
  if (aksesSumber is List) {
    for (final item in aksesSumber.whereType<Map>()) {
      for (final key in ['fk_petugas_sumber', 'kd_petugas_sumber', 'kode_petugas_sumber', 'id_petugas_sumber']) {
        final value = item[key];
        if (value != null && value.toString().trim().isNotEmpty) return value.toString().trim();
      }
    }
  }
  
  return null;
}