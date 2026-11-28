import 'package:flutter/material.dart';
import '../models/helpers.dart';

class RecordDetailScreen extends StatelessWidget {
  final Map<String, dynamic> record;
  const RecordDetailScreen({super.key, required this.record});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail Pencatatan')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE2ECEB)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            _row('ID Pencatatan', record['id']),
            _row('Sumber Air', record['nm_sumber'] ?? record['kd_sumber'] ?? '-'),
            _row('Tanggal Baca', formatDate(record['tgl_baca_meter'])),
            _row('M3 Awal', record['m3_awal']),
            _row('M3 Akhir', record['m3_akhir']),
            _row('M3 Angkat', record['m3_angkat'] ?? record['m3_angkut']),
            _row('M3 Pakai', record['m3_pakai']), 
            _row('Kode Petugas Sumber', record['fk_petugas_sumber']),
            // ID Meteran disembunyikan karena isinya sama dengan No Meteran (MTR-xxx)
            _row('No Meteran', record['no_meteran'] ?? record['fk_n_engine'] ?? '-'),   
            _row('Status Sinkronisasi', record['status_sinkronisasi'] ?? 'Terkirim ke server'),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      const Text('Detail foto mengikuti data yang dikirim dan disimpan oleh server.'),
    ]),
  );

  Widget _row(String label, dynamic value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.black54),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value?.toString() ?? '-',
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}