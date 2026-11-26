
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/helpers.dart';
import '../services/offline_service.dart';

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

  int? fkMeteranInduk;
  String? noMeteran;
  Map<String, dynamic>? selectedMeteran;
  List<Map<String, dynamic>> meteranTersedia = [];

  bool loadingMeteran = false;
  bool loadingPreviousReading = false;
  bool loadingProfile = true;
  bool saving = false;

  String? fkPetugasSumber;

  XFile? photo;
  Uint8List? photoBytes;

  DateTime selectedDate = DateTime.now();

  // Menandai apakah M3 Awal sedang diisi otomatis.
  bool m3AwalOtomatis = false;

  @override
  void initState() {
    super.initState();

    awal.addListener(calculate);
    akhir.addListener(calculate);
    angkut.addListener(calculate);

    loadSources();
  }

  // =========================================================
  // MEMUAT SUMBER AIR
  // =========================================================

  Future<void> loadSources() async {
    try {
      final response = await apiGet('/profile');

      final user = response['user'] is Map
          ? Map<String, dynamic>.from(response['user'])
          : <String, dynamic>{};

      final dynamic list = user['akses_sumber'];

      final items = list is List
          ? list
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];

      final resolvedPetugasSumber =
          resolveFkPetugasSumber(widget.initialSource ?? user) ??
              resolveFkPetugasSumber(user);

      if (!mounted) return;

      setState(() {
        sumber = items;

        if (widget.initialSource != null) {
          selectedSource = sumber.firstWhere(
            (e) =>
                e['id_sumber']?.toString() ==
                widget.initialSource!['id_sumber']?.toString(),
            orElse: () => widget.initialSource!,
          );
        } else if (sumber.isNotEmpty) {
          selectedSource = sumber.first;
        }

        fkPetugasSumber = resolvedPetugasSumber;
        loadingProfile = false;
      });

      await cariMeteranOtomatis();
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('user_data');

      List<Map<String, dynamic>> cachedSources = [];
      String? cachedFkPetugasSumber;

      if (raw != null) {
        try {
          final cachedUser =
              Map<String, dynamic>.from(jsonDecode(raw));

          final dynamic cachedList = cachedUser['akses_sumber'];

          if (cachedList is List) {
            cachedSources = cachedList
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList();
          }

          cachedFkPetugasSumber =
              resolveFkPetugasSumber(cachedUser);
        } catch (_) {}
      }

      if (!mounted) return;

      setState(() {
        sumber = cachedSources;

        if (widget.initialSource != null) {
          selectedSource = sumber.firstWhere(
            (e) =>
                e['id_sumber']?.toString() ==
                widget.initialSource!['id_sumber']?.toString(),
            orElse: () => widget.initialSource!,
          );
        } else if (sumber.isNotEmpty) {
          selectedSource = sumber.first;
        }

        fkPetugasSumber =
            resolveFkPetugasSumber(
              widget.initialSource ?? <String, dynamic>{},
            ) ??
            cachedFkPetugasSumber;

        loadingProfile = false;
      });

      if (cachedSources.isEmpty) {
        showMessage(
          context,
          'Profil/sumber belum tersedia. Buka aplikasi saat online.',
          error: true,
        );
      }

      await cariMeteranOtomatis();
    }
  }

  // =========================================================
  // MEMUAT METERAN BERDASARKAN SUMBER AIR
  // =========================================================

  Future<void> cariMeteranOtomatis() async {
    if (selectedSource == null) return;

    final idSumberTerpilih =
        selectedSource!['id_sumber']?.toString();

    if (idSumberTerpilih == null ||
        idSumberTerpilih.isEmpty) {
      return;
    }

    setState(() {
      loadingMeteran = true;
      meteranTersedia = [];
      selectedMeteran = null;
      fkMeteranInduk = null;
      noMeteran = null;
    });

    // Reset nilai M3 Awal ketika meteran berubah.
    awal.clear();
    m3AwalOtomatis = false;

    try {
      final items = await apiGetList('/master-meteran');

      final cocok = items
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where(
            (meter) =>
                meter['fk_master_sumber']?.toString() ==
                    idSumberTerpilih &&
                meter['id_master_meter_induk'] != null,
          )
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

      // Setelah meteran ditemukan, cari M3 Akhir sebelumnya.
      if (fkMeteranInduk != null) {
        await loadPreviousReading();
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => loadingMeteran = false);

      showMessage(
        context,
        'Gagal memuat daftar meteran: $e',
        error: true,
      );
    }
  }

  
  // =========================================================
  // MENCARI M3 AKHIR DARI PENCATATAN SEBELUMNYA
  // =========================================================

  Future<void> loadPreviousReading() async {
    if (fkMeteranInduk == null) return;

    // Simpan identitas meteran yang sedang dipilih.
    final idMeterDipilih = fkMeteranInduk.toString().trim();
    final nomorMeterDipilih = noMeteran?.trim() ?? '';

    setState(() {
      loadingPreviousReading = true;
      m3AwalOtomatis = false;
    });

    try {
      // Ambil riwayat pencatatan dari server.
      final response = await apiGet('/pencatatan/riwayat');

      final dynamic data =
          response['data'] ??
          response['riwayat'] ??
          response['pencatatan'] ??
          [];

      final serverRecords = data is List
          ? data
              .whereType<Map>()
              .map(
                (item) => Map<String, dynamic>.from(item),
              )
              .toList()
          : <Map<String, dynamic>>[];

      // Ambil pencatatan offline yang belum terkirim.
      final pendingRecords = await getOfflineQueue();

      final allRecords = <Map<String, dynamic>>[
        ...serverRecords,
        ...pendingRecords.map(
          (item) => Map<String, dynamic>.from(item),
        ),
      ];

      // -------------------------------------------------------
      // 1. CARI BERDASARKAN NOMOR METERAN
      // -------------------------------------------------------
      //
      // Contoh:
      // fk_n_engine = MTR-001
      // no_meteran = MTR-001
      //
      // Jika ditemukan riwayat berdasarkan nomor meter,
      // gunakan riwayat tersebut terlebih dahulu.
      //
      // Ini mencegah data meteran ID 1 ikut digunakan
      // ketika meteran yang dipilih adalah MTR-001.

      final recordsByNoMeter = allRecords.where((item) {
        final fkMeterRecord =
            item['fk_n_engine']?.toString().trim() ?? '';

        final noMeterRecord =
            item['no_meteran']?.toString().trim() ?? '';

        final m3Akhir = double.tryParse(
          item['m3_akhir']?.toString() ?? '',
        );

        final cocokNomorMeter =
            nomorMeterDipilih.isNotEmpty &&
            (fkMeterRecord == nomorMeterDipilih ||
                noMeterRecord == nomorMeterDipilih);

        return cocokNomorMeter && m3Akhir != null;
      }).toList();

      // -------------------------------------------------------
      // 2. FALLBACK BERDASARKAN ID MASTER METERAN
      // -------------------------------------------------------
      //
      // Digunakan jika riwayat tidak menyimpan nomor meter,
      // tetapi masih menyimpan ID master meteran.
      //
      // Jika riwayat berdasarkan nomor meter sudah ditemukan,
      // data ID angka tidak akan dicampurkan.

      final recordsById = allRecords.where((item) {
        final fkMeterRecord =
            item['fk_n_engine']?.toString().trim() ?? '';

        final noMeterRecord =
            item['no_meteran']?.toString().trim() ?? '';

        final m3Akhir = double.tryParse(
          item['m3_akhir']?.toString() ?? '',
        );

        final cocokId =
            fkMeterRecord == idMeterDipilih;

        // Jika nomor meter pada riwayat tersedia,
        // pastikan nomor tersebut juga sesuai.
        final nomorMeterKosong =
            noMeterRecord.isEmpty;

        final nomorMeterSesuai =
            noMeterRecord == nomorMeterDipilih;

        return cocokId &&
            m3Akhir != null &&
            (nomorMeterKosong || nomorMeterSesuai);
      }).toList();

      // Prioritaskan riwayat berdasarkan nomor meter.
      // Jika tidak ada, gunakan ID master meteran.
      final matchingRecords = recordsByNoMeter.isNotEmpty
          ? recordsByNoMeter
          : recordsById;

      // -------------------------------------------------------
      // 3. URUTKAN RIWAYAT DARI TANGGAL TERBARU
      // -------------------------------------------------------

      matchingRecords.sort((a, b) {
        final dateA = DateTime.tryParse(
              a['tgl_baca_meter']?.toString() ?? '',
            ) ??
            DateTime(1970);

        final dateB = DateTime.tryParse(
              b['tgl_baca_meter']?.toString() ?? '',
            ) ??
            DateTime(1970);

        return dateB.compareTo(dateA);
      });

      // -------------------------------------------------------
      // 4. PILIH RIWAYAT SEBELUM TANGGAL INPUT
      // -------------------------------------------------------

      Map<String, dynamic>? previousRecord;

      final tanggalInput = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
      );

      for (final item in matchingRecords) {
        final tanggal = DateTime.tryParse(
          item['tgl_baca_meter']?.toString() ?? '',
        );

        if (tanggal == null) continue;

        final tanggalRecord = DateTime(
          tanggal.year,
          tanggal.month,
          tanggal.day,
        );

        // Riwayat tidak boleh berasal dari tanggal
        // setelah tanggal pencatatan sekarang.
        if (!tanggalRecord.isAfter(tanggalInput)) {
          previousRecord = item;
          break;
        }
      }

      // -------------------------------------------------------
      // 5. ISI M3 AWAL
      // -------------------------------------------------------

      if (!mounted) return;

      if (previousRecord != null) {
        final nilai = double.tryParse(
          previousRecord['m3_akhir']?.toString() ?? '',
        );

        if (nilai != null) {
          setState(() {
            awal.text = nilai.toString();
            m3AwalOtomatis = true;
          });

          debugPrint('===== METERAN TERPILIH =====');
          debugPrint('Nomor meter: $nomorMeterDipilih');
          debugPrint('ID master: $idMeterDipilih');
          debugPrint(
            'Tanggal riwayat: ${previousRecord['tgl_baca_meter']}',
          );
          debugPrint(
            'FK meter riwayat: ${previousRecord['fk_n_engine']}',
          );
          debugPrint('M3 Akhir sebelumnya: $nilai');
        }
      } else {
        // Tidak ada riwayat sebelumnya untuk meteran ini.
        // M3 Awal dapat diisi secara manual.
        setState(() {
          awal.clear();
          m3AwalOtomatis = false;
        });

        debugPrint(
          'Tidak ditemukan riwayat sebelumnya untuk '
          'meteran $nomorMeterDipilih',
        );
      }
    } catch (e) {
      // Jika server gagal, cari dari data offline.
      try {
        final pendingRecords = await getOfflineQueue();

        final offlineRecords = pendingRecords
            .map(
              (item) => Map<String, dynamic>.from(item),
            )
            .toList();

        final recordsByNoMeter = offlineRecords.where((item) {
          final fkMeterRecord =
              item['fk_n_engine']?.toString().trim() ?? '';

          final noMeterRecord =
              item['no_meteran']?.toString().trim() ?? '';

          final m3Akhir = double.tryParse(
            item['m3_akhir']?.toString() ?? '',
          );

          return nomorMeterDipilih.isNotEmpty &&
              (fkMeterRecord == nomorMeterDipilih ||
                  noMeterRecord == nomorMeterDipilih) &&
              m3Akhir != null;
        }).toList();

        final recordsById = offlineRecords.where((item) {
          final fkMeterRecord =
              item['fk_n_engine']?.toString().trim() ?? '';

          final noMeterRecord =
              item['no_meteran']?.toString().trim() ?? '';

          final m3Akhir = double.tryParse(
            item['m3_akhir']?.toString() ?? '',
          );

          return fkMeterRecord == idMeterDipilih &&
              m3Akhir != null &&
              (noMeterRecord.isEmpty ||
                  noMeterRecord == nomorMeterDipilih);
        }).toList();

        final matchingRecords = recordsByNoMeter.isNotEmpty
            ? recordsByNoMeter
            : recordsById;

        matchingRecords.sort((a, b) {
          final dateA = DateTime.tryParse(
                a['tgl_baca_meter']?.toString() ?? '',
              ) ??
              DateTime(1970);

          final dateB = DateTime.tryParse(
                b['tgl_baca_meter']?.toString() ?? '',
              ) ??
              DateTime(1970);

          return dateB.compareTo(dateA);
        });

        Map<String, dynamic>? previousRecord;

        final tanggalInput = DateTime(
          selectedDate.year,
          selectedDate.month,
          selectedDate.day,
        );

        for (final item in matchingRecords) {
          final tanggal = DateTime.tryParse(
            item['tgl_baca_meter']?.toString() ?? '',
          );

          if (tanggal == null) continue;

          final tanggalRecord = DateTime(
            tanggal.year,
            tanggal.month,
            tanggal.day,
          );

          if (!tanggalRecord.isAfter(tanggalInput)) {
            previousRecord = item;
            break;
          }
        }

        if (!mounted) return;

        if (previousRecord != null) {
          final nilai = double.tryParse(
            previousRecord['m3_akhir']?.toString() ?? '',
          );

          if (nilai != null) {
            setState(() {
              awal.text = nilai.toString();
              m3AwalOtomatis = true;
            });
          } else {
            setState(() {
              awal.clear();
              m3AwalOtomatis = false;
            });
          }
        } else {
          setState(() {
            awal.clear();
            m3AwalOtomatis = false;
          });
        }
      } catch (_) {
        // Jika data offline juga tidak tersedia,
        // M3 Awal tetap bisa diisi secara manual.
        if (mounted) {
          setState(() {
            awal.clear();
            m3AwalOtomatis = false;
          });
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          loadingPreviousReading = false;
        });
      }
    }
  }


  // =========================================================
  // HITUNG M3 PAKAI
  // =========================================================

  void calculate() {
    final a = double.tryParse(
          awal.text.trim().replaceAll(',', '.'),
        ) ??
        0;

    final b = double.tryParse(
      akhir.text.trim().replaceAll(',', '.'),
    );

    final c = double.tryParse(
      angkut.text.trim().replaceAll(',', '.'),
    );

    if (b == null) {
      pakai.text = '';
      return;
    }

    double hasil = 0;

    if (c != null && c > 0) {
      hasil = (c - a) + b;
    } else {
      hasil = b - a;
    }

    pakai.text = hasil.round().toString();
  }

  // =========================================================
  // PILIH TANGGAL
  // =========================================================

  Future<void> chooseReadingDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(
        const Duration(days: 1),
      ),
      helpText: 'Pilih tanggal pencatatan',
      cancelText: 'BATAL',
      confirmText: 'PILIH',
    );

    if (picked != null && mounted) {
      setState(() {
        selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          DateTime.now().hour,
          DateTime.now().minute,
        );
      });

      // Perbarui M3 Awal sesuai tanggal pencatatan.
      if (fkMeteranInduk != null) {
        await loadPreviousReading();
      }
    }
  }

  // =========================================================
  // FOTO METERAN
  // =========================================================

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

      setState(() {
        photo = selected;
        photoBytes = bytes;
      });
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          'Gagal mengambil foto: $e',
          error: true,
        );
      }
    }
  }

  Future<void> showPhotoOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(
                Icons.camera_alt_outlined,
                color: primaryColor,
              ),
              title: const Text('Ambil Foto dengan Kamera'),
              onTap: () {
                Navigator.pop(sheetContext);
                choosePhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: primaryColor,
              ),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.pop(sheetContext);
                choosePhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  
  // =========================================================
  // SIMPAN PENCATATAN
  // =========================================================

  Future<void> submit() async {
    if (saving) return;

    final a = double.tryParse(
      awal.text.trim().replaceAll(',', '.'),
    );

    final b = double.tryParse(
      akhir.text.trim().replaceAll(',', '.'),
    );

    // M3 Angkut
    final valAngkut = double.tryParse(
          angkut.text.trim().replaceAll(',', '.'),
        ) ??
        0;

    if (selectedSource == null) {
      showMessage(
        context,
        'Pilih sumber air terlebih dahulu.',
        error: true,
      );
      return;
    }

    if (fkMeteranInduk == null) {
      showMessage(
        context,
        'Meteran untuk sumber air ini belum disetel oleh Admin.',
        error: true,
      );
      return;
    }

    if (fkPetugasSumber == null ||
        fkPetugasSumber!.isEmpty) {
      showMessage(
        context,
        'Kode fk_petugas_sumber tidak ditemukan.',
        error: true,
      );
      return;
    }

    // -------------------------------------------------------
    // VALIDASI M3 AWAL DAN M3 AKHIR
    // -------------------------------------------------------

    if (a == null || b == null || a < 0 || b < 0) {
      showMessage(
        context,
        'Periksa kembali M3 Awal dan M3 Akhir.',
        error: true,
      );
      return;
    }

    // -------------------------------------------------------
    // VALIDASI M3 ANGKUT
    // -------------------------------------------------------
    //
    // Jika M3 Akhir lebih kecil dari M3 Awal,
    // M3 Angkut harus lebih besar dari M3 Awal.
    //
    // Contoh:
    // M3 Awal  = 3000
    // M3 Akhir = 1000
    // M3 Angkut = 9999
    //
    // M3 Pakai = (9999 - 3000) + 1000
    //          = 7999

    if (b < a && valAngkut <= a) {
      showMessage(
        context,
        'M3 Akhir lebih kecil dari M3 Awal. '
        'Isi M3 Angkut dengan nilai batas meter yang sesuai.',
        error: true,
      );
      return;
    }

    // -------------------------------------------------------
    // HITUNG M3 PAKAI
    // -------------------------------------------------------

    double hasilPakai;

    if (b >= a) {
      // Pembacaan normal.
      hasilPakai = b - a;
    } else {
      // Meter kembali ke angka lebih rendah.
      hasilPakai = (valAngkut - a) + b;
    }

    final valPakai = hasilPakai.round();

    // Perbarui nilai M3 Pakai di form.
    pakai.text = valPakai.toString();

    // -------------------------------------------------------
    // VALIDASI FOTO
    // -------------------------------------------------------

    if (photoBytes == null || photo == null) {
      showMessage(
        context,
        'Ambil foto meteran terlebih dahulu.',
        error: true,
      );
      return;
    }

    // -------------------------------------------------------
    // KONFIRMASI SEBELUM MENYIMPAN
    // -------------------------------------------------------

    final konfirmasi = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.help_outline_rounded,
                color: primaryColor,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Konfirmasi Pencatatan',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Apakah Anda yakin ingin menginput data pencatatan ini?',
              ),
              const SizedBox(height: 16),
              Text(
                'Sumber Air: ${selectedSource?['nm_sumber'] ?? '-'}',
              ),
              Text('Nomor Meteran: ${noMeteran ?? '-'}'),
              Text(
                'Tanggal: ${formatDate(selectedDate.toIso8601String())}',
              ),
              Text('M3 Awal: ${awal.text}'),
              Text('M3 Akhir: ${akhir.text}'),
              Text('M3 Angkut: ${valAngkut.round()}'),
              Text('M3 Pakai: ${valPakai}'),
              const SizedBox(height: 12),
              const Text(
                'Pastikan seluruh data sudah benar sebelum disimpan.',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('BATAL'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('YA, SIMPAN'),
            ),
          ],
        );
      },
    );

    if (konfirmasi != true || !mounted) return;

    setState(() => saving = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final rawUser = prefs.getString('user_data');

      String? ownerEmail;

      if (rawUser != null) {
        try {
          final userData = jsonDecode(rawUser);

          if (userData is Map) {
            ownerEmail = userData['email']?.toString();
          }
        } catch (_) {}
      }

      // -------------------------------------------------------
      // DATA PENCATATAN
      // -------------------------------------------------------

      final localRecord = <String, dynamic>{
        'local_id': DateTime.now()
            .microsecondsSinceEpoch
            .toString(),
        'owner_email': ownerEmail,
        'nm_sumber':
            selectedSource?['nm_sumber']?.toString() ?? '-',
        'fk_petugas_sumber': fkPetugasSumber,
        'fk_n_engine': fkMeteranInduk,
        'no_meteran': noMeteran,
        'm3_awal': a.round(),
        'm3_akhir': b.round(),
        'm3_angkat': valAngkut.round(),
        'm3_pakai': valPakai,
        'tgl_baca_meter': selectedDate.toIso8601String(),
        'foto_nama': photo!.name,
        'foto_base64': base64Encode(photoBytes!),
        'status_sinkronisasi': 'Tertunda',
      };

      // Simpan terlebih dahulu ke perangkat.
      await addOfflineRecord(localRecord);

      bool sent = false;

      try {
        await sendRecordToServer(localRecord);

        final queue = await getOfflineQueue();

        queue.removeWhere(
          (item) =>
              item['local_id'] == localRecord['local_id'],
        );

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
        pakai.clear();
        photo = null;
        photoBytes = null;
        m3AwalOtomatis = false;
      });

      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          'Gagal menyimpan data offline: $e',
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }


  // =========================================================
  // TAMPILAN FORM
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Input Meteran'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Icon(Icons.edit_note_rounded),
          ),
        ],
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.assignment_rounded,
                          color: primaryColor,
                          size: 25,
                        ),
                        SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'FORM PENCATATAN METER',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: darkColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Lengkapi data pembacaan meter dengan teliti sebelum menyimpan.',
                      style: TextStyle(
                        color: Color(0xFF718487),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF6F3),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: primaryColor,
                            size: 20,
                          ),
                          SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'Pastikan angka meter dan foto terlihat jelas.',
                              style: TextStyle(
                                fontSize: 12,
                                color: darkColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    if (loadingProfile)
                      const Center(
                        child: CircularProgressIndicator(),
                      )
                    else
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Lokasi Sumber',
                          prefixIcon: Icon(
                            Icons.water_drop_outlined,
                          ),
                        ),
                        child: Text(
                          selectedSource?['nm_sumber']?.toString() ??
                              selectedSource?['kd_sumber']?.toString() ??
                              '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: darkColor,
                          ),
                        ),
                      ),

                    const SizedBox(height: 14),

                    if (loadingMeteran)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (meteranTersedia.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1EE),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFF2D5CE),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: Colors.redAccent,
                            ),
                            SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Belum ada meteran yang terdaftar untuk sumber air ini. Hubungi Admin.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: darkColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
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
                          final nomor =
                              meter['no_meteran']?.toString() ??
                                  'Meteran';

                          final nama =
                              meter['nm_master_meter_induk']
                                  ?.toString();

                          return DropdownMenuItem<
                              Map<String, dynamic>>(
                            value: meter,
                            child: Text(
                              nama == null || nama.isEmpty
                                  ? nomor
                                  : '$nomor • $nama',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: saving
                            ? null
                            : (value) async {
                                if (value == null) return;

                                setState(() {
                                  selectedMeteran = value;

                                  fkMeteranInduk = int.tryParse(
                                    value['id_master_meter_induk']
                                        .toString(),
                                  );

                                  noMeteran =
                                      value['no_meteran']?.toString();

                                  awal.clear();
                                  m3AwalOtomatis = false;
                                });

                                if (fkMeteranInduk != null) {
                                  await loadPreviousReading();
                                }
                              },
                      ),

                    const SizedBox(height: 14),

                    InkWell(
                      onTap: saving ? null : chooseReadingDate,
                      borderRadius: BorderRadius.circular(15),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Tanggal Pencatatan',
                          prefixIcon: Icon(
                            Icons.calendar_month_rounded,
                          ),
                          suffixIcon: Icon(
                            Icons.arrow_drop_down_rounded,
                          ),
                        ),
                        child: Text(
                          formatDate(
                            selectedDate.toIso8601String(),
                          ),
                          style: const TextStyle(
                            color: darkColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: awal,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'M3 Awal',
                              prefixIcon: const Icon(
                                Icons.water_outlined,
                              ),
                              helperText: loadingPreviousReading
                                  ? 'Memuat riwayat sebelumnya...'
                                  : m3AwalOtomatis
                                      ? 'Diisi dari M3 Akhir sebelumnya'
                                      : 'Isi manual jika belum ada riwayat',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: akhir,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'M3 Akhir',
                              prefixIcon: Icon(Icons.water),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    TextField(
                      controller: angkut,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'M3 Angkat (Opsional)',
                        prefixIcon: Icon(
                          Icons.water_damage_outlined,
                        ),
                        helperText:
                            'Isi jika ada meteran angkat / pindah lokasi.',
                      ),
                    ),

                    const SizedBox(height: 14),

                    const Row(
                      children: [
                        Icon(
                          Icons.photo_camera_back_rounded,
                          color: primaryColor,
                          size: 21,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Foto Dokumentasi Meter',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: darkColor,
                          ),
                        ),
                        Spacer(),
                        Text(
                          'WAJIB',
                          style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFFB45A37),
                            fontWeight: FontWeight.w900,
                            letterSpacing: .7,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    TextField(
                      controller: pakai,
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'M3 Pakai (Otomatis)',
                        prefixIcon: Icon(
                          Icons.calculate_outlined,
                        ),
                        helperText:
                            'Hasil perhitungan otomatis.',
                      ),
                    ),

                    const SizedBox(height: 12),

                    Container(
                      height: 220,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F7F6),
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(
                          color: const Color(0xFFD9E8E5),
                        ),
                      ),
                      child: photoBytes == null
                          ? const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_a_photo_rounded,
                                    size: 43,
                                    color: primaryColor,
                                  ),
                                  SizedBox(height: 9),
                                  Text(
                                    'Belum ada foto meteran',
                                    style: TextStyle(
                                      color: darkColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Tekan tombol di bawah untuk mengambil foto',
                                    style: TextStyle(
                                      color: Color(0xFF718487),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.memory(
                                photoBytes!,
                                fit: BoxFit.contain,
                              ),
                            ),
                    ),

                    const SizedBox(height: 12),

                    OutlinedButton.icon(
                      onPressed: saving ? null : showPhotoOptions,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(
                        photoBytes == null
                            ? 'AMBIL FOTO / PILIH GALERI'
                            : 'GANTI FOTO METER',
                      ),
                    ),

                    if (photo != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          photo!.name,
                          textAlign: TextAlign.center,
                        ),
                      ),

                    const SizedBox(height: 22),

                    SizedBox(
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed:
                            saving || loadingProfile ? null : submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                        ),
                        icon: saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.cloud_upload_outlined,
                              ),
                        label: Text(
                          saving
                              ? 'MENYIMPAN DATA...'
                              : 'SIMPAN PENCATATAN',
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Data disimpan terlebih dahulu di perangkat. Jika offline, data akan menunggu hingga dapat disinkronkan.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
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
}
