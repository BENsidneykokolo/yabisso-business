import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/establishment.dart';
import '../../models/dashboard_data.dart';
import '../../services/sync_service.dart';
import '../../services/firestore_sync_service.dart';
import '../../widgets/app_logo.dart';

class BusinessDetailScreen extends StatefulWidget {
  final String establishmentId;
  const BusinessDetailScreen({super.key, required this.establishmentId});

  @override
  State<BusinessDetailScreen> createState() => _BusinessDetailScreenState();
}

class _BusinessDetailScreenState extends State<BusinessDetailScreen> {
  Establishment? _establishment;
  DashboardData? _dashboard;
  StreamSubscription<DashboardData>? _subscription;
  StreamSubscription<String>? _statusSubscription;
  bool _isRefreshing = false;
  String _connectionStatus = 'Connexion...';
  String? _lastError;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final est = await DatabaseHelper.instance.getEstablishment(widget.establishmentId);
    if (mounted) {
      setState(() => _establishment = est);
      _startSync();
    }
  }

  void _startSync() {
    if (_establishment == null) return;

    if (_establishment!.token == 'firestore') {
      FirestoreSyncService.instance.startListening(_establishment!.id);
      _subscription = FirestoreSyncService.instance.dashboardStream.listen((data) {
        if (mounted) {
          setState(() {
            _dashboard = data;
            _connectionStatus = 'Connecte (Firebase)';
            _lastError = null;
          });
        }
      });
    } else {
      SyncService.instance.startSync(_establishment!);
      _subscription = SyncService.instance.dashboardStream.listen((data) {
        if (mounted) {
          setState(() {
            _dashboard = data;
            _connectionStatus = 'Connecte';
            _lastError = null;
          });
        }
      });
      _statusSubscription = SyncService.instance.connectionStatusStream.listen((status) {
        if (mounted) {
          setState(() {
            _lastError = status;
            _connectionStatus = status;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _statusSubscription?.cancel();
    SyncService.instance.stopSync();
    FirestoreSyncService.instance.stopListening();
    super.dispose();
  }

  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);
    if (_establishment != null) {
      if (_establishment!.token == 'firestore') {
        FirestoreSyncService.instance.stopListening();
        FirestoreSyncService.instance.startListening(_establishment!.id);
      } else {
        SyncService.instance.startSync(_establishment!);
      }
    }
    await Future.delayed(const Duration(seconds: 1));
    setState(() => _isRefreshing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 28),
            const SizedBox(width: 8),
            Flexible(child: Text(_establishment?.name ?? 'Chargement...', overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_isRefreshing ? Icons.hourglass_empty : Icons.refresh),
            onPressed: _refreshData,
          ),
          if (_establishment?.publicUrl != null)
            IconButton(
              icon: const Icon(Icons.edit_location),
              onPressed: _showUrlDialog,
              tooltip: 'Modifier URL',
            ),
          IconButton(
            icon: const Icon(Icons.gamepad),
            onPressed: () => context.push('/business/${widget.establishmentId}/control'),
            tooltip: 'Controle a distance',
          ),
          IconButton(
            icon: const Icon(Icons.access_time),
            onPressed: () => context.push('/business/${widget.establishmentId}/pointage'),
            tooltip: 'Historique pointage',
          ),
        ],
      ),
      body: _dashboard == null
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppColors.primaryGreen),
                  SizedBox(height: 16),
                  Text('Connexion en cours...', style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _refreshData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildConnectionBanner(),
                  const SizedBox(height: 16),
                  _buildRevenueCards(),
                  const SizedBox(height: 16),
                  _buildProfitSection(),
                  const SizedBox(height: 16),
                  _buildActivityGrid(),
                  const SizedBox(height: 16),
                  _buildKitchenSection(),
                  const SizedBox(height: 16),
                  _buildStockSection(),
                  const SizedBox(height: 16),
                  _buildEmployeeSection(),
                  const SizedBox(height: 16),
                  _buildAlertsSection(),
                  const SizedBox(height: 80),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/business/${widget.establishmentId}/control'),
        icon: const Icon(Icons.gamepad),
        label: const Text('Controle'),
      ),
    );
  }

  Widget _buildConnectionBanner() {
    final method = SyncService.instance.currentMethod;
    final methodNames = {
      ConnectionMethod.wifi: 'WiFi Local',
      ConnectionMethod.lan: 'Reseau Local',
      ConnectionMethod.remote: 'Internet',
      ConnectionMethod.offline: 'Hors ligne',
    };
    final methodColors = {
      ConnectionMethod.wifi: AppColors.primaryGreen,
      ConnectionMethod.lan: AppColors.primaryBlue,
      ConnectionMethod.remote: AppColors.primaryAmber,
      ConnectionMethod.offline: Colors.grey,
    };

    final isConnected = _dashboard != null;
    final displayColor = isConnected ? methodColors[method]! : Colors.grey;
    final displayText = isConnected
        ? 'Connecte via ${methodNames[method]}'
        : _lastError ?? 'Connexion en cours...';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: displayColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: displayColor),
      ),
      child: Row(
        children: [
          Icon(
            isConnected ? Icons.wifi : Icons.wifi_off,
            color: displayColor,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayText,
                  style: TextStyle(color: displayColor, fontWeight: FontWeight.w600, fontSize: 13),
                ),
                if (_establishment?.publicUrl != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'URL: ${_establishment!.publicUrl}',
                    style: TextStyle(color: Colors.grey[500], fontSize: 10),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (!isConnected)
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: displayColor,
              ),
            ),
          if (isConnected) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: AppColors.primaryGreen,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              'En direct',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRevenueCards() {
    final d = _dashboard!;
    return Row(
      children: [
        Expanded(child: _buildMetricCard('Aujourd\'hui', '${d.revenueToday.toStringAsFixed(0)} FC', AppColors.primaryGreen, Icons.today)),
        const SizedBox(width: 8),
        Expanded(child: _buildMetricCard('Semaine', '${d.revenueWeek.toStringAsFixed(0)} FC', AppColors.primaryBlue, Icons.date_range)),
        const SizedBox(width: 8),
        Expanded(child: _buildMetricCard('Mois', '${(d.revenueMonth / 1000).toStringAsFixed(0)}K FC', AppColors.primaryAmber, Icons.calendar_month)),
      ],
    );
  }

  Widget _buildMetricCard(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildProfitSection() {
    final d = _dashboard!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up, color: Color(0xFF1D9E75), size: 20),
              const SizedBox(width: 8),
              const Text('Benefices', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildProfitItem('Depenses jour', d.expensesToday, AppColors.primaryRed)),
              const SizedBox(width: 8),
              Expanded(child: _buildProfitItem('Depenses mois', d.expensesMonth, AppColors.primaryAmber)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildProfitItem('Benefice jour', d.netProfitToday, const Color(0xFF1D9E75))),
              const SizedBox(width: 8),
              Expanded(child: _buildProfitItem('Benefice mois', d.netProfitMonth, AppColors.primaryBlue)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProfitItem(String label, double amount, Color color) {
    final isNegative = amount < 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: (isNegative ? Colors.red : color).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
          const SizedBox(height: 4),
          Text(
            '${isNegative ? '-' : ''}${(amount.abs() / 1000).toStringAsFixed(0)}K FC',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: isNegative ? Colors.red : color),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityGrid() {
    final d = _dashboard!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Activite', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.2,
          children: [
            _buildActivityItem('Ventes', '${d.salesToday}', Icons.shopping_cart, AppColors.primaryGreen),
            _buildActivityItem('Clients', '${d.totalClients}', Icons.people, AppColors.primaryBlue),
            _buildActivityItem('Tables', '${d.tablesOccupied}/${d.tablesTotal}', Icons.table_restaurant, AppColors.primaryAmber),
            _buildActivityItem('Mobile Money', '${d.mobileMoneyPayments}', Icons.phone_android, Colors.purple),
            _buildActivityItem('Especes', '${d.cashPayments}', Icons.money, AppColors.primaryGreen),
            _buildActivityItem('Carte', '${d.cardPayments}', Icons.credit_card, AppColors.primaryBlue),
          ],
        ),
      ],
    );
  }

  Widget _buildActivityItem(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4)],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: TextStyle(fontSize: 9, color: Colors.grey[600]), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildKitchenSection() {
    final d = _dashboard!;
    return _buildSection('Cuisine', [
      _buildSubRow('En preparation', '${d.ordersInPreparation}', AppColors.primaryAmber),
      _buildSubRow('Temps moyen', '${d.avgPreparationTime.toStringAsFixed(0)} min', AppColors.primaryBlue),
      _buildSubRow('Retards', '${d.delayedOrders}', AppColors.primaryRed),
    ]);
  }

  Widget _buildStockSection() {
    final d = _dashboard!;
    return _buildSection('Stock', [
      _buildSubRow('Stock faible', '${d.lowStockProducts}', AppColors.primaryAmber),
      _buildSubRow('En rupture', '${d.outOfStockProducts}', AppColors.primaryRed),
    ]);
  }

  Widget _buildEmployeeSection() {
    final d = _dashboard!;
    return _buildSection('Employes', [
      _buildSubRow('Presents', '${d.employeesPresent}', AppColors.primaryGreen),
      _buildSubRow('Absents', '${d.employeesAbsent}', AppColors.primaryRed),
      _buildSubRow('En pause', '${d.employeesOnBreak}', AppColors.primaryAmber),
    ]);
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildSubRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(width: 4, height: 20, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }

  Widget _buildAlertsSection() {
    final alerts = _dashboard!.alerts;
    if (alerts.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Alertes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ...alerts.map((alert) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: alert.type == 'warning'
                ? AppColors.primaryAmber.withValues(alpha: 0.1)
                : AppColors.primaryBlue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                alert.type == 'warning' ? Icons.warning : Icons.info,
                color: alert.type == 'warning' ? AppColors.primaryAmber : AppColors.primaryBlue,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(alert.message, style: const TextStyle(fontSize: 13)),
              ),
            ],
          ),
        )),
      ],
    );
  }

  void _showUrlDialog() {
    if (_establishment == null) return;
    final publicController = TextEditingController(text: _establishment!.publicUrl ?? '');
    final localController = TextEditingController(text: _establishment!.url ?? '');
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('URLs de connexion'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: localController,
              decoration: const InputDecoration(
                labelText: 'URL locale',
                hintText: 'http://192.168.1.100:8081',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: publicController,
              decoration: const InputDecoration(
                labelText: 'URL publique / Internet',
                hintText: 'http://85.12.34.56:8081',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Modifiez l\'URL si la connexion a distance ne fonctionne pas.',
              style: TextStyle(color: Colors.grey, fontSize: 11),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final updated = _establishment!.copyWith(
                url: localController.text.isNotEmpty ? localController.text : null,
                publicUrl: publicController.text.isNotEmpty ? publicController.text : null,
              );
              await DatabaseHelper.instance.insertEstablishment(updated);
              if (mounted) {
                setState(() => _establishment = updated);
                Navigator.pop(ctx);
                SyncService.instance.startSync(updated);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('URLs mises a jour'),
                    backgroundColor: AppColors.primaryGreen,
                  ),
                );
              }
            },
            child: const Text('Sauvegarder'),
          ),
        ],
      ),
    );
  }
}
