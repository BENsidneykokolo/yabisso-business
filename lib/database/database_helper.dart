import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/establishment.dart';
import '../models/dashboard_data.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('yabiso_business.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(path, version: 3, onCreate: _createDB, onUpgrade: _onUpgrade);
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE establishments (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        address TEXT,
        phone TEXT,
        url TEXT,
        publicUrl TEXT,
        token TEXT,
        port INTEGER DEFAULT 8081,
        publicKey TEXT,
        privateKey TEXT,
        certificate TEXT,
        connectedAt TEXT NOT NULL,
        isActive INTEGER NOT NULL DEFAULT 1,
        lastSyncData TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE dashboard_cache (
        establishmentId TEXT PRIMARY KEY,
        data TEXT NOT NULL,
        lastUpdated TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE remote_commands (
        id TEXT PRIMARY KEY,
        establishmentId TEXT NOT NULL,
        command TEXT NOT NULL,
        payload TEXT,
        sentAt TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        error TEXT
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      try { await db.execute('ALTER TABLE establishments ADD COLUMN url TEXT'); } catch (_) {}
      try { await db.execute('ALTER TABLE establishments ADD COLUMN token TEXT'); } catch (_) {}
      try { await db.execute('ALTER TABLE establishments ADD COLUMN port INTEGER DEFAULT 8081'); } catch (_) {}
    }
    if (oldVersion < 3) {
      try { await db.execute('ALTER TABLE establishments ADD COLUMN publicUrl TEXT'); } catch (_) {}
    }
  }

  Future<int> insertEstablishment(Establishment est) async {
    final db = await database;
    return await db.insert('establishments', est.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Establishment>> getEstablishments() async {
    final db = await database;
    final maps = await db.query('establishments', orderBy: 'connectedAt DESC');
    return maps.map((m) => Establishment.fromMap(m)).toList();
  }

  Future<Establishment?> getEstablishment(String id) async {
    final db = await database;
    final maps = await db.query('establishments', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Establishment.fromMap(maps.first);
  }

  Future<int> updateEstablishment(Establishment est) async {
    final db = await database;
    return await db.update('establishments', est.toMap(),
        where: 'id = ?', whereArgs: [est.id]);
  }

  Future<int> deleteEstablishment(String id) async {
    final db = await database;
    await db.delete('dashboard_cache', where: 'establishmentId = ?', whereArgs: [id]);
    await db.delete('remote_commands', where: 'establishmentId = ?', whereArgs: [id]);
    return await db.delete('establishments', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> cacheDashboardData(String establishmentId, DashboardData data) async {
    final db = await database;
    final dataMap = data.toMap();
    await db.insert(
      'dashboard_cache',
      {
        'establishmentId': establishmentId,
        'data': jsonEncode(dataMap),
        'lastUpdated': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<DashboardData?> getCachedDashboardData(String establishmentId) async {
    final db = await database;
    final maps = await db.query(
      'dashboard_cache',
      where: 'establishmentId = ?',
      whereArgs: [establishmentId],
    );
    if (maps.isEmpty) return null;
    try {
      final data = jsonDecode(maps.first['data'] as String) as Map<String, dynamic>;
      return DashboardData.fromMap(data);
    } catch (_) {
      return null;
    }
  }

  Future<void> insertRemoteCommand(RemoteCommand cmd) async {
    final db = await database;
    await db.insert('remote_commands', cmd.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<RemoteCommand>> getRemoteCommands(String establishmentId) async {
    final db = await database;
    final maps = await db.query(
      'remote_commands',
      where: 'establishmentId = ?',
      whereArgs: [establishmentId],
      orderBy: 'sentAt DESC',
    );
    return maps.map((m) => RemoteCommand.fromMap(m)).toList();
  }

  Future<List<Map<String, dynamic>>> getAllSales() async {
    final db = await database;
    try { return await db.query('sales'); } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> getAllProducts() async {
    final db = await database;
    try { return await db.query('products'); } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> getAllVendors() async {
    final db = await database;
    try { return await db.query('vendors'); } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> getAllExpenses() async {
    final db = await database;
    try { return await db.query('expenses'); } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> getAllPointages() async {
    final db = await database;
    try { return await db.query('pointages'); } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> getAllCustomers() async {
    final db = await database;
    try { return await db.query('customers'); } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> getAllSuppliers() async {
    final db = await database;
    try { return await db.query('suppliers'); } catch (_) { return []; }
  }
}
