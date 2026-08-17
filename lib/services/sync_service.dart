import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/dashboard_data.dart';
import '../database/database_helper.dart';
import '../models/establishment.dart';

enum ConnectionMethod { wifi, lan, remote, offline }

class SyncService {
  static final SyncService instance = SyncService._init();
  SyncService._init();

  final _dashboardStreamController = StreamController<DashboardData>.broadcast();
  Stream<DashboardData> get dashboardStream => _dashboardStreamController.stream;

  final _connectionStatusController = StreamController<String>.broadcast();
  Stream<String> get connectionStatusStream => _connectionStatusController.stream;

  Timer? _syncTimer;
  ConnectionMethod _currentMethod = ConnectionMethod.offline;
  ConnectionMethod get currentMethod => _currentMethod;
  String? _lastError;
  String? get lastError => _lastError;
  String? _activeUrl;
  int _consecutiveFailures = 0;
  String? _lastConnectionInfo;

  Future<void> startSync(Establishment establishment) async {
    _syncTimer?.cancel();
    _consecutiveFailures = 0;
    _fetchDashboardData(establishment);

    final prefs = await SharedPreferences.getInstance();
    final frequencyKey = prefs.getString('sync_frequency') ?? '15s';
    final seconds = _parseFrequency(frequencyKey);

    _syncTimer = Timer.periodic(Duration(seconds: seconds), (_) {
      _fetchDashboardData(establishment);
    });
  }

  int _parseFrequency(String key) {
    switch (key) {
      case '1m':
      case '1 min':
        return 60;
      case '5m':
      case '5 min':
        return 300;
      case '15m':
      case '15 min':
        return 900;
      case '30m':
      case '30 min':
        return 1800;
      case '1h':
      case '1 h':
      case '1 heure':
        return 3600;
      default: return 15;
    }
  }

  void stopSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  Future<void> _fetchDashboardData(Establishment establishment) async {
    if (establishment.url == null || establishment.token == null) {
      _lastError = 'Pas de connexion configuree';
      _connectionStatusController.add(_lastError!);
      return;
    }

    // Build list of URLs to try: active (cached), local, then public
    final urls = <_UrlCandidate>[];
    if (_activeUrl != null) {
      urls.add(_UrlCandidate(_activeUrl!, 'Cache', ConnectionMethod.wifi));
    }
    
    final localUrl = establishment.url!;
    if (!urls.any((u) => u.url == localUrl)) {
      urls.add(_UrlCandidate(localUrl, 'Local', ConnectionMethod.wifi));
    }
    
    // Try public URL (from QR code or manual entry)
    final publicUrl = establishment.publicUrl;
    if (publicUrl != null && !urls.any((u) => u.url == publicUrl)) {
      urls.add(_UrlCandidate(publicUrl, 'Public', ConnectionMethod.remote));
    }

    for (final candidate in urls) {
      try {
        final success = await _tryFetchDashboard(candidate.url, establishment);
        if (success) {
          _activeUrl = candidate.url;
          _currentMethod = candidate.method;
          _lastConnectionInfo = candidate.label;
          _consecutiveFailures = 0;
          return;
        }
      } catch (_) {}
    }

    // All URLs failed
    _consecutiveFailures++;
    _lastError = _consecutiveFailures > 3
        ? 'Serveur inaccessible ($_consecutiveFailures echecs)'
        : 'Serveur inaccessible';
    _currentMethod = ConnectionMethod.offline;
    _connectionStatusController.add(_lastError!);
    
    final cached = await DatabaseHelper.instance.getCachedDashboardData(establishment.id);
    if (cached != null) {
      _dashboardStreamController.add(cached);
    }
  }

