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
          ? list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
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
            cachedSources = cachedList.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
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
        showMessage(context, 'Profil/sumber belum tersedia. Buka aplikasi saat online.', error: true);
      }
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
      final cocok = items.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).where((meter) =>
              meter['fk_master_sumber']?.toString() == idSumberTerpilih &&
              meter['id_master_meter_induk'] != null).toList();

      if (!mounted) return;
      setState(() {
        meteranTersedia = cocok;
        if (cocok.isNotEmpty) {
          selectedMeteran = cocok.first;
          fkMeteranInduk = int.tryParse(cocok.first['id_master_meter_induk'].toString());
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
    if (c != null && c > 0) {
      hasil = (c - a) + b;
    } else {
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
      setState(() => selectedDate = DateTime(picked.year, picked.month, picked.day, DateTime.now().hour, DateTime.now().minute));
    }
  }

  Future<void> choosePhoto(ImageSource source) async {
    try {
      final selected = await picker.pickImage(source: source, imageQuality: 55, maxWidth: 1600);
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
          ListTile(leading: const Icon(Icons.camera_alt_outlined, color: primaryColor), title: const Text('Ambil Foto dengan Kamera'), onTap: () { Navigator.pop(sheetContext); choosePhoto(ImageSource.camera); }),
          ListTile(leading: const Icon(Icons.photo_library_outlined, color: primaryColor), title: const Text('Pilih dari Galeri'), onTap: () { Navigator.pop(sheetContext); choosePhoto(ImageSource.gallery); }),
        ]),
      ),
    );
  }

  
