
import 'package:flutter/material.dart';

import '../config.dart';
import '../models/helpers.dart';
import '../services/offline_service.dart';
import 'record_detail_screen.dart';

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
  void initState() {
    super.initState();
    load();
  }

  // =========================================================
  // SINKRONISASI DATA OFFLINE
  // =========================================================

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
      if (mounted) {
        showMessage(
          context,
          'Sinkronisasi gagal: $e',
          error: true,
        );
      }
    }
  }

  // =========================================================
  // MEMUAT RIWAYAT
  // =========================================================

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final response = await apiGet('/pencatatan/riwayat');

      final dynamic list =
          response['data'] ??
          response['riwayat'] ??
          response['pencatatan'] ??
          [];

      final pending = await getOfflineQueue();

      final serverIds = list is List
          ? list
              .whereType<Map>()
              .map((e) => e['id']?.toString())
              .whereType<String>()
              .toSet()
          : <String>{};

      final local = pending
          .where(
            (e) =>
                !serverIds.contains(
                  e['local_id']?.toString(),
                ),
          )
          .map(
            (e) => <String, dynamic>{
              ...e,
              'id': e['local_id'],
              'status_sinkronisasi':
                  'Tertunda (offline)',
            },
          )
          .toList();

      final combined = [
        ...local,
        ...(list is List ? list : []),
      ];

      combined.sort((a, b) {
        final da = DateTime.tryParse(
              (a is Map
                      ? a['tgl_baca_meter']
                      : null)
                  ?.toString() ??
              '',
            ) ??
            DateTime(1970);

        final db = DateTime.tryParse(
              (b is Map
                      ? b['tgl_baca_meter']
                      : null)
                  ?.toString() ??
              '',
            ) ??
            DateTime(1970);

        return db.compareTo(da);
      });

      if (!mounted) return;

      setState(() {
        records = combined;
        loading = false;
      });
    } catch (e) {
      final pending = await getOfflineQueue();

      if (!mounted) return;

      setState(() {
        loading = false;
        error = e.toString();

        records = pending
            .map(
              (item) => <String, dynamic>{
                ...item,
                'id': item['local_id'],
                'status_sinkronisasi':
                    'Tertunda (offline)',
              },
            )
            .toList()
          ..sort((a, b) {
            final da = DateTime.tryParse(
                  a['tgl_baca_meter']?.toString() ?? '',
                ) ??
                DateTime(1970);

            final db = DateTime.tryParse(
                  b['tgl_baca_meter']?.toString() ?? '',
                ) ??
                DateTime(1970);

            return db.compareTo(da);
          });
      });
    }
  }

  // =========================================================
  // TAMPILAN RIWAYAT
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Pencatatan'),
        actions: [
          IconButton(
            tooltip: 'Kirim data tertunda',
            onPressed: syncNow,
            icon: const Icon(Icons.sync_rounded),
          ),
          IconButton(
            onPressed: load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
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
                          style: const TextStyle(
                            color: Color(0xFF805000),
                          ),
                        ),
                      ),
                    ),

                  if (records.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 150),
                      child: Center(
                        child: Text(
                          'Belum ada riwayat pencatatan.',
                        ),
                      ),
                    )
                  else
                    ...records.asMap().entries.map((entry) {
                      final index = entry.key;

                      final item = entry.value is Map
                          ? Map<String, dynamic>.from(
                              entry.value,
                            )
                          : <String, dynamic>{};

                      final status =
                          item['status_sinkronisasi']
                                  ?.toString() ??
                              'Terkirim ke server';

                      final isPending =
                          status.toLowerCase().contains(
                                'tertunda',
                              ) ||
                              status.toLowerCase().contains(
                                'offline',
                              );

                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.symmetric(
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(17),
                          side: const BorderSide(
                            color: Color(0xFFE2ECEB),
                          ),
                        ),
                        child: ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          leading: Container(
                            width: 45,
                            height: 45,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE7F5F1),
                              borderRadius:
                                  BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.receipt_long_rounded,
                              color: primaryColor,
                            ),
                          ),
                          title: Text(
                            'Pencatatan ${item['id'] ?? item['fk_n_engine'] ?? (index + 1)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: darkColor,
                            ),
                          ),
                          subtitle: Padding(
                            padding:
                                const EdgeInsets.only(top: 6),
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  formatDate(
                                    item['tgl_baca_meter'],
                                  ),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF718487),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Awal ${item['m3_awal'] ?? '-'}  •  Akhir ${item['m3_akhir'] ?? '-'}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: darkColor,
                                    fontWeight:
                                        FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isPending
                                        ? const Color(
                                            0xFFFFF1D9,
                                          )
                                        : const Color(
                                            0xFFE5F5EF,
                                          ),
                                    borderRadius:
                                        BorderRadius.circular(
                                      20,
                                    ),
                                  ),
                                  child: Text(
                                    status,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight:
                                          FontWeight.w800,
                                      color: isPending
                                          ? const Color(
                                              0xFF9A6200,
                                            )
                                          : const Color(
                                              0xFF16866F,
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: primaryColor,
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    RecordDetailScreen(
                                  record: item,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}