  Future<bool> _tryFetchDashboard(String url, Establishment establishment) async {
    try {
      // Longer timeout for remote connections (15s vs 8s)
      final isRemote = !url.startsWith('http://192.168.') && !url.startsWith('http://10.');
      final timeout = Duration(seconds: isRemote ? 15 : 8);

      final response = await http.get(
        Uri.parse('$url/api/owner/dashboard'),
        headers: {
          'Authorization': 'Bearer ${establishment.token}',
          'Content-Type': 'application/json',
        },
      ).timeout(timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final kpi = data['kpi'] as Map<String, dynamic>? ?? {};
        final inventory = data['inventory'] as Map<String, dynamic>? ?? {};
        final customers = data['customers'] as Map<String, dynamic>? ?? {};

        final now = DateTime.now();

        final alerts = <AlertItem>[];
        final lowStock = (inventory['low_stock'] ?? 0) is int ? inventory['low_stock'] as int : int.tryParse('${inventory['low_stock']}') ?? 0;
        final outOfStock = (inventory['out_of_stock'] ?? 0) is int ? inventory['out_of_stock'] as int : int.tryParse('${inventory['out_of_stock']}') ?? 0;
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

        final salesToday = kpi['sales_today'] ?? 0;
        if (salesToday == 0) {
          alerts.add(AlertItem(
            id: 'no_sales_${now.millisecondsSinceEpoch}',
            type: 'info',
            message: 'Aucune vente enregistree aujourd\'hui',
            timestamp: now,
          ));
        }

        final vendorsTotal = data['vendors'] as Map<String, dynamic>? ?? {};
        final pointages = data['pointages'] as List<dynamic>?;

        final presentCount = _countPresent(pointages, vendorsTotal);
        final breakCount = _countOnBreak(pointages);
        final totalVendors = (vendorsTotal['total'] ?? 0) is int ? vendorsTotal['total'] as int : int.tryParse('${vendorsTotal['total']}') ?? 0;
        final absentCount = totalVendors - presentCount - breakCount;

        final dashboardData = DashboardData(
          establishmentId: establishment.id,
          revenueToday: (kpi['revenue_today'] ?? 0).toDouble(),
          revenueWeek: (kpi['revenue_week'] ?? 0).toDouble(),
          revenueMonth: (kpi['revenue_month'] ?? 0).toDouble(),
          salesToday: kpi['sales_today'] ?? 0,
          totalClients: customers['total'] ?? 0,
          tablesOccupied: 0,
          tablesTotal: 0,
          pendingOrders: 0,
          mobileMoneyPayments: 0,
          cashPayments: salesToday,
          cardPayments: 0,
          ordersInPreparation: 0,
          avgPreparationTime: 0,
          delayedOrders: 0,
          drinksInPreparation: 0,
          lowStockProducts: lowStock,
          outOfStockProducts: outOfStock,
          employeesPresent: presentCount,
          employeesAbsent: absentCount > 0 ? absentCount : 0,
          employeesOnBreak: breakCount,
          expensesToday: (kpi['expenses_today'] ?? 0).toDouble(),
          expensesMonth: (kpi['expenses_month'] ?? 0).toDouble(),
          netProfitToday: (kpi['net_profit_today'] ?? 0).toDouble(),
          netProfitMonth: (kpi['net_profit_month'] ?? 0).toDouble(),
          lastUpdated: now,
          alerts: alerts,
        );

        _lastError = null;
        _dashboardStreamController.add(dashboardData);

        await DatabaseHelper.instance.cacheDashboardData(establishment.id, dashboardData);
        return true;
      } else if (response.statusCode == 401) {
        _lastError = 'Token invalide. Re-scanez le QR Code.';
        _currentMethod = ConnectionMethod.offline;
        _connectionStatusController.add(_lastError!);
        return true; // Stop trying, auth error
      }
      return false;
    } on TimeoutException {
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> sendCommand(String establishmentId, String command, Map<String, dynamic>? payload) async {
    final establishment = await DatabaseHelper.instance.getEstablishment(establishmentId);
    if (establishment == null || establishment.token == null) return false;

    final urls = <String>[];
    if (_activeUrl != null) urls.add(_activeUrl!);
    if (establishment.url != null && !urls.contains(establishment.url)) urls.add(establishment.url!);
    if (establishment.publicUrl != null && !urls.contains(establishment.publicUrl)) urls.add(establishment.publicUrl!);

    for (final url in urls) {
      try {
        final isRemote = !url.startsWith('http://192.168.') && !url.startsWith('http://10.');
        final response = await http.post(
          Uri.parse('$url/api/owner/command'),
          headers: {
            'Authorization': 'Bearer ${establishment.token}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'command': command,
            'payload': payload,
          }),
        ).timeout(Duration(seconds: isRemote ? 15 : 10));

        if (response.statusCode == 200) return true;
      } catch (_) {}
    }
    return false;
  }

  void dispose() {
    _syncTimer?.cancel();
    _dashboardStreamController.close();
    _connectionStatusController.close();
  }

  // === CRUD HELPERS ===
  Future<List<Map<String, dynamic>>> fetchProducts(Establishment establishment) async {
    if (establishment.token == null) return [];
    final urls = <String>[];
    if (_activeUrl != null) urls.add(_activeUrl!);
    if (establishment.url != null && !urls.contains(establishment.url)) urls.add(establishment.url!);
    if (establishment.publicUrl != null && !urls.contains(establishment.publicUrl)) urls.add(establishment.publicUrl!);

    for (final url in urls) {
      try {
        final response = await http.get(
          Uri.parse('$url/api/owner/products'),
          headers: {'Authorization': 'Bearer ${establishment.token}'},
        ).timeout(const Duration(seconds: 10));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          return List<Map<String, dynamic>>.from(data['products'] ?? []);
        }
      } catch (_) {}
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> fetchVendors(Establishment establishment) async {
    if (establishment.token == null) return [];
    final urls = <String>[];
    if (_activeUrl != null) urls.add(_activeUrl!);
    if (establishment.url != null && !urls.contains(establishment.url)) urls.add(establishment.url!);
    if (establishment.publicUrl != null && !urls.contains(establishment.publicUrl)) urls.add(establishment.publicUrl!);

    for (final url in urls) {
      try {
        final response = await http.get(
          Uri.parse('$url/api/owner/vendors'),
          headers: {'Authorization': 'Bearer ${establishment.token}'},
        ).timeout(const Duration(seconds: 10));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          return List<Map<String, dynamic>>.from(data['vendors'] ?? []);
        }
      } catch (_) {}
    }
    return [];
  }

  Future<bool> sendPost(String establishmentId, String path, Map<String, dynamic> body) async {
    final establishment = await DatabaseHelper.instance.getEstablishment(establishmentId);
    if (establishment == null || establishment.token == null) return false;
    final urls = <String>[];
    if (_activeUrl != null) urls.add(_activeUrl!);
    if (establishment.url != null && !urls.contains(establishment.url)) urls.add(establishment.url!);
    if (establishment.publicUrl != null && !urls.contains(establishment.publicUrl)) urls.add(establishment.publicUrl!);

    for (final url in urls) {
      try {
        final isRemote = !url.startsWith('http://192.168.') && !url.startsWith('http://10.');
        final response = await http.post(
          Uri.parse('$url$path'),
          headers: {
            'Authorization': 'Bearer ${establishment.token}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        ).timeout(Duration(seconds: isRemote ? 15 : 10));
        if (response.statusCode == 200) return true;
      } catch (_) {}
    }
    return false;
  }

  Future<bool> sendPut(String establishmentId, String path, Map<String, dynamic> body) async {
    final establishment = await DatabaseHelper.instance.getEstablishment(establishmentId);
    if (establishment == null || establishment.token == null) return false;
    final urls = <String>[];
    if (_activeUrl != null) urls.add(_activeUrl!);
    if (establishment.url != null && !urls.contains(establishment.url)) urls.add(establishment.url!);
    if (establishment.publicUrl != null && !urls.contains(establishment.publicUrl)) urls.add(establishment.publicUrl!);

    for (final url in urls) {
      try {
        final isRemote = !url.startsWith('http://192.168.') && !url.startsWith('http://10.');
        final response = await http.put(
          Uri.parse('$url$path'),
          headers: {
            'Authorization': 'Bearer ${establishment.token}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        ).timeout(Duration(seconds: isRemote ? 15 : 10));
        if (response.statusCode == 200) return true;
      } catch (_) {}
    }
    return false;
  }

  Future<bool> sendDelete(String establishmentId, String path) async {
    final establishment = await DatabaseHelper.instance.getEstablishment(establishmentId);
    if (establishment == null || establishment.token == null) return false;
    final urls = <String>[];
    if (_activeUrl != null) urls.add(_activeUrl!);
    if (establishment.url != null && !urls.contains(establishment.url)) urls.add(establishment.url!);
    if (establishment.publicUrl != null && !urls.contains(establishment.publicUrl)) urls.add(establishment.publicUrl!);

    for (final url in urls) {
      try {
        final isRemote = !url.startsWith('http://192.168.') && !url.startsWith('http://10.');
        final response = await http.delete(
          Uri.parse('$url$path'),
          headers: {'Authorization': 'Bearer ${establishment.token}'},
        ).timeout(Duration(seconds: isRemote ? 15 : 10));
        if (response.statusCode == 200) return true;
      } catch (_) {}
    }
    return false;
  }

  static int _countPresent(List<dynamic>? pointages, Map<String, dynamic>? vendors) {
    if (pointages == null || vendors == null) return 0;
    final totalVendors = vendors['total'] ?? 0;
    if (totalVendors == 0) return 0;

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    
    // Group pointages by vendor
    final vendorLastAction = <String, String>{};
    for (final p in pointages) {
      try {
        final ts = DateTime.parse(p['timestamp'].toString());
        if (ts.isAfter(todayStart)) {
          final vid = p['vendor_id'] ?? '';
          final action = p['action'] ?? '';
          // Keep only the last action per vendor (assuming list is roughly ordered)
          vendorLastAction[vid] = action;
        }
      } catch (_) {}
    }
    
    // Count vendors whose last action is arrival or break_end
    int count = 0;
    for (final action in vendorLastAction.values) {
      if (action == 'arrival' || action == 'break_end') count++;
    }
    return count > totalVendors ? totalVendors : count;
  }

  static int _countOnBreak(List<dynamic>? pointages) {
    if (pointages == null) return 0;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    
    // Group today's pointages by vendor, keep last action
    final vendorLastAction = <String, String>{};
    final vendorLastTimestamp = <String, DateTime>{};
    for (final p in pointages) {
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
    
    int count = 0;
    for (final action in vendorLastAction.values) {
      if (action == 'break_start') count++;
    }
    return count;
  }
}

class _UrlCandidate {
  final String url;
  final String label;
  final ConnectionMethod method;
  _UrlCandidate(this.url, this.label, this.method);
}
