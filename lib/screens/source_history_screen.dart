import 'dart:convert';
import 'package:flutter/material.dart';
import '../config.dart';
import '../models/helpers.dart';
import '../services/offline_service.dart';
import 'form_input_screen.dart';
import 'record_detail_screen.dart';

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
    final sourceKd = (widget.source['kd_sumber'] ?? '').toString().toUpperCase();
    final sourceNm = (widget.source['nm_sumber'] ?? '').toString().toLowerCase();

    final itemKdSumber = (item['kd_sumber'] ?? '').toString().toUpperCase();
    final itemNmSumber = (item['nm_sumber'] ?? '').toString().toLowerCase();
    
    if (itemKdSumber.isNotEmpty && itemKdSumber == sourceKd) return true;
    if (itemNmSumber.isNotEmpty && itemNmSumber == sourceNm) return true;

    if (sourceKd == 'GU2' && ['6', '7', '8', '9'].contains(item['fk_n_engine']?.toString())) return true;
    if (sourceKd == 'GC1' && ['10', '11'].contains(item['fk_n_engine']?.toString())) return true;
    if (sourceKd == 'SBT' && ['12'].contains(item['fk_n_engine']?.toString())) return true;
    if (sourceKd == 'WBA' && ['13'].contains(item['fk_n_engine']?.toString())) return true;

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