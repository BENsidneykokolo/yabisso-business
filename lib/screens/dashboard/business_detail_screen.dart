import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/establishment.dart';
import '../../models/dashboard_data.dart';
import '../../services/sync_service.dart';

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
  bool _isRefreshing = false;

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
    if (_establishment != null) {
      SyncService.instance.startSync(_establishment!);
    }
    _subscription = SyncService.instance.dashboardStream.listen((data) {
      if (mounted) setState(() => _dashboard = data);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    SyncService.instance.stopSync();
    super.dispose();
  }

  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);
    if (_establishment != null) {
      SyncService.instance.startSync(_establishment!);
    }
    await Future.delayed(const Duration(seconds: 1));
    setState(() => _isRefreshing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_establishment?.name ?? 'Chargement...'),
        actions: [
          IconButton(
            icon: Icon(_isRefreshing ? Icons.hourglass_empty : Icons.refresh),
            onPressed: _refreshData,
          ),
          IconButton(
            icon: const Icon(Icons.gamepad),
            onPressed: () => context.push('/business/${widget.establishmentId}/control'),
            tooltip: 'Controle a distance',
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
      ConnectionMethod.p2p: 'P2P Direct',
      ConnectionMethod.relay: 'Relais Yabiso',
    };
    final methodColors = {
      ConnectionMethod.wifi: AppColors.primaryGreen,
      ConnectionMethod.lan: AppColors.primaryBlue,
      ConnectionMethod.p2p: AppColors.primaryAmber,
      ConnectionMethod.relay: Colors.purple,
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: methodColors[method]!.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: methodColors[method]!),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi, color: methodColors[method], size: 20),
          const SizedBox(width: 8),
          Text(
            'Connecte via ${methodNames[method]}',
            style: TextStyle(color: methodColors[method], fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const Spacer(),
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
}
