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

    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        color TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE suppliers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        address TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        id TEXT PRIMARY KEY,
        key TEXT NOT NULL,
        value TEXT,
        updatedAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE inventory_history (
        id TEXT PRIMARY KEY,
        productId TEXT NOT NULL,
        productName TEXT NOT NULL,
        oldQuantity INTEGER NOT NULL,
        newQuantity INTEGER NOT NULL,
        reason TEXT NOT NULL,
        vendorId TEXT,
        vendorName TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE customer_bonuses (
        id TEXT PRIMARY KEY,
        customerId TEXT NOT NULL,
        points INTEGER NOT NULL,
        action TEXT NOT NULL,
        saleId TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE customer_transactions (
        id TEXT PRIMARY KEY,
        customerId TEXT NOT NULL,
        type TEXT NOT NULL,
        points INTEGER NOT NULL,
        description TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE float_deposits (
        id TEXT PRIMARY KEY,
        amount REAL NOT NULL,
        vendorId TEXT,
        vendorName TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE promotions (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        discount REAL NOT NULL,
        startDate TEXT NOT NULL,
        endDate TEXT NOT NULL,
        isActive INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE coupons (
        id TEXT PRIMARY KEY,
        code TEXT NOT NULL UNIQUE,
        discount REAL NOT NULL,
        isValid INTEGER NOT NULL DEFAULT 1,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE marketing_campaigns (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        message TEXT NOT NULL,
        audience TEXT NOT NULL,
        sentAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE marketing_segments (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        filter TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE marketing_settings (
        id TEXT PRIMARY KEY,
        key TEXT NOT NULL,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE whatsapp_channels (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        isActive INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE product_units (
        id TEXT PRIMARY KEY,
        productId TEXT NOT NULL,
        unitName TEXT NOT NULL,
        conversionFactor REAL NOT NULL,
        price REAL NOT NULL,
        isBase INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE product_stock (
        id TEXT PRIMARY KEY,
        productId TEXT NOT NULL,
        quantity REAL NOT NULL DEFAULT 0,
        minThreshold REAL NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE product_compositions (
        id TEXT PRIMARY KEY,
        productId TEXT NOT NULL,
        ingredientId TEXT NOT NULL,
        ingredientName TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE decondition_history (
        id TEXT PRIMARY KEY,
        productId TEXT NOT NULL,
        productName TEXT NOT NULL,
        parentUnitName TEXT NOT NULL,
        childUnitName TEXT NOT NULL,
        parentQtyOpened INTEGER NOT NULL,
        childQtyAdded INTEGER NOT NULL,
        vendorId TEXT,
        vendorName TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE local_store_sessions (
        id TEXT PRIMARY KEY,
        storeId TEXT NOT NULL,
        data TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE local_customer_sessions (
        id TEXT PRIMARY KEY,
        customerId TEXT NOT NULL,
        storeId TEXT NOT NULL,
        data TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE local_carts (
        id TEXT PRIMARY KEY,
        storeId TEXT NOT NULL,
        data TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE local_orders (
        id TEXT PRIMARY KEY,
        storeId TEXT NOT NULL,
        data TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE wifi_settings (
        id TEXT PRIMARY KEY,
        ssid TEXT NOT NULL,
        password TEXT,
        isActive INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE sales (
        id TEXT PRIMARY KEY,
        vendorId TEXT,
        total REAL NOT NULL,
        discount REAL NOT NULL DEFAULT 0,
        received REAL NOT NULL,
        change_given REAL NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE products (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        cost_price REAL,
        stock INTEGER NOT NULL DEFAULT 0,
        stock_alert INTEGER NOT NULL DEFAULT 10,
        photo_path TEXT,
        supplier_id TEXT,
        category_id TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE vendors (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        role TEXT,
        pin_hash TEXT,
        color TEXT,
        initials TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sale_items (
        id TEXT PRIMARY KEY,
        sale_id TEXT NOT NULL,
        product_id TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit_price REAL NOT NULL,
        original_price REAL NOT NULL,
        discount_amount REAL NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id TEXT PRIMARY KEY,
        label TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pointages (
        id TEXT PRIMARY KEY,
        vendor_id TEXT NOT NULL,
        vendor_name TEXT NOT NULL,
        action TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE customers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        loyalty_points INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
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
    if (oldVersion < 4) {
      final tables = [
        'categories', 'suppliers', 'settings', 'inventory_history',
        'customer_bonuses', 'customer_transactions', 'float_deposits',
        'promotions', 'coupons', 'marketing_campaigns', 'marketing_segments',
        'marketing_settings', 'whatsapp_channels', 'product_units', 'product_stock',
        'product_compositions', 'decondition_history', 'local_store_sessions',
        'local_customer_sessions', 'local_carts', 'local_orders', 'wifi_settings',
        'sales', 'products', 'vendors', 'sale_items', 'expenses', 'pointages', 'customers'
      ];
      for (final table in tables) {
        try { await db.execute('CREATE TABLE IF NOT EXISTS $table (id TEXT PRIMARY KEY)'); } catch (_) {}
      }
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

  Future<int> syncUpsert(String table, Map<String, dynamic> data) async {
    final db = await database;
    return await db.insert(table, data, conflictAlgorithm: ConflictAlgorithm.replace);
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
