import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/dashboard_data.dart';
import '../database/database_helper.dart';
import '../models/establishment.dart';

enum ConnectionMethod { wifi, lan, p2p, relay, offline }

class SyncService {
  static final SyncService instance = SyncService._init();
  SyncService._init();

  final _dashboardStreamController = StreamController<DashboardData>.broadcast();
  Stream<DashboardData> get dashboardStream => _dashboardStreamController.stream;

  Timer? _syncTimer;
  ConnectionMethod _currentMethod = ConnectionMethod.offline;
  ConnectionMethod get currentMethod => _currentMethod;
  String? _lastError;
  String? get lastError => _lastError;

  void startSync(Establishment establishment) {
    _syncTimer?.cancel();
    _fetchDashboardData(establishment);
    _syncTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _fetchDashboardData(establishment);
    });
  }

  void stopSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  Future<void> _fetchDashboardData(Establishment establishment) async {
    if (establishment.url == null || establishment.token == null) {
      _lastError = 'Pas de connexion configurée';
      return;
    }

    try {
      final url = '${establishment.url}/api/owner/dashboard';
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${establishment.token}',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final kpi = data['kpi'] as Map<String, dynamic>? ?? {};
        final inventory = data['inventory'] as Map<String, dynamic>? ?? {};
        final customers = data['customers'] as Map<String, dynamic>? ?? {};
        final recentSales = data['recent_sales'] as List? ?? [];

        final now = DateTime.now();

        final alerts = <AlertItem>[];
        final lowStock = inventory['low_stock'] ?? 0;
        if (lowStock > 0) {
          alerts.add(AlertItem(
            id: 'stock_${now.millisecondsSinceEpoch}',
            type: 'warning',
            message: '$lowStock produit(s) en stock faible',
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
          outOfStockProducts: 0,
          employeesPresent: 0,
          employeesAbsent: 0,
          employeesOnBreak: 0,
          lastUpdated: now,
          alerts: alerts,
        );

        _currentMethod = ConnectionMethod.wifi;
        _lastError = null;
        _dashboardStreamController.add(dashboardData);

        await DatabaseHelper.instance.cacheDashboardData(establishment.id, dashboardData);
      } else if (response.statusCode == 401) {
        _lastError = 'Token invalide. Re-scanez le QR Code.';
        _currentMethod = ConnectionMethod.offline;
      } else {
        _lastError = 'Erreur serveur: ${response.statusCode}';
        _currentMethod = ConnectionMethod.offline;
      }
    } on TimeoutException {
      _lastError = 'Serveur inaccessible (timeout)';
      _currentMethod = ConnectionMethod.offline;
    } catch (e) {
      _lastError = 'Erreur: $e';
      _currentMethod = ConnectionMethod.offline;

      final cached = await DatabaseHelper.instance.getCachedDashboardData(establishment.id);
      if (cached != null) {
        _dashboardStreamController.add(cached);
      }
    }
  }

  Future<bool> sendCommand(String establishmentId, String command, Map<String, dynamic>? payload) async {
    final establishment = await DatabaseHelper.instance.getEstablishment(establishmentId);
    if (establishment == null || establishment.url == null || establishment.token == null) {
      return false;
    }

    try {
      final url = '${establishment.url}/api/owner/command';
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${establishment.token}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'command': command,
          'payload': payload,
        }),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  void dispose() {
    _syncTimer?.cancel();
    _dashboardStreamController.close();
  }
}
