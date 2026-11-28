import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._init();
  static Database? _database;

  DatabaseService._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('meterpro.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    // Tabel untuk menyimpan Master Meteran
    await db.execute('''
      CREATE TABLE master_meteran (
        id_master_meter_induk INTEGER PRIMARY KEY,
        fk_master_sumber TEXT,
        no_meteran TEXT,
        nm_master_meter_induk TEXT
      )
    ''');

    // Tabel untuk menyimpan Riwayat Pencatatan dari Server
    await db.execute('''
      CREATE TABLE riwayat_server (
        id_pencatatan_meter_induk INTEGER PRIMARY KEY,
        fk_n_engine TEXT,
        no_meteran TEXT,
        m3_awal REAL,
        m3_akhir REAL,
        m3_angkat REAL,
        tgl_baca_meter TEXT
      )
    ''');

    // Tabel untuk menyimpan Antrean Offline (Data baru yang belum terkirim)
    await db.execute('''
      CREATE TABLE antrean_offline (
        local_id TEXT PRIMARY KEY,
        owner_email TEXT,
        nm_sumber TEXT,
        fk_petugas_sumber TEXT,
        fk_n_engine TEXT,
        no_meteran TEXT,
        m3_awal REAL,
        m3_akhir REAL,
        m3_angkat REAL,
        m3_pakai REAL,
        tgl_baca_meter TEXT,
        foto_path TEXT,
        foto_nama TEXT,
        status_sinkronisasi TEXT
      )
    ''');
  }

  // ================= CRUD MASTER METERAN =================
  Future<void> clearMasterMeteran() async {
    final db = await instance.database;
    await db.delete('master_meteran');
  }

  Future<void> insertMasterMeteran(List<Map<String, dynamic>> list) async {
    final db = await instance.database;
    final batch = db.batch();
    for (var item in list) {
      // Gunakan ConflictAlgorithm.replace agar tidak terjadi duplikasi
      batch.insert('master_meteran', item, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit();
  }

  Future<List<Map<String, dynamic>>> getMasterMeteranBySumber(String idSumber) async {
    final db = await instance.database;
    return await db.query(
      'master_meteran',
      where: 'fk_master_sumber = ?',
      whereArgs: [idSumber],
    );
  }

  // ================= CRUD RIWAYAT SERVER =================
  Future<void> clearRiwayatServer() async {
    final db = await instance.database;
    await db.delete('riwayat_server');
  }

  Future<void> insertRiwayatServer(List<Map<String, dynamic>> list) async {
    final db = await instance.database;
    final batch = db.batch();
    for (var item in list) {
      // Pastikan nama kolom sesuai dengan tabel di atas
      batch.insert('riwayat_server', {
        'id_pencatatan_meter_induk': item['id_pencatatan_meter_induk'] ?? item['id'],
        'fk_n_engine': item['fk_n_engine'],
        'no_meteran': item['no_meteran'],
        'm3_awal': item['m3_awal'],
        'm3_akhir': item['m3_akhir'],
        'm3_angkat': item['m3_angkat'] ?? 0,
        'tgl_baca_meter': item['tgl_baca_meter'],
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit();
  }

  Future<List<Map<String, dynamic>>> getAllRiwayatServer() async {
    final db = await instance.database;
    return await db.query('riwayat_server');
  }

  // ================= CRUD ANTREAN OFFLINE =================
  Future<void> insertAntrean(Map<String, dynamic> record) async {
    final db = await instance.database;
    await db.insert('antrean_offline', record, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> getAntrean() async {
    final db = await instance.database;
    return await db.query('antrean_offline');
  }

  Future<void> deleteAntrean(String localId) async {
    final db = await instance.database;
    await db.delete('antrean_offline', where: 'local_id = ?', whereArgs: [localId]);
  }

  Future<void> clearAntrean() async {
    final db = await instance.database;
    await db.delete('antrean_offline');
  }
}