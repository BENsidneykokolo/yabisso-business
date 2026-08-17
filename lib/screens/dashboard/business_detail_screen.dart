import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/theme/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/establishment.dart';
import '../../models/dashboard_data.dart';
import '../../services/sync_service.dart';
import '../../services/firestore_sync_service.dart';
import '../../services/google_drive_sync_service.dart';

class BusinessDetailScreen extends StatefulWidget {
  final String establishmentId;
  const BusinessDetailScreen({super.key, required this.establishmentId});

  @override
  State<BusinessDetailScreen> createState() => _BusinessDetailScreenState();
}

class _BusinessDetailScreenState extends State<BusinessDetailScreen>
    with SingleTickerProviderStateMixin {
  Establishment? _establishment;
  DashboardData? _dashboard;
  StreamSubscription<DashboardData>? _subscription;
  StreamSubscription<String>? _statusSubscription;
  StreamSubscription<Map<String, dynamic>>? _subscriptionStatusSubscription;
  bool _isRefreshing = false;
  String _connectionStatus = 'Connexion...';
  String? _lastError;
  bool _isSubscriptionValid = false;

  List<Map<String, dynamic>> _salesHistory = [];
  List<Map<String, dynamic>> _expensesHistory = [];
  List<Map<String, dynamic>> _pointagesHistory = [];
  List<Map<String, dynamic>> _customersList = [];

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
    _loadData();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _statusSubscription?.cancel();
    _subscriptionStatusSubscription?.cancel();
    SyncService.instance.stopSync();
    FirestoreSyncService.instance.stopListening();
    GoogleDriveSyncService.instance.stopSync();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final est = await DatabaseHelper.instance.getEstablishment(widget.establishmentId);
    if (mounted) {
      setState(() => _establishment = est);
      if (est?.token == 'gdrive') {
        final lastStatus = GoogleDriveSyncService.instance.lastSubscriptionStatus;
        if (lastStatus != null && mounted) {
          final isValid = lastStatus['is_valid'] ?? false;
          final isUnlimited = lastStatus['is_unlimited'] ?? false;
          _isSubscriptionValid = isValid && isUnlimited;
        }
      }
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
    } else if (_establishment!.token == 'gdrive') {
      final storeId = _establishment!.storeId ?? _establishment!.id;
      GoogleDriveSyncService.instance.setStoreId(storeId);
      GoogleDriveSyncService.instance.startPeriodicSync(intervalSeconds: 2);
      _subscription = GoogleDriveSyncService.instance.dashboardStream.listen((data) {
        if (mounted) {
          setState(() {
            _dashboard = data;
            _connectionStatus = 'Connecte (Google Drive)';
            _lastError = null;
          });
        }
        _loadRawData();
      });
      _statusSubscription = GoogleDriveSyncService.instance.connectionStatusStream.listen((status) {
        if (mounted) setState(() => _connectionStatus = status);
      });
      _subscriptionStatusSubscription = GoogleDriveSyncService.instance.subscriptionStatusStream.listen((status) {
        if (mounted) {
          final isValid = status['is_valid'] ?? false;
          final isUnlimited = status['is_unlimited'] ?? false;
          _isSubscriptionValid = isValid && isUnlimited;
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
        if (mounted) setState(() => _lastError = status);
      });
    }
  }

  Future<void> _loadRawData() async {
    try {
      final sales = await GoogleDriveSyncService.instance.fetchSales();
      final expenses = await GoogleDriveSyncService.instance.fetchExpenses();
      final pointages = await GoogleDriveSyncService.instance.fetchPointages();
      final customers = await GoogleDriveSyncService.instance.fetchCustomers();
      if (mounted) {
        setState(() {
          _salesHistory = sales;
          _expensesHistory = expenses;
          _pointagesHistory = pointages;
          _customersList = customers;
        });
      }
    } catch (e) {
      debugPrint('Error loading raw data: $e');
    }
  }

  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);
    if (_establishment != null) {
      if (_establishment!.token == 'firestore') {
        FirestoreSyncService.instance.stopListening();
        FirestoreSyncService.instance.startListening(_establishment!.id);
      } else if (_establishment!.token == 'gdrive') {
        await GoogleDriveSyncService.instance.syncNow();
        await _loadRawData();
      } else {
        SyncService.instance.startSync(_establishment!);
      }
    }
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) setState(() => _isRefreshing = false);
  }

  @override
  Widget build(BuildContext context) {
    final isBlocked = _establishment?.token == 'gdrive' && !_isSubscriptionValid && _establishment != null;
    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      body: Stack(
        children: [
          _dashboard == null ? _buildLoadingBody() : _buildModernBody(),
          if (isBlocked)
            Container(
              color: Colors.white.withValues(alpha: 0.92),
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_rounded, size: 64, color: AppColors.primaryRed.withValues(alpha: 0.8)),
                      const SizedBox(height: 24),
                      Text(
                        'Abonnement Illimité requis',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textDark),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Cette boutique n\'a pas d\'abonnement Illimité valide.',
                        style: TextStyle(fontSize: 15, color: Colors.grey[600]),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Contactez le propriétaire pour activer l\'abonnement Illimité.',
                        style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      ElevatedButton.icon(
                        onPressed: () => context.go('/'),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Réessayer'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: _dashboard == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/business/${widget.establishmentId}/control'),
              backgroundColor: const Color(0xFF1D9E75),
              icon: const Icon(Icons.gamepad, color: Colors.white),
              label: const Text('Controle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
    );
  }

  Widget _buildLoadingBody() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: const Color(0xFF1D9E75).withValues(alpha: 0.2), blurRadius: 20)],
            ),
            child: const CircularProgressIndicator(color: Color(0xFF1D9E75), strokeWidth: 3),
          ),
          const SizedBox(height: 24),
          const Text('Connexion en cours...', style: TextStyle(color: Colors.grey, fontSize: 16)),
          const SizedBox(height: 8),
          Text(_connectionStatus, style: TextStyle(color: Colors.grey[400], fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildModernBody() {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        _buildSliverAppBar(),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),
                    _buildConnectionBadge(),
                    const SizedBox(height: 16),
                    _buildMainRevenueCard(),
                    const SizedBox(height: 12),
                    _buildQuickStats(),
                    const SizedBox(height: 20),
                    _buildSectionTitle('Activite de la Semaine', Icons.show_chart),
                    const SizedBox(height: 12),
                    _buildRevenueLineChart(),
                    const SizedBox(height: 20),
                    _buildProfitCard(),
                    const SizedBox(height: 20),
                    _buildSectionTitle('Ventes par Jour', Icons.bar_chart),
                    const SizedBox(height: 12),
                    _buildSalesBarChart(),
                    const SizedBox(height: 20),
                    _buildSectionTitle('Depenses', Icons.pie_chart_outline),
                    const SizedBox(height: 12),
                    _buildExpensePieChart(),
                    const SizedBox(height: 20),
                    _buildEmployeesCard(),
                    const SizedBox(height: 12),
                    _buildStockAlertCard(),
                    const SizedBox(height: 12),
                    _buildAlertsCard(),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 160,
      pinned: true,
      stretch: true,
      backgroundColor: const Color(0xFF1D9E75),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
        onPressed: () => context.go('/businesses'),
      ),
      actions: [
        IconButton(
          icon: Icon(_isRefreshing ? Icons.hourglass_empty_rounded : Icons.refresh_rounded),
          color: Colors.white,
          onPressed: _refreshData,
        ),
        IconButton(
          icon: const Icon(Icons.gamepad_rounded, color: Colors.white),
          onPressed: () => context.push('/business/${widget.establishmentId}/control'),
        ),
        IconButton(
          icon: const Icon(Icons.access_time_rounded, color: Colors.white),
          onPressed: () => context.push('/business/${widget.establishmentId}/pointage'),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        title: Text(
          _establishment?.name ?? '',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18),
        ),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1D9E75), Color(0xFF2E7D32), Color(0xFF388E3C)],
            ),
          ),
          child: CustomPaint(
            painter: _WavePainter(),
            child: Container(),
          ),
        ),
      ),
    );
  }

  Widget _buildConnectionBadge() {
    final isConnected = _dashboard != null;
    final isGDrive = _connectionStatus.contains('Google Drive');
    final isFirebase = _connectionStatus.contains('Firebase');

    Color bgColor;
    Color textColor;
    IconData icon;
    String label;

    if (!isConnected) {
      bgColor = Colors.orange.shade50;
      textColor = Colors.orange.shade800;
      icon = Icons.sync;
      label = _lastError ?? 'Connexion...';
    } else if (isGDrive) {
      bgColor = const Color(0xFFE8F0FE);
      textColor = const Color(0xFF1967D2);
      icon = Icons.folder_rounded;
      label = 'Google Drive - En direct';
    } else if (isFirebase) {
      bgColor = const Color(0xFFFFF8E1);
      textColor = const Color(0xFFF9A825);
      icon = Icons.cloud_rounded;
      label = 'Firebase - En direct';
    } else {
      bgColor = const Color(0xFFE8F5E9);
      textColor = const Color(0xFF1D9E75);
      icon = Icons.wifi_rounded;
      label = 'WiFi - En direct';
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: textColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: TextStyle(color: textColor, fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          if (isConnected)
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: textColor, shape: BoxShape.circle),
            ),
        ],
      ),
    );
  }

  Widget _buildMainRevenueCard() {
    final d = _dashboard!;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D9E75), Color(0xFF2E8B57), Color(0xFF3CB371)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: const Color(0xFF1D9E75).withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              const Text('Chiffre d\'Affaires', style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${_formatCurrency(d.revenueToday)} FC',
            style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -1),
          ),
          const SizedBox(height: 4),
          Text(
            'Aujourd\'hui',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildMiniStat('Semaine', _formatCurrency(d.revenueWeek)),
              Container(width: 1, height: 30, color: Colors.white.withValues(alpha: 0.2)),
              _buildMiniStat('Mois', _formatCurrency(d.revenueMonth)),
              Container(width: 1, height: 30, color: Colors.white.withValues(alpha: 0.2)),
              _buildMiniStat('Ventes', '${d.salesToday}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 10)),
        ],
      ),
    );
  }

  Widget _buildQuickStats() {
    final d = _dashboard!;
    return Row(
      children: [
        _buildStatTile('Ventes', '${d.salesToday}', Icons.shopping_bag_rounded, const Color(0xFF4CAF50)),
        const SizedBox(width: 8),
        _buildStatTile('Clients', '${d.totalClients}', Icons.people_rounded, const Color(0xFF2196F3)),
        const SizedBox(width: 8),
        _buildStatTile('Benefice', _formatCurrency(d.netProfitToday), Icons.trending_up_rounded, const Color(0xFFFF9800)),
      ],
    );
  }

  Widget _buildStatTile(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 8),
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[500], fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF1D9E75), size: 20),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF212121))),
      ],
    );
  }

  Widget _buildRevenueLineChart() {
    if (_salesHistory.isEmpty) return const SizedBox.shrink();
    final dailyRevenue = _computeDailyRevenue();
    if (dailyRevenue.isEmpty) return const SizedBox.shrink();

    final spots = <FlSpot>[];
    final labels = <String>[];
    int i = 0;
    for (final entry in dailyRevenue.entries) {
      spots.add(FlSpot(i.toDouble(), entry.value));
      labels.add(entry.key);
      i++;
    }
    final maxY = spots.fold<double>(0, (max, spot) => spot.y > max ? spot.y : max);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${_formatCurrency(dailyRevenue.values.last)} FC aujourd\'hui',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1D9E75))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(8)),
                child: const Text('7 jours', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF1D9E75))),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true, drawVerticalLine: false,
                  horizontalInterval: maxY > 0 ? maxY / 4 : 1,
                  getDrawingHorizontalLine: (v) => FlLine(color: Colors.grey.withValues(alpha: 0.15), strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true, reservedSize: 30, interval: 1,
                      getTitlesWidget: (v, m) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= labels.length) return const SizedBox.shrink();
                        if (labels.length > 7 && idx % ((labels.length / 6).ceil()) != 0) return const SizedBox.shrink();
                        return SideTitleWidget(axisSide: m.axisSide, child: Text(labels[idx], style: TextStyle(fontSize: 9, color: Colors.grey[500])));
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true, reservedSize: 45,
                      interval: maxY > 0 ? maxY / 4 : 1,
                      getTitlesWidget: (v, m) {
                        if (v >= 1000) return Text('${(v / 1000).toStringAsFixed(0)}K', style: TextStyle(fontSize: 9, color: Colors.grey[500]));
                        return Text(v.toStringAsFixed(0), style: TextStyle(fontSize: 9, color: Colors.grey[500]));
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots, isCurved: true, color: const Color(0xFF1D9E75), barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: spots.length <= 14,
                      getDotPainter: (s, p, b, i) => FlDotCirclePainter(
                        radius: 4, color: const Color(0xFF1D9E75), strokeWidth: 2, strokeColor: Colors.white,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter, end: Alignment.bottomCenter,
                        colors: [const Color(0xFF1D9E75).withValues(alpha: 0.3), const Color(0xFF1D9E75).withValues(alpha: 0.0)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfitCard() {
    final d = _dashboard!;
    final profitColor = d.netProfitToday >= 0 ? const Color(0xFF1D9E75) : const Color(0xFFE53935);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: profitColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(d.netProfitToday >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded, color: profitColor, size: 18),
              ),
              const SizedBox(width: 10),
              const Text('Benefices vs Depenses', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildProfitTile('Benefice jour', d.netProfitToday, const Color(0xFF1D9E75))),
              const SizedBox(width: 10),
              Expanded(child: _buildProfitTile('Benefice mois', d.netProfitMonth, const Color(0xFF1565C0))),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _buildProfitTile('Depenses jour', d.expensesToday, const Color(0xFFE53935))),
              const SizedBox(width: 10),
              Expanded(child: _buildProfitTile('Depenses mois', d.expensesMonth, const Color(0xFFFFB300))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProfitTile(String label, double amount, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
          const SizedBox(height: 4),
          Text(
            '${amount < 0 ? '-' : ''}${_formatCurrency(amount.abs())} FC',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildSalesBarChart() {
    if (_salesHistory.isEmpty) return const SizedBox.shrink();
    final dailySales = _computeDailySalesCount();
    if (dailySales.isEmpty) return const SizedBox.shrink();

    final barGroups = <BarChartGroupData>[];
    int i = 0;
    for (final entry in dailySales.entries) {
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: entry.value, width: 14,
              color: const Color(0xFF1565C0),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              backDrawRodData: BackgroundBarChartRodData(
                show: true, toY: dailySales.values.fold<double>(0, (m, v) => v > m ? v : m) * 1.2,
                color: const Color(0xFF1565C0).withValues(alpha: 0.08),
              ),
            ),
          ],
        ),
      );
      i++;
    }
    final maxY = dailySales.values.fold<double>(0, (m, v) => v > m ? v : m);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: SizedBox(
        height: 160,
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxY > 0 ? (maxY * 1.3).ceilToDouble() : 10,
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (g, gi, r, ri) => BarTooltipItem(
                  '${r.toY.toInt()} ventes', const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, m) {
                    final idx = v.toInt();
                    final keys = dailySales.keys.toList();
                    if (idx < 0 || idx >= keys.length) return const SizedBox.shrink();
                    return SideTitleWidget(axisSide: m.axisSide, child: Text(keys[idx], style: TextStyle(fontSize: 9, color: Colors.grey[500])));
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true, reservedSize: 30,
                  interval: maxY > 0 ? (maxY / 4).ceilToDouble() : 1,
                  getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: TextStyle(fontSize: 9, color: Colors.grey[500])),
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true, drawVerticalLine: false,
              horizontalInterval: maxY > 0 ? (maxY / 4).ceilToDouble() : 1,
              getDrawingHorizontalLine: (v) => FlLine(color: Colors.grey.withValues(alpha: 0.15), strokeWidth: 1),
            ),
            barGroups: barGroups,
          ),
        ),
      ),
    );
  }

  Widget _buildExpensePieChart() {
    if (_expensesHistory.isEmpty) return const SizedBox.shrink();
    final categoryAmounts = <String, double>{};
    for (final expense in _expensesHistory) {
      final category = expense['category'] ?? 'Autre';
      final amount = (expense['amount'] ?? 0).toDouble();
      categoryAmounts[category] = (categoryAmounts[category] ?? 0) + amount;
    }
    if (categoryAmounts.isEmpty) return const SizedBox.shrink();

    final colors = [
      const Color(0xFF1D9E75), const Color(0xFF1565C0), const Color(0xFFFFB300),
      const Color(0xFFE53935), Colors.purple, Colors.teal, Colors.orange, Colors.indigo,
    ];
    final sections = <PieChartSectionData>[];
    int ci = 0;
    final total = categoryAmounts.values.fold<double>(0, (s, v) => s + v);
    for (final entry in categoryAmounts.entries) {
      final pct = total > 0 ? (entry.value / total * 100) : 0;
      sections.add(PieChartSectionData(
        value: entry.value, title: '${pct.toStringAsFixed(0)}%',
        color: colors[ci % colors.length], radius: 55,
        titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
      ));
      ci++;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 170,
              child: PieChart(PieChartData(sections: sections, centerSpaceRadius: 28, sectionsSpace: 2)),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < categoryAmounts.length; i++) ...[
                  Row(
                    children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: colors[i % colors.length], borderRadius: BorderRadius.circular(3))),
                      const SizedBox(width: 6),
                      Expanded(child: Text(categoryAmounts.keys.elementAt(i), style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)),
                      Text('${_formatCurrency(categoryAmounts.values.elementAt(i))}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey[700])),
                    ],
                  ),
                  if (i < categoryAmounts.length - 1) const SizedBox(height: 6),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmployeesCard() {
    final d = _dashboard!;
    final totalEmp = d.employeesPresent + d.employeesAbsent + d.employeesOnBreak;
    final presencePct = totalEmp > 0 ? ((d.employeesPresent + d.employeesOnBreak) / totalEmp * 100) : 0.0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: const Color(0xFF2196F3).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.people_rounded, color: Color(0xFF2196F3), size: 18),
              ),
              const SizedBox(width: 10),
              const Text('Equipe', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${presencePct.toStringAsFixed(0)}% presente', style: TextStyle(fontSize: 12, color: Colors.grey[500], fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildEmpStat('Presents', d.employeesPresent, const Color(0xFF4CAF50)),
              const SizedBox(width: 8),
              _buildEmpStat('En pause', d.employeesOnBreak, const Color(0xFFFFB300)),
              const SizedBox(width: 8),
              _buildEmpStat('Absents', d.employeesAbsent, const Color(0xFFE53935)),
            ],
          ),
          if (totalEmp > 0) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: presencePct / 100, minHeight: 6,
                backgroundColor: Colors.grey[200],
                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF4CAF50)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmpStat(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
        child: Column(
          children: [
            Text('$count', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: TextStyle(fontSize: 9, color: Colors.grey[500], fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _buildStockAlertCard() {
    final d = _dashboard!;
    if (d.lowStockProducts == 0 && d.outOfStockProducts == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: const Color(0xFFFFB300).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.inventory_2_rounded, color: Color(0xFFFFB300), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Alertes Stock', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  '${d.lowStockProducts} en stock faible, ${d.outOfStockProducts} en rupture',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: Colors.grey[400]),
        ],
      ),
    );
  }

  Widget _buildAlertsCard() {
    final alerts = _dashboard!.alerts;
    if (alerts.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.notifications_rounded, color: Color(0xFFE53935), size: 20),
            const SizedBox(width: 8),
            const Text('Alertes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 8),
        ...alerts.map((alert) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: alert.type == 'warning' ? const Color(0xFFFFF8E1) : const Color(0xFFE3F2FD),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                alert.type == 'warning' ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
                color: alert.type == 'warning' ? const Color(0xFFFFB300) : const Color(0xFF2196F3), size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(alert.message, style: const TextStyle(fontSize: 13))),
            ],
          ),
        )),
      ],
    );
  }

  // === HELPERS ===

  String _formatCurrency(double amount) {
    if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(1)}M';
    if (amount >= 1000) return '${(amount / 1000).toStringAsFixed(1)}K';
    return amount.toStringAsFixed(0);
  }

  Map<String, double> _computeDailyRevenue() {
    final now = DateTime.now();
    final dailyRevenue = <String, double>{};
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      dailyRevenue['${date.day}/${date.month}'] = 0;
    }
    for (final sale in _salesHistory) {
      try {
        final date = DateTime.parse(sale['created_at'] ?? '');
        final key = '${date.day}/${date.month}';
        if (dailyRevenue.containsKey(key)) {
          dailyRevenue[key] = dailyRevenue[key]! + (sale['total'] ?? 0).toDouble();
        }
      } catch (_) {}
    }
    return dailyRevenue;
  }

  Map<String, double> _computeDailySalesCount() {
    final now = DateTime.now();
    final dailyCount = <String, double>{};
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      dailyCount['${date.day}/${date.month}'] = 0;
    }
    for (final sale in _salesHistory) {
      try {
        final date = DateTime.parse(sale['created_at'] ?? '');
        final key = '${date.day}/${date.month}';
        if (dailyCount.containsKey(key)) dailyCount[key] = dailyCount[key]! + 1;
      } catch (_) {}
    }
    return dailyCount;
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 15, offset: const Offset(0, 5)),
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;

    final path = Path();
    path.moveTo(0, size.height * 0.7);
    path.quadraticBezierTo(size.width * 0.25, size.height * 0.5, size.width * 0.5, size.height * 0.7);
    path.quadraticBezierTo(size.width * 0.75, size.height * 0.9, size.width, size.height * 0.6);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    canvas.drawPath(path, paint);

    final path2 = Path();
    path2.moveTo(0, size.height * 0.8);
    path2.quadraticBezierTo(size.width * 0.3, size.height * 0.6, size.width * 0.6, size.height * 0.8);
    path2.quadraticBezierTo(size.width * 0.8, size.height, size.width, size.height * 0.75);
    path2.lineTo(size.width, size.height);
    path2.lineTo(0, size.height);
    path2.close();

    final paint2 = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path2, paint2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
