import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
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
      final pointages = data['pointages'] as Map<String, dynamic>? ?? {};
      final pointagesList = pointages['list'] as List<dynamic>? ?? [];

      final now = DateTime.now();
      final alerts = <AlertItem>[];

      final lowStock = (inventory['low_stock'] ?? 0).toInt();
      final outOfStock = (inventory['out_of_stock'] ?? 0).toInt();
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
        employeesPresent: _countPresent(pointagesList, vendors),
        employeesAbsent: _countAbsent(pointagesList, vendors),
        employeesOnBreak: _countOnBreak(pointagesList),
        expensesToday: (kpi['expenses_today'] ?? 0).toDouble(),
        expensesMonth: (kpi['expenses_month'] ?? 0).toDouble(),
        netProfitToday: (kpi['net_profit_today'] ?? 0).toDouble(),
        netProfitMonth: (kpi['net_profit_month'] ?? 0).toDouble(),
        lastUpdated: now,
        alerts: alerts,
      );

      _dashboardController.add(dashboardData);
    }, onError: (e) { debugPrint('Firestore stream error: $e'); });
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

  static int _countPresent(List<dynamic>? pointages, Map<String, dynamic>? vendors) {
    if (pointages == null || vendors == null) return 0;
    final vendorList = (vendors['list'] as List<dynamic>?) ?? [];
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);

    int count = 0;
    for (final v in vendorList) {
      final vendorId = v['id'];
      if (vendorId == null) continue;
      final vendorPointages = pointages
          .where((p) => p['vendor_id'] == vendorId && _parseTimestamp(p['timestamp']).isAfter(todayStart))
          .toList();
      if (vendorPointages.isNotEmpty) {
        vendorPointages.sort((a, b) => _parseTimestamp(b['timestamp']).compareTo(_parseTimestamp(a['timestamp'])));
        final lastAction = vendorPointages.first['action'];
        if (lastAction == 'arrival' || lastAction == 'break_end') count++;
      }
    }
    return count;
  }

  static int _countAbsent(List<dynamic>? pointages, Map<String, dynamic>? vendors) {
    if (vendors == null) return 0;
    final vendorList = (vendors['list'] as List<dynamic>?) ?? [];
    final presentCount = _countPresent(pointages, vendors);
    final breakCount = _countOnBreak(pointages);
    return vendorList.length - presentCount - breakCount;
  }

  static int _countOnBreak(List<dynamic>? pointages) {
    if (pointages == null) return 0;
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    final todayPointages = pointages.where((p) =>
        _parseTimestamp(p['timestamp']).isAfter(todayStart)).toList();

    final vendorIds = <String>{};
    for (final p in todayPointages) {
      vendorIds.add(p['vendor_id'] ?? '');
    }

    int count = 0;
    for (final vid in vendorIds) {
      final vendorActions = todayPointages.where((p) => p['vendor_id'] == vid).toList();
      if (vendorActions.isNotEmpty) {
        vendorActions.sort((a, b) => _parseTimestamp(b['timestamp']).compareTo(_parseTimestamp(a['timestamp'])));
        if (vendorActions.first['action'] == 'break_start') count++;
      }
    }
    return count;
  }

  static DateTime _parseTimestamp(dynamic ts) {
    if (ts == null) return DateTime(2000);
    try {
      return DateTime.parse(ts.toString());
    } catch (_) {
      return DateTime(2000);
    }
  }

  void dispose() {
    stopListening();
    _dashboardController.close();
  }
}