Future<void> submit() async {
  if (saving) return;

  final a = double.tryParse(awal.text.trim().replaceAll(',', '.'));
  final b = double.tryParse(akhir.text.trim().replaceAll(',', '.'));

  // Validasi data sebelum menampilkan konfirmasi
  if (selectedSource == null) {
    showMessage(context, 'Pilih sumber air terlebih dahulu.', error: true);
    return;
  }

  if (fkMeteranInduk == null) {
    showMessage(context, 'Meteran untuk sumber air ini belum disetel oleh Admin.', error: true);
    return;
  }

  if (fkPetugasSumber == null || fkPetugasSumber!.isEmpty) {
    showMessage(context, 'Kode fk_petugas_sumber tidak ditemukan.', error: true);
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

  // Tampilkan dialog konfirmasi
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
            Icon(Icons.help_outline_rounded, color: primaryColor),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Konfirmasi Pencatatan',
                style: TextStyle(fontWeight: FontWeight.bold),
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

            Text('Sumber Air: ${selectedSource?['nm_sumber'] ?? '-'}'),
            Text('Nomor Meteran: ${noMeteran ?? '-'}'),
            Text('Tanggal: ${formatDate(selectedDate.toIso8601String())}'),
            Text('M3 Awal: ${awal.text}'),
            Text('M3 Akhir: ${akhir.text}'),
            Text('M3 Angkat: ${angkut.text.isEmpty ? '0' : angkut.text}'),
            Text('M3 Pakai: ${pakai.text}'),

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

  // Jika pengguna memilih Batal, proses dihentikan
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

    final valAngkut = double.tryParse(angkut.text) ?? 0;
    final valPakai = double.tryParse(pakai.text) ?? 0;

    final localRecord = <String, dynamic>{
      'local_id': DateTime.now().microsecondsSinceEpoch.toString(),
      'owner_email': ownerEmail,
      'nm_sumber': selectedSource?['nm_sumber']?.toString() ?? '-',
      'fk_petugas_sumber': fkPetugasSumber,
      'fk_n_engine': fkMeteranInduk,
      'no_meteran': noMeteran,
      'm3_awal': a.round(),
      'm3_akhir': b.round(),
      'm3_angkat': valAngkut.round(),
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
      queue.removeWhere(
        (item) => item['local_id'] == localRecord['local_id'],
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
      photo = null;
      photoBytes = null;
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Input Meteran'), actions: const [Padding(padding: EdgeInsets.only(right: 16), child: Icon(Icons.edit_note_rounded))]),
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
                const Row(children: [Icon(Icons.assignment_rounded, color: primaryColor, size: 25), SizedBox(width: 9), Expanded(child: Text('FORM PENCATATAN METER', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: darkColor)))]),
                const SizedBox(height: 8),
                const Text('Lengkapi data pembacaan meter dengan teliti sebelum menyimpan.', style: TextStyle(color: Color(0xFF718487), height: 1.45)),
                const SizedBox(height: 18),
                Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: const Color(0xFFEAF6F3), borderRadius: BorderRadius.circular(14)), child: const Row(children: [Icon(Icons.info_outline_rounded, color: primaryColor, size: 20), SizedBox(width: 9), Expanded(child: Text('Pastikan angka meter dan foto terlihat jelas.', style: TextStyle(fontSize: 12, color: darkColor, fontWeight: FontWeight.w600)))])),
                const SizedBox(height: 18),
                if (loadingProfile) const Center(child: CircularProgressIndicator()) else InputDecorator(decoration: const InputDecoration(labelText: 'Lokasi Sumber', prefixIcon: Icon(Icons.water_drop_outlined)), child: Text(selectedSource?['nm_sumber']?.toString() ?? selectedSource?['kd_sumber']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.w800, color: darkColor))),
                const SizedBox(height: 14),
                if (loadingMeteran) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Center(child: CircularProgressIndicator()))
                else if (meteranTersedia.isEmpty) Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: const Color(0xFFFFF1EE), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFF2D5CE))), child: const Row(children: [Icon(Icons.warning_amber_rounded, color: Colors.redAccent), SizedBox(width: 9), Expanded(child: Text('Belum ada meteran yang terdaftar untuk sumber air ini. Hubungi Admin.', style: TextStyle(fontSize: 12, color: darkColor, fontWeight: FontWeight.w600)))]))
                else DropdownButtonFormField<Map<String, dynamic>>(
                  initialValue: selectedMeteran, isExpanded: true, decoration: const InputDecoration(labelText: 'Pilih Meteran', prefixIcon: Icon(Icons.speed_rounded)),
                  items: meteranTersedia.map((meter) { final nomor = meter['no_meteran']?.toString() ?? 'Meteran'; final nama = meter['nm_master_meter_induk']?.toString(); return DropdownMenuItem<Map<String, dynamic>>(value: meter, child: Text(nama == null || nama.isEmpty ? nomor : '$nomor • $nama', overflow: TextOverflow.ellipsis)); }).toList(),
                  onChanged: saving ? null : (value) { if (value == null) return; setState(() { selectedMeteran = value; fkMeteranInduk = int.tryParse(value['id_master_meter_induk'].toString()); noMeteran = value['no_meteran']?.toString(); }); },
                ),
                const SizedBox(height: 14),
                InkWell(onTap: saving ? null : chooseReadingDate, borderRadius: BorderRadius.circular(15), child: InputDecorator(decoration: const InputDecoration(labelText: 'Tanggal Pencatatan', prefixIcon: Icon(Icons.calendar_month_rounded), suffixIcon: Icon(Icons.arrow_drop_down_rounded)), child: Text(formatDate(selectedDate.toIso8601String()), style: const TextStyle(color: darkColor, fontWeight: FontWeight.w700)))),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: TextField(controller: awal, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'M3 Awal', prefixIcon: Icon(Icons.water_outlined)))),
                  const SizedBox(width: 12),
                  Expanded(child: TextField(controller: akhir, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'M3 Akhir', prefixIcon: Icon(Icons.water)))),
                ]),
                const SizedBox(height: 14),
                TextField(controller: angkut, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'M3 Angkat (Opsional)', prefixIcon: Icon(Icons.water_damage_outlined), helperText: 'Isi jika ada meteran angkat / pindah lokasi.')),
                const SizedBox(height: 14),
                const Row(children: [Icon(Icons.photo_camera_back_rounded, color: primaryColor, size: 21), SizedBox(width: 8), Text('Foto Dokumentasi Meter', style: TextStyle(fontWeight: FontWeight.w800, color: darkColor)), Spacer(), Text('WAJIB', style: TextStyle(fontSize: 10, color: Color(0xFFB45A37), fontWeight: FontWeight.w900, letterSpacing: .7))]),
                const SizedBox(height: 10),
                TextField(controller: pakai, readOnly: true, decoration: const InputDecoration(labelText: 'M3 Pakai (Otomatis)', prefixIcon: Icon(Icons.calculate_outlined), helperText: 'Hasil perhitungan otomatis.')),
                Container(
                  height: 220, width: double.infinity, decoration: BoxDecoration(color: const Color(0xFFF1F7F6), borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFD9E8E5))),
                  child: photoBytes == null ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.add_a_photo_rounded, size: 43, color: primaryColor), SizedBox(height: 9), Text('Belum ada foto meteran', style: TextStyle(color: darkColor, fontWeight: FontWeight.w700)), SizedBox(height: 4), Text('Tekan tombol di bawah untuk mengambil foto', style: TextStyle(color: Color(0xFF718487), fontSize: 11))])) : ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.memory(photoBytes!, fit: BoxFit.contain)),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(onPressed: saving ? null : showPhotoOptions, icon: const Icon(Icons.camera_alt_outlined), label: Text(photoBytes == null ? 'AMBIL FOTO / PILIH GALERI' : 'GANTI FOTO METER')),
                if (photo != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(photo!.name, textAlign: TextAlign.center)),
                const SizedBox(height: 22),
                SizedBox(height: 50, child: ElevatedButton.icon(onPressed: saving || loadingProfile ? null : submit, style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white), icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.cloud_upload_outlined), label: Text(saving ? 'MENYIMPAN DATA...' : 'SIMPAN PENCATATAN'))),
                const SizedBox(height: 8),
                const Text('Data disimpan terlebih dahulu di perangkat. Jika offline, data akan menunggu hingga dapat disinkronkan.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.grey)),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
}