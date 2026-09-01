import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/googleapis_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/dashboard_data.dart';
import '../database/database_helper.dart';

class GoogleDriveSyncService {
  static final GoogleDriveSyncService instance = GoogleDriveSyncService._();
  GoogleDriveSyncService._();

  Timer? _syncTimer;
  GoogleSignIn? _googleSignIn;
  AuthClient? _authClient;
  bool _isSyncing = false;
  String? _storeId;
  String? _lastSyncTime;

  bool get isSyncing => _isSyncing;
  String? get storeId => _storeId;
  String? get lastSyncTime => _lastSyncTime;
  bool get isSignedIn => _authClient != null;

  static const String _driveFolderName = 'YabissoSync';
  static const String _webClientId = '619625415079-tc4if41m9166l8jq4edp6jdad9lkpbga.apps.googleusercontent.com';

  final _dashboardStreamController = StreamController<DashboardData>.broadcast();
  Stream<DashboardData> get dashboardStream => _dashboardStreamController.stream;

  final _connectionStatusController = StreamController<String>.broadcast();
  Stream<String> get connectionStatusStream => _connectionStatusController.stream;

  final _rawDataStreamController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get rawDataStream => _rawDataStreamController.stream;

  final _subscriptionStatusController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get subscriptionStatusStream => _subscriptionStatusController.stream;

  Map<String, dynamic>? _lastSubscriptionStatus;
  Map<String, dynamic>? get lastSubscriptionStatus => _lastSubscriptionStatus;

  String? _lastSignInError;
  String? get lastSignInError => _lastSignInError;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _storeId = prefs.getString('store_id') ?? prefs.getString('gdrive_store_id');
    _lastSyncTime = prefs.getString('gdrive_last_sync');
    _googleSignIn = GoogleSignIn(
      clientId: _webClientId,
      scopes: [
        'email',
        'profile',
        'https://www.googleapis.com/auth/drive.file',
      ],
      signInOption: SignInOption.standard,
    );

