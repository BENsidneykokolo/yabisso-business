import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../models/establishment.dart';
import '../../database/database_helper.dart';
import '../../widgets/app_logo.dart';

class PointageRecord {
  final String id;
  final String vendorId;
  final String vendorName;
  final String action;
  final String actionLabel;
  final DateTime timestamp;

  PointageRecord({
    required this.id,
    required this.vendorId,
    required this.vendorName,
    required this.action,
    required this.actionLabel,
    required this.timestamp,
  });

  factory PointageRecord.fromMap(Map<String, dynamic> map) {
    return PointageRecord(
      id: map['id'] ?? '',
      vendorId: map['vendor_id'] ?? '',
      vendorName: map['vendor_name'] ?? '',
      action: map['action'] ?? '',
      actionLabel: map['action_label'] ?? '',
      timestamp: DateTime.parse(map['timestamp'] ?? DateTime.now().toIso8601String()),
    );
  }
}

class PointageHistoryScreen extends StatefulWidget {
  final String establishmentId;
  const PointageHistoryScreen({super.key, required this.establishmentId});

  @override
  State<PointageHistoryScreen> createState() => _PointageHistoryScreenState();
}

class _PointageHistoryScreenState extends State<PointageHistoryScreen> {
  List<PointageRecord> _pointages = [];
  bool _isLoading = true;
  String? _error;
  Establishment? _establishment;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final establishment = await DatabaseHelper.instance.getEstablishment(widget.establishmentId);
    if (establishment == null || establishment.token == null) {
      setState(() {
        _isLoading = false;
        _error = 'Aucun établissement configuré';
      });
      return;
    }

    _establishment = establishment;

    // Build URLs to try: local first, then public
    final urls = <String>[];
    if (establishment.url != null) urls.add(establishment.url!);
    if (establishment.publicUrl != null && !urls.contains(establishment.publicUrl)) urls.add(establishment.publicUrl!);
    if (urls.isEmpty) {
      setState(() {
        _isLoading = false;
        _error = 'Aucune URL configuree';
      });
      return;
    }

    for (final url in urls) {
      try {
        final response = await http.get(
          Uri.parse('$url/api/owner/pointages'),
          headers: {
            'Authorization': 'Bearer ${establishment.token}',
            'Content-Type': 'application/json',
          },
        ).timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final pointageList = data['pointages'] as List? ?? [];
          final pointages = pointageList
              .map((p) => PointageRecord.fromMap(p as Map<String, dynamic>))
              .toList();
          setState(() {
            _pointages = pointages;
            _isLoading = false;
          });
          return;
        }
      } catch (_) {}
    }

    setState(() {
      _isLoading = false;
      _error = 'Impossible de charger les données';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFCF9F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFF00694C),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppLogo(size: 26),
            SizedBox(width: 8),
            Text(
              'Historique Pointage',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF00694C)))
          : _error != null
              ? _buildError()
              : _pointages.isEmpty
                  ? _buildEmpty()
                  : _buildList(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadData,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00694C)),
            child: const Text('Réessayer', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.access_time, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            'Aucun pointage enregistré',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    // Group by date
    final grouped = <String, List<PointageRecord>>{};
    for (final p in _pointages) {
      final dateKey = DateFormat('dd/MM/yyyy').format(p.timestamp);
      grouped.putIfAbsent(dateKey, () => []).add(p);
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: grouped.keys.length,
        itemBuilder: (context, index) {
          final dateKey = grouped.keys.elementAt(index);
          final records = grouped[dateKey]!;
          return _buildDayGroup(dateKey, records);
        },
      ),
    );
  }

  Widget _buildDayGroup(String date, List<PointageRecord> records) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            date,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF00694C),
            ),
          ),
        ),
        ...records.map((r) => _buildPointageCard(r)),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildPointageCard(PointageRecord record) {
    final time = DateFormat('HH:mm').format(record.timestamp);
    Color actionColor;
    IconData actionIcon;

    switch (record.action) {
      case 'arrival':
        actionColor = const Color(0xFF00694C);
        actionIcon = Icons.login;
        break;
      case 'break_start':
        actionColor = const Color(0xFFF5A623);
        actionIcon = Icons.pause_circle;
        break;
      case 'break_end':
        actionColor = const Color(0xFF378ADD);
        actionIcon = Icons.play_circle;
        break;
      case 'departure':
        actionColor = const Color(0xFFE24B4A);
        actionIcon = Icons.logout;
        break;
      default:
        actionColor = Colors.grey;
        actionIcon = Icons.circle;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE8E6E4)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: actionColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(actionIcon, color: actionColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.vendorName,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                Text(
                  record.actionLabel,
                  style: TextStyle(fontSize: 12, color: actionColor, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          Text(
            time,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1A1A1A)),
          ),
        ],
      ),
    );
  }
}
