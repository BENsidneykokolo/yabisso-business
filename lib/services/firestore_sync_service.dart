import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/dashboard_data.dart';

class FirestoreSyncService {
  static final FirestoreSyncService instance = FirestoreSyncService._init();
  FirestoreSyncService._init();

  StreamSubscription<DocumentSnapshot>? _subscription;
  final _dashboardController = StreamController<DashboardData>.broadcast();
  Stream<DashboardData> get dashboardStream => _dashboardController.stream;

  bool _isListening = false;
  bool get isListening => _isListening;

  void startListening(String shopId) {
    stopListening();
    _isListening = true;

    _subscription = FirebaseFirestore.instance
        .collection('boutiques')
        .doc(shopId)
        .snapshots()
        .listen((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) return;

      final data = snapshot.data()!;
      final kpi = data['kpi'] as Map<String, dynamic>? ?? {};
      final inventory = data['inventory'] as Map<String, dynamic>? ?? {};
      final customers = data['customers'] as Map<String, dynamic>? ?? {};
      final vendors = data['vendors'] as Map<String, dynamic>? ?? {};
      final expenses = data['expenses'] as Map<String, dynamic>? ?? {};
      final pointages = data['pointages'] as Map<String, dynamic>? ?? {};

      final now = DateTime.now();
      final alerts = <AlertItem>[];

      final lowStock = inventory['low_stock'] ?? 0;
      final outOfStock = inventory['out_of_stock'] ?? 0;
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

      final dashboardData = DashboardData(
        establishmentId: shopId,
        revenueToday: (kpi['revenue_today'] ?? 0).toDouble(),
        revenueWeek: (kpi['revenue_week'] ?? 0).toDouble(),
        revenueMonth: (kpi['revenue_month'] ?? 0).toDouble(),
        salesToday: kpi['sales_today'] ?? 0,
        totalClients: customers['total'] ?? 0,
        lowStockProducts: lowStock,
        outOfStockProducts: outOfStock,
        employeesPresent: vendors['active'] ?? vendors['total'] ?? 0,
        expensesToday: (kpi['expenses_today'] ?? 0).toDouble(),
        expensesMonth: (kpi['expenses_month'] ?? 0).toDouble(),
        netProfitToday: (kpi['net_profit_today'] ?? 0).toDouble(),
        netProfitMonth: (kpi['net_profit_month'] ?? 0).toDouble(),
        lastUpdated: now,
        alerts: alerts,
      );

      _dashboardController.add(dashboardData);
    }, onError: (_) {});
  }

  Future<Map<String, dynamic>?> getFullData(String shopId) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('boutiques')
          .doc(shopId)
          .get();
      if (doc.exists) return doc.data();
    } catch (_) {}
    return null;
  }

  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
    _isListening = false;
  }

  void dispose() {
    stopListening();
    _dashboardController.close();
  }
}
