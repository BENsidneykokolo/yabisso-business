import 'dart:convert';

class DashboardData {
  final String establishmentId;
  final double revenueToday;
  final double revenueWeek;
  final double revenueMonth;
  final int salesToday;
  final int totalClients;
  final int tablesOccupied;
  final int tablesTotal;
  final int pendingOrders;
  final int mobileMoneyPayments;
  final int cashPayments;
  final int cardPayments;
  final int ordersInPreparation;
  final double avgPreparationTime;
  final int delayedOrders;
  final int drinksInPreparation;
  final int lowStockProducts;
  final int outOfStockProducts;
  final int employeesPresent;
  final int employeesAbsent;
  final int employeesOnBreak;
  final DateTime lastUpdated;
  final List<AlertItem> alerts;
  final double expensesToday;
  final double expensesMonth;
  final double netProfitToday;
  final double netProfitMonth;

  DashboardData({
    required this.establishmentId,
    this.revenueToday = 0,
    this.revenueWeek = 0,
    this.revenueMonth = 0,
    this.salesToday = 0,
    this.totalClients = 0,
    this.tablesOccupied = 0,
    this.tablesTotal = 0,
    this.pendingOrders = 0,
    this.mobileMoneyPayments = 0,
    this.cashPayments = 0,
    this.cardPayments = 0,
    this.ordersInPreparation = 0,
    this.avgPreparationTime = 0,
    this.delayedOrders = 0,
    this.drinksInPreparation = 0,
    this.lowStockProducts = 0,
    this.outOfStockProducts = 0,
    this.employeesPresent = 0,
    this.employeesAbsent = 0,
    this.employeesOnBreak = 0,
    required this.lastUpdated,
    this.alerts = const [],
    this.expensesToday = 0,
    this.expensesMonth = 0,
    this.netProfitToday = 0,
    this.netProfitMonth = 0,
  });

  factory DashboardData.empty(String establishmentId) {
    return DashboardData(
      establishmentId: establishmentId,
      lastUpdated: DateTime.now(),
    );
  }

  factory DashboardData.fromMap(Map<String, dynamic> map) {
    return DashboardData(
      establishmentId: map['establishmentId'] ?? '',
      revenueToday: (map['revenueToday'] ?? 0).toDouble(),
      revenueWeek: (map['revenueWeek'] ?? 0).toDouble(),
      revenueMonth: (map['revenueMonth'] ?? 0).toDouble(),
      salesToday: map['salesToday'] ?? 0,
      totalClients: map['totalClients'] ?? 0,
      tablesOccupied: map['tablesOccupied'] ?? 0,
      tablesTotal: map['tablesTotal'] ?? 0,
      pendingOrders: map['pendingOrders'] ?? 0,
      mobileMoneyPayments: map['mobileMoneyPayments'] ?? 0,
      cashPayments: map['cashPayments'] ?? 0,
      cardPayments: map['cardPayments'] ?? 0,
      ordersInPreparation: map['ordersInPreparation'] ?? 0,
      avgPreparationTime: (map['avgPreparationTime'] ?? 0).toDouble(),
      delayedOrders: map['delayedOrders'] ?? 0,
      drinksInPreparation: map['drinksInPreparation'] ?? 0,
      lowStockProducts: map['lowStockProducts'] ?? 0,
      outOfStockProducts: map['outOfStockProducts'] ?? 0,
      employeesPresent: map['employeesPresent'] ?? 0,
      employeesAbsent: map['employeesAbsent'] ?? 0,
      employeesOnBreak: map['employeesOnBreak'] ?? 0,
      lastUpdated: DateTime.tryParse(map['lastUpdated']?.toString() ?? '') ?? DateTime.now(),
      alerts: (map['alerts'] as List?)?.map((a) => AlertItem.fromMap(a)).toList() ?? [],
      expensesToday: (map['expensesToday'] ?? 0).toDouble(),
      expensesMonth: (map['expensesMonth'] ?? 0).toDouble(),
      netProfitToday: (map['netProfitToday'] ?? 0).toDouble(),
      netProfitMonth: (map['netProfitMonth'] ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'establishmentId': establishmentId,
      'revenueToday': revenueToday,
      'revenueWeek': revenueWeek,
      'revenueMonth': revenueMonth,
      'salesToday': salesToday,
      'totalClients': totalClients,
      'tablesOccupied': tablesOccupied,
      'tablesTotal': tablesTotal,
      'pendingOrders': pendingOrders,
      'mobileMoneyPayments': mobileMoneyPayments,
      'cashPayments': cashPayments,
      'cardPayments': cardPayments,
      'ordersInPreparation': ordersInPreparation,
      'avgPreparationTime': avgPreparationTime,
      'delayedOrders': delayedOrders,
      'drinksInPreparation': drinksInPreparation,
      'lowStockProducts': lowStockProducts,
      'outOfStockProducts': outOfStockProducts,
      'employeesPresent': employeesPresent,
      'employeesAbsent': employeesAbsent,
      'employeesOnBreak': employeesOnBreak,
      'lastUpdated': lastUpdated.toIso8601String(),
      'alerts': alerts.map((a) => a.toMap()).toList(),
      'expensesToday': expensesToday,
      'expensesMonth': expensesMonth,
      'netProfitToday': netProfitToday,
      'netProfitMonth': netProfitMonth,
    };
  }

  double get occupancyRate => tablesTotal > 0 ? tablesOccupied / tablesTotal : 0;
  double get employeePresenceRate {
    final total = employeesPresent + employeesAbsent + employeesOnBreak;
    return total > 0 ? (employeesPresent + employeesOnBreak) / total : 0;
  }
}

class AlertItem {
  final String id;
  final String type;
  final String message;
  final DateTime timestamp;
  final bool isRead;

  AlertItem({
    required this.id,
    required this.type,
    required this.message,
    required this.timestamp,
    this.isRead = false,
  });

  factory AlertItem.fromMap(Map<String, dynamic> map) {
    return AlertItem(
      id: map['id'] ?? '',
      type: map['type'] ?? 'info',
      message: map['message'] ?? '',
      timestamp: DateTime.tryParse(map['timestamp']?.toString() ?? '') ?? DateTime.now(),
      isRead: (map['isRead'] ?? 0) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead ? 1 : 0,
    };
  }
}

class RemoteCommand {
  final String id;
  final String establishmentId;
  final String command;
  final Map<String, dynamic>? payload;
  final DateTime sentAt;
  final String status;
  final String? error;

  RemoteCommand({
    required this.id,
    required this.establishmentId,
    required this.command,
    this.payload,
    required this.sentAt,
    this.status = 'pending',
    this.error,
  });

  factory RemoteCommand.fromMap(Map<String, dynamic> map) {
    return RemoteCommand(
      id: map['id'] ?? '',
      establishmentId: map['establishmentId'] ?? '',
      command: map['command'] ?? '',
      payload: map['payload'] != null ? () {
        try {
          return Map<String, dynamic>.from(jsonDecode(map['payload'] as String));
        } catch (_) {
          return null;
        }
      }() : null,
      sentAt: DateTime.parse(map['sentAt'] ?? DateTime.now().toIso8601String()),
      status: map['status'] ?? 'pending',
      error: map['error'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'establishmentId': establishmentId,
      'command': command,
      'payload': payload != null ? jsonEncode(payload) : null,
      'sentAt': sentAt.toIso8601String(),
      'status': status,
      'error': error,
    };
  }
}