    final wasConnected = prefs.getBool('gdrive_connected') ?? false;
    if (wasConnected) {
      await _trySilentSignIn();
    }
  }

  Future<void> _trySilentSignIn() async {
    try {
      final account = await _googleSignIn!.signInSilently();
      if (account == null) return;

      final auth = await account.authentication;
      final accessToken = auth.accessToken;
      if (accessToken == null || accessToken.isEmpty) return;

      _authClient = authenticatedClient(
        http.Client(),
        AccessCredentials(
          AccessToken(
            'Bearer',
            accessToken,
            DateTime.now().toUtc().add(const Duration(hours: 1)),
          ),
          null,
          ['https://www.googleapis.com/auth/drive.file'],
        ),
      );

      debugPrint('Google Drive silent sign-in successful for: ${account.email}');
      _connectionStatusController.add('Connecté via Google Drive');
    } catch (e) {
      debugPrint('Google Drive silent sign-in failed: $e');
    }
  }

  Future<bool> signInWithGoogle() async {
    _lastSignInError = null;
    try {
      try {
        await _googleSignIn!.disconnect();
      } catch (_) {}
      final account = await _googleSignIn!.signIn();
      if (account == null) {
        _lastSignInError = 'Connexion annulée par l\'utilisateur';
        return false;
      }

      final auth = await account.authentication;
      final accessToken = auth.accessToken;

      if (accessToken == null || accessToken.isEmpty) {
        _lastSignInError = 'Impossible d\'obtenir le token d\'accès';
        return false;
      }

      _authClient = authenticatedClient(
        http.Client(),
        AccessCredentials(
          AccessToken(
            'Bearer',
            accessToken,
            DateTime.now().toUtc().add(const Duration(hours: 1)),
          ),
          null,
          ['https://www.googleapis.com/auth/drive.file'],
        ),
      );

      debugPrint('Google Drive Sign-In successful for: ${account.email}');
      _connectionStatusController.add('Connecté via Google Drive');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('gdrive_connected', true);
      return true;
    } catch (e) {
      debugPrint('Google Drive Sign-In error: $e');
      if (e.toString().contains('sign_in_failed') || e.toString().contains('SIGN_IN_REQUIRED')) {
        _lastSignInError = 'Échec de connexion Google Drive. Vérifiez que:\n1. Un compte Google est configuré\n2. Google Play Services est à jour\n3. Connexion Internet active';
      } else if (e.toString().contains('network_error') || e.toString().contains('SocketException')) {
        _lastSignInError = 'Erreur réseau. Vérifiez votre connexion Internet.';
      } else {
        _lastSignInError = 'Erreur: ${e.toString().substring(0, e.toString().length > 100 ? 100 : e.toString().length)}';
      }
      return false;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn?.signOut();
    _authClient = null;
    stopSync();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('gdrive_connected', false);
    _connectionStatusController.add('Déconnecté');
  }

  void setStoreId(String storeId) {
    _storeId = storeId;
    _saveStoreId();
  }

  Future<void> _saveStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('store_id', _storeId!);
    await prefs.setString('gdrive_store_id', _storeId!);
  }

  Future<bool> _hasConnectivity() async {
    final results = await Connectivity().checkConnectivity();
    return results.isNotEmpty && !results.every((r) => r == ConnectivityResult.none);
  }

  Future<void> startPeriodicSync({int intervalSeconds = 10}) async {
    stopSync();
    _syncTimer = Timer.periodic(
      Duration(seconds: intervalSeconds),
      (_) => syncNow(),
    );
    debugPrint('Google Drive sync started: every $intervalSeconds seconds');
    await syncNow();
  }

  void stopSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  Future<void> syncNow() async {
    if (_isSyncing || _authClient == null) return;

    if (_storeId == null || _storeId!.isEmpty) {
      _connectionStatusController.add('Boutique non configuree. Scannez le QR code Kassa.');
      debugPrint('Google Drive sync skipped: no storeId configured');
      return;
    }

    final hasNet = await _hasConnectivity();
    if (!hasNet) {
      _connectionStatusController.add('Pas de connexion Internet');
      return;
    }

    _isSyncing = true;
    _connectionStatusController.add('Synchronisation...');
    try {
      await pushAllData();
      final rawData = await _readAllLatestFiles();
      if (rawData.isNotEmpty) {
        _rawDataStreamController.add(rawData);
        final dashboard = _parseDashboardData(rawData);
        _dashboardStreamController.add(dashboard);

        final subStatus = _parseSubscriptionStatus(rawData);
        _lastSubscriptionStatus = subStatus;
        _subscriptionStatusController.add(subStatus);
        final prefs2 = await SharedPreferences.getInstance();
        await prefs2.setBool('gdrive_has_subscription', subStatus['has_subscription'] ?? false);
        await prefs2.setString('gdrive_subscription_plan', subStatus['plan'] ?? '');
        await prefs2.setString('gdrive_subscription_expires', subStatus['expires_at'] ?? '');
        await prefs2.setBool('gdrive_subscription_is_valid', subStatus['is_valid'] ?? false);
        await prefs2.setBool('gdrive_subscription_is_unlimited', subStatus['is_unlimited'] ?? false);

        await DatabaseHelper.instance.cacheDashboardData(_storeId ?? '', dashboard);
      }

      _lastSyncTime = DateTime.now().toIso8601String();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('gdrive_last_sync', _lastSyncTime!);
      _connectionStatusController.add('Synchronisé à ${_formatTime(DateTime.now())}');
      debugPrint('Google Drive sync completed at $_lastSyncTime');
    } catch (e) {
      debugPrint('Google Drive sync error: $e');
      _connectionStatusController.add('Erreur de sync: $e');
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> syncAfterAction() async {
    if (_authClient == null) return;
    final hasNet = await _hasConnectivity();
    if (!hasNet) {
      _connectionStatusController.add('Pas de connexion Internet');
      return;
    }
    _isSyncing = true;
    try {
      await pushAllData();
      await _readAllLatestFiles();
      _lastSyncTime = DateTime.now().toIso8601String();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('gdrive_last_sync', _lastSyncTime!);
      debugPrint('Action sync completed');
    } catch (e) {
      debugPrint('Action sync error: $e');
      _connectionStatusController.add('Erreur de sync: $e');
    } finally {
      _isSyncing = false;
    }
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<Map<String, dynamic>> _readAllLatestFiles() async {
    if (_authClient == null) return {};

    final driveApi = drive.DriveApi(_authClient!);
    final mainQuery = "name = '$_driveFolderName' and mimeType = 'application/vnd.google-apps.folder' and trashed = false";
    final mainResult = await driveApi.files.list(q: mainQuery);
    debugPrint('GDrive DEBUG: storeId = "$_storeId"');

    if (mainResult.files == null || mainResult.files!.isEmpty) {
      debugPrint('GDrive DEBUG: dossier racine introuvable');
      _connectionStatusController.add('Dossier racine Google Drive introuvable');
      return {};
    }

    final mainFolderId = mainResult.files!.first.id!;
    final storeFolderName = _storeId == null || _storeId!.isEmpty
        ? ''
        : (_storeId!.startsWith('STORE_') ? _storeId! : 'STORE_$_storeId');

    String folderId;
    if (storeFolderName.isNotEmpty) {
      final storeQuery = "name = '$storeFolderName' and '$mainFolderId' in parents and mimeType = 'application/vnd.google-apps.folder' and trashed = false";
      final storeResult = await driveApi.files.list(q: storeQuery);
      if (storeResult.files == null || storeResult.files!.isEmpty) {
        debugPrint('GDrive DEBUG: sous-dossier "$storeFolderName" introuvable');
        _connectionStatusController.add('Sous-dossier "$storeFolderName" introuvable sur Google Drive');
        return {};
      }
      folderId = storeResult.files!.first.id!;
    } else {
      folderId = mainFolderId;
    }

    final files = await driveApi.files.list(
      q: "'$folderId' in parents and trashed = false and name contains '_latest.json'",
      $fields: 'files(id,name)',
    );

    if (files.files == null || files.files!.isEmpty) {
      debugPrint('GDrive DEBUG: aucun fichier _latest.json trouvé');
      _connectionStatusController.add('Aucune donnee synchronisee trouvee sur Google Drive');
      return {};
    }

    final rawData = <String, dynamic>{};
    final latestFiles = <String, drive.File>{};

    for (final file in files.files!) {
      final fileName = file.name!;
      if (!fileName.endsWith('_latest.json')) continue;

      const suffix = '_latest.json';
      final baseName = fileName.substring(0, fileName.length - suffix.length);
      final lastUnderscore = baseName.lastIndexOf('_');
      if (lastUnderscore <= 0 || lastUnderscore == baseName.length - 1) continue;
      final dataType = baseName.substring(lastUnderscore + 1);
      if (dataType.isEmpty) continue;
      latestFiles[dataType] = file;
    }

    for (final entry in latestFiles.entries) {
      try {
        final media = await driveApi.files.get(
          entry.value.id!,
          downloadOptions: drive.DownloadOptions.fullMedia,
        ) as drive.Media;

        final List<int> bytes = [];
        await for (final chunk in media.stream) {
          bytes.addAll(chunk);
        }
        final content = utf8.decode(bytes);
        final data = jsonDecode(content);
        rawData[entry.key] = data;
      } catch (e) {
        debugPrint('Error reading ${entry.key}: $e');
      }
    }

    return rawData;
  }

  DashboardData _parseDashboardData(Map<String, dynamic> rawData) {
    debugPrint('GDrive DEBUG: _parseDashboardData keys = ${rawData.keys.toList()}');
    final dashboardJson = rawData['dashboard'] as Map<String, dynamic>?;
    final salesJson = rawData['sales'] as List<dynamic>? ?? [];
    final productsJson = rawData['products'] as List<dynamic>? ?? [];
    final vendorsJson = rawData['vendors'] as List<dynamic>? ?? [];
    final pointagesJson = rawData['pointages'] as List<dynamic>? ?? [];
    final expensesJson = rawData['expenses'] as List<dynamic>? ?? [];
    final customersJson = rawData['customers'] as List<dynamic>? ?? [];

    double revenueToday = 0;
    double revenueWeek = 0;
    double revenueMonth = 0;
    double costsToday = 0;
    double costsWeek = 0;
    double costsMonth = 0;
    double expensesToday = 0;
    double expensesMonth = 0;
    double profitToday = 0;
    double profitMonth = 0;
    double grossProfitToday = 0;
    double grossProfitMonth = 0;
    int salesToday = 0;
    int lowStock = 0;
    int outOfStock = 0;

    if (dashboardJson != null) {
      final revenue = dashboardJson['revenue'] as Map<String, dynamic>? ?? {};
      final costs = dashboardJson['costs'] as Map<String, dynamic>? ?? {};
      final profit = dashboardJson['profit'] as Map<String, dynamic>? ?? {};
      final salesCount = dashboardJson['sales_count'] as Map<String, dynamic>? ?? {};
      final totals = dashboardJson['totals'] as Map<String, dynamic>? ?? {};

      revenueToday = (revenue['today'] ?? 0).toDouble();
      revenueWeek = (revenue['week'] ?? 0).toDouble();
      revenueMonth = (revenue['month'] ?? 0).toDouble();
      costsToday = (costs['today'] ?? 0).toDouble();
      costsWeek = (costs['week'] ?? 0).toDouble();
      costsMonth = (costs['month'] ?? 0).toDouble();
      // Kassa dashboard JSON sends profit = revenue - costs (gross profit, without expenses)
      // Kassa analysis screen shows net profit = revenue - costs - expenses
      // Store gross profit from JSON; net profit calculated after expenses are accumulated
      grossProfitToday = (profit['today'] ?? 0).toDouble();
      grossProfitMonth = (profit['month'] ?? 0).toDouble();
      salesToday = salesCount['today'] ?? 0;
      lowStock = totals['low_stock'] ?? 0;
    } else {
      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day).toIso8601String();
      final weekStart = now.subtract(Duration(days: now.weekday - 1));
      final weekStartStr = DateTime(weekStart.year, weekStart.month, weekStart.day).toIso8601String();
      final monthStart = DateTime(now.year, now.month, 1).toIso8601String();

      for (final sale in salesJson) {
        final createdAt = sale['created_at'] ?? '';
        final total = (sale['total'] ?? 0).toDouble();
        if (createdAt.compareTo(todayStart) >= 0) {
          revenueToday += total;
          salesToday++;
        }
        if (createdAt.compareTo(weekStartStr) >= 0) revenueWeek += total;
        if (createdAt.compareTo(monthStart) >= 0) revenueMonth += total;
      }

      for (final product in productsJson) {
        final stock = product['stock'] ?? 0;
        final stockAlert = product['stock_alert'] ?? 10;
        if (stock <= 0) outOfStock++;
        else if (stock <= stockAlert) lowStock++;
      }
    }

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month, 1);
    final todayStartStr = DateTime(now.year, now.month, now.day).toIso8601String();
    final monthStartStr = DateTime(now.year, now.month, 1).toIso8601String();

    for (final expense in expensesJson) {
      final createdAt = expense['created_at'] ?? '';
      final amount = (expense['amount'] ?? 0).toDouble();
      if (createdAt.compareTo(todayStartStr) >= 0) expensesToday += amount;
      if (createdAt.compareTo(monthStartStr) >= 0) expensesMonth += amount;
    }

    // Calculate net profit to match Kassa's analysis screen:
    // profit = revenue - costs - expenses (if dashboardJson provided gross profit, subtract expenses;
    // otherwise calculate from revenue and costs)
    if (dashboardJson != null) {
      profitToday = grossProfitToday - expensesToday;
      profitMonth = grossProfitMonth - expensesMonth;
    } else {
      profitToday = revenueToday - costsToday - expensesToday;
      profitMonth = revenueMonth - costsMonth - expensesMonth;
    }

    final vendorLastAction = <String, String>{};
    final vendorLastTimestamp = <String, DateTime>{};
    for (final p in pointagesJson) {
      try {
        final ts = DateTime.parse(p['timestamp'].toString());
        if (ts.isAfter(todayStart)) {
          final vid = p['vendor_id'] ?? '';
          final action = p['action'] ?? '';
          final prevTs = vendorLastTimestamp[vid];
          if (prevTs == null || ts.isAfter(prevTs)) {
            vendorLastAction[vid] = action;
            vendorLastTimestamp[vid] = ts;
          }
        }
      } catch (_) {}
    }

    int presentCount = 0;
    int breakCount = 0;
    for (final action in vendorLastAction.values) {
      if (action == 'arrival' || action == 'break_end') presentCount++;
      if (action == 'break_start') breakCount++;
    }
    final totalVendors = vendorsJson.length;
    final absentCount = totalVendors - presentCount - breakCount;

    final alerts = <AlertItem>[];
    if (lowStock > 0) {
      alerts.add(AlertItem(
        id: 'stock_${now.millisecondsSinceEpoch}',
        type: 'warning',
        message: '$lowStock produit(s) en stock faible',
        timestamp: now,
      ));
    }
    if (outOfStock > 0) {
      alerts.add(AlertItem(
        id: 'oos_${now.millisecondsSinceEpoch}',
        type: 'warning',
        message: '$outOfStock produit(s) en rupture de stock',
        timestamp: now,
      ));
    }

    return DashboardData(
      establishmentId: _storeId ?? '',
      revenueToday: revenueToday,
      revenueWeek: revenueWeek,
      revenueMonth: revenueMonth,
      salesToday: salesToday,
      totalClients: customersJson.length,
      employeesPresent: presentCount,
      employeesAbsent: absentCount > 0 ? absentCount : 0,
      employeesOnBreak: breakCount,
      lowStockProducts: lowStock,
      outOfStockProducts: outOfStock,
      expensesToday: expensesToday,
      expensesMonth: expensesMonth,
      netProfitToday: profitToday,
      netProfitMonth: profitMonth,
      lastUpdated: DateTime.now(),
      alerts: alerts,
    );
  }

  Map<String, dynamic> _parseSubscriptionStatus(Map<String, dynamic> rawData) {
    final subJson = rawData['subscription_status'] as Map<String, dynamic>?;
    if (subJson == null) {
      return {
        'has_subscription': false,
        'plan': '',
        'expires_at': '',
        'is_valid': false,
        'is_unlimited': false,
        'updated_at': DateTime.now().toIso8601String(),
      };
    }
    final hasSub = subJson['has_subscription'] ?? false;
    final plan = (subJson['plan'] ?? '').toString();
    final expires = (subJson['expires_at'] ?? '').toString();
    final isValid = subJson['is_valid'] ?? false;
    final isUnlimited = subJson['is_unlimited'] ?? false;
    return {
      'has_subscription': hasSub,
      'plan': plan,
      'expires_at': expires,
      'is_valid': isValid,
      'is_unlimited': isUnlimited,
      'updated_at': subJson['updated_at'] ?? DateTime.now().toIso8601String(),
    };
  }

  Future<String> _getOrCreateFolder(drive.DriveApi driveApi) async {
    final mainQuery = "name = '$_driveFolderName' and mimeType = 'application/vnd.google-apps.folder' and trashed = false";
    final mainResult = await driveApi.files.list(q: mainQuery);

    String mainFolderId;
    if (mainResult.files != null && mainResult.files!.isNotEmpty) {
      mainFolderId = mainResult.files!.first.id!;
    } else {
      final mainFolder = drive.File()
        ..name = _driveFolderName
        ..mimeType = 'application/vnd.google-apps.folder';
      final created = await driveApi.files.create(mainFolder);
      mainFolderId = created.id!;
    }

    final storeFolderName = _storeId == null || _storeId!.isEmpty
        ? ''
        : (_storeId!.startsWith('STORE_') ? _storeId! : 'STORE_$_storeId');
    if (storeFolderName == 'STORE_' || storeFolderName.isEmpty) return mainFolderId;
    final storeQuery = "name = '$storeFolderName' and '$mainFolderId' in parents and mimeType = 'application/vnd.google-apps.folder' and trashed = false";
    final storeResult = await driveApi.files.list(q: storeQuery);
    if (storeResult.files != null && storeResult.files!.isNotEmpty) {
      return storeResult.files!.first.id!;
    }

    final storeFolder = drive.File()
      ..name = storeFolderName
      ..parents = [mainFolderId]
      ..mimeType = 'application/vnd.google-apps.folder';
    final created = await driveApi.files.create(storeFolder);
    return created.id!;
  }

  Future<List<Map<String, dynamic>>> fetchProducts() async {
    final rawData = await _readAllLatestFiles();
    final products = rawData['products'] as List<dynamic>? ?? [];
    return List<Map<String, dynamic>>.from(products);
  }

  Future<List<Map<String, dynamic>>> fetchVendors() async {
    final rawData = await _readAllLatestFiles();
    final vendors = rawData['vendors'] as List<dynamic>? ?? [];
    return List<Map<String, dynamic>>.from(vendors);
  }

  Future<List<Map<String, dynamic>>> fetchSales() async {
    final rawData = await _readAllLatestFiles();
    final sales = rawData['sales'] as List<dynamic>? ?? [];
    return List<Map<String, dynamic>>.from(sales);
  }

  Future<List<Map<String, dynamic>>> fetchCustomers() async {
    final rawData = await _readAllLatestFiles();
    final customers = rawData['customers'] as List<dynamic>? ?? [];
    return List<Map<String, dynamic>>.from(customers);
  }

  Future<List<Map<String, dynamic>>> fetchExpenses() async {
    final rawData = await _readAllLatestFiles();
    final expenses = rawData['expenses'] as List<dynamic>? ?? [];
    return List<Map<String, dynamic>>.from(expenses);
  }

  Future<List<Map<String, dynamic>>> fetchPointages() async {
    final rawData = await _readAllLatestFiles();
    final pointages = rawData['pointages'] as List<dynamic>? ?? [];
    return List<Map<String, dynamic>>.from(pointages);
  }

  Future<void> pushAllData() async {
    if (_isSyncing || _authClient == null) return;
    if (_storeId == null || _storeId!.isEmpty) {
      _connectionStatusController.add('Boutique non configuree');
      return;
    }

    final hasNet = await _hasConnectivity();
    if (!hasNet) {
      _connectionStatusController.add('Pas de connexion Internet');
      return;
    }

    _isSyncing = true;
    try {
      final driveApi = drive.DriveApi(_authClient!);
      final folderId = await _getOrCreateFolder(driveApi);
      final storeId = _storeId!;

      final db = DatabaseHelper.instance;

      List sales = [];
      List products = [];
      List vendors = [];
      List expenses = [];
      List pointages = [];
      List customers = [];
      List suppliers = [];

      try { sales = await db.getAllSales(); } catch (_) {}
      try { products = await db.getAllProducts(); } catch (_) {}
      try { vendors = await db.getAllVendors(); } catch (_) {}
      try { expenses = await db.getAllExpenses(); } catch (_) {}
      try { pointages = await db.getAllPointages(); } catch (_) {}
      try { customers = await db.getAllCustomers(); } catch (_) {}
      try { suppliers = await db.getAllSuppliers(); } catch (_) {}

      final salesJson = sales.map((s) => {
        'id': s.id,
        'vendor_id': s.vendorId,
        'total': s.total,
        'discount': s.discount,
        'received': s.received,
        'change_given': s.changeGiven,
        'created_at': s.createdAt,
      }).toList();

      final productsJson = products.map((p) => {
        'id': p.id,
        'name': p.name,
        'price': p.price,
        'cost_price': p.costPrice,
        'stock': p.stock,
        'stock_alert': p.stockAlert,
        'photo_path': p.photoPath,
        'supplier_id': p.supplierId,
        'category_id': p.categoryId,
        'created_at': p.createdAt,
      }).toList();

      final vendorsJson = vendors.map((v) => {
        'id': v.id,
        'name': v.name,
        'role': v.role,
        'pin_hash': v.pinHash,
        'color': v.color,
        'initials': v.initials,
        'created_at': v.createdAt,
      }).toList();

      final expensesJson = expenses.map((e) => {
        'id': e.id,
        'label': e.label,
        'amount': e.amount,
        'category': e.category,
        'created_at': e.createdAt,
      }).toList();

      final pointagesJson = pointages.map((p) => {
        'id': p.id,
        'vendor_id': p.vendorId,
        'vendor_name': p.vendorName,
        'action': p.action,
        'timestamp': p.timestamp.toIso8601String(),
        'notes': p.notes,
      }).toList();

      final customersJson = customers.map((c) => {
        'id': c.id,
        'name': c.name,
        'phone': c.phone,
        'email': c.email,
        'loyalty_points': c.loyaltyPoints,
        'created_at': c.createdAt,
      }).toList();

      final dataExports = <String, String>{
        'sales.json': jsonEncode(salesJson),
        'products.json': jsonEncode(productsJson),
        'vendors.json': jsonEncode(vendorsJson),
        'expenses.json': jsonEncode(expensesJson),
        'pointages.json': jsonEncode(pointagesJson),
        'customers.json': jsonEncode(customersJson),
        'sync_meta.json': jsonEncode({
          'store_id': storeId,
          'synced_at': DateTime.now().toIso8601String(),
          'version': '1.0.0',
          'source': 'proprio',
        }),
      };

      for (final entry in dataExports.entries) {
        final latestName = '${storeId}_${entry.key.replaceAll('.json', '')}_latest.json';
        final content = entry.value;
        final bytes = utf8.encode(content);
        final media = drive.Media(
          Stream.value(bytes),
          bytes.length,
          contentType: 'application/json',
        );

        final existing = await driveApi.files.list(
          q: "name = '$latestName' and '$folderId' in parents and trashed = false",
        );

        if (existing.files != null && existing.files!.isNotEmpty) {
          await driveApi.files.update(
            drive.File(),
            existing.files!.first.id!,
            uploadMedia: media,
            uploadOptions: drive.UploadOptions.resumable,
          );
        } else {
          final file = drive.File()
            ..name = latestName
            ..parents = [folderId]
            ..description = 'Yabisso Proprio backup - $storeId';

          await driveApi.files.create(
            file,
            uploadMedia: media,
            uploadOptions: drive.UploadOptions.resumable,
          );
        }
      }

      _lastSyncTime = DateTime.now().toIso8601String();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('gdrive_last_sync', _lastSyncTime!);
    } catch (e) {
      debugPrint('Proprio push error: $e');
    } finally {
      _isSyncing = false;
    }
  }

  void dispose() {
    stopSync();
    _dashboardStreamController.close();
    _connectionStatusController.close();
    _rawDataStreamController.close();
    _subscriptionStatusController.close();
    _authClient?.close();
  }
}
