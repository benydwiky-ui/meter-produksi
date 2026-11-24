// Halaman Profil Petugas
// Dipisahkan dari main.dart tanpa mengubah isi widget dan alur fiturnya.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/helpers.dart';
import '../services/offline_service.dart';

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
