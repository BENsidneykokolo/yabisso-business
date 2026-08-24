import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/proprio_voucher_service.dart';
import '../../services/proprio_subscription_service.dart';
import '../../services/proprio_points_service.dart';

class ProprioSubscriptionScreen extends StatefulWidget {
  final String establishmentId;
  const ProprioSubscriptionScreen({super.key, required this.establishmentId});

  @override
  State<ProprioSubscriptionScreen> createState() => _ProprioSubscriptionScreenState();
}

class _ProprioSubscriptionScreenState extends State<ProprioSubscriptionScreen> {
  final _voucherController = TextEditingController();
  final _businessIdController = TextEditingController();
  bool _isLoading = false;
  String? _error;
  String? _success;
  StreamSubscription<bool>? _subSubscription;
  bool _isActive = false;

  @override
  void initState() {
    super.initState();
    _checkSubscription();
    _loadBusinessId();
    _subSubscription = ProprioSubscriptionService.instance.subscriptionStream.listen((isActive) {
      if (mounted) {
        setState(() => _isActive = isActive);
      }
    });
  }

  @override
  void dispose() {
    _subSubscription?.cancel();
    _voucherController.dispose();
    _businessIdController.dispose();
    super.dispose();
  }

  Future<void> _checkSubscription() async {
    final isActive = await ProprioSubscriptionService.instance.isValid;
    if (mounted) {
      setState(() => _isActive = isActive);
    }
  }

  Future<void> _loadBusinessId() async {
    final businessId = await ProprioSubscriptionService.instance.businessId;
    if (businessId != null && mounted) {
      setState(() => _businessIdController.text = businessId);
    }
  }

  Future<void> _activateWithVoucher() async {
    final code = _voucherController.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Veuillez entrer un code voucher');
      return;
    }

    final businessId = _businessIdController.text.trim();
    if (businessId.isEmpty) {
      setState(() => _error = 'ID du commerce requis pour valider le voucher');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
      _success = null;
    });

    try {
      final error = await ProprioVoucherService.validateOfflineVoucher(code, businessId);
      if (error != null) {
        setState(() => _error = error);
        return;
      }

      await ProprioSubscriptionService.instance.activate(days: 30);
      await ProprioVoucherService.markCodeUsed(code);
      await ProprioSubscriptionService.instance.setBusinessId(businessId);

      setState(() {
        _success = 'Abonnement activé avec succès ! Valide pour 30 jours.';
        _voucherController.clear();
      });
      await _checkSubscription();
    } catch (e) {
      setState(() => _error = 'Erreur: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _activateWithPoints() async {
    final businessId = _businessIdController.text.trim();
    if (businessId.isEmpty) {
      setState(() => _error = 'ID du commerce requis');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
      _success = null;
    });

    try {
      final points = await ProprioPointsService.instance.points;
      final requiredPoints = 5000;

      if (points < requiredPoints) {
        setState(() => _error = 'Points insuffisants. Vous avez $points pts, il faut $requiredPoints pts.');
        return;
      }

      final success = await ProprioPointsService.instance.deductPoints(requiredPoints);
      if (!success) {
        setState(() => _error = 'Erreur lors de la déduction des points');
        return;
      }

      await ProprioSubscriptionService.instance.activate(days: 30);
      await ProprioSubscriptionService.instance.setBusinessId(businessId);

      setState(() {
        _success = 'Abonnement activé avec 5000 points ! Valide pour 30 jours.';
      });
      await _checkSubscription();
    } catch (e) {
      setState(() => _error = 'Erreur: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _quickSubscribe() async {
    final businessId = _businessIdController.text.trim();
    if (businessId.isEmpty) {
      setState(() => _error = 'ID du commerce requis');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
      _success = null;
    });

    try {
      await ProprioSubscriptionService.instance.activate(days: 7);
      await ProprioSubscriptionService.instance.setBusinessId(businessId);

      setState(() {
        _success = 'Essai gratuit activé pour 7 jours !';
      });
      await _checkSubscription();
    } catch (e) {
      setState(() => _error = 'Erreur: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Abonnement Proprio'),
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatusCard(_isActive),
            const SizedBox(height: 20),
            if (!_isActive) ...[
              _buildBusinessIdCard(),
              const SizedBox(height: 20),
              _buildVoucherCard(),
              const SizedBox(height: 20),
              _buildPointsCard(),
              const SizedBox(height: 20),
              _buildQuickSubscribeCard(),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_error!, style: TextStyle(color: Colors.red.shade700, fontSize: 13))),
                  ],
                ),
              ),
            ],
            if (_success != null) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: Colors.green.shade700, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_success!, style: TextStyle(color: Colors.green.shade700, fontSize: 13))),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(bool isActive) {
    final daysRemaining = isActive ? ProprioSubscriptionService.instance.daysRemaining : 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isActive
              ? [AppColors.primaryGreen, const Color(0xFF1D9E75)]
              : [AppColors.primaryRed, const Color(0xFFC62828)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(
            isActive ? Icons.check_circle : Icons.lock_clock,
            size: 48,
            color: Colors.white70,
          ),
          const SizedBox(height: 12),
          Text(
            isActive ? 'Abonnement Actif' : 'Abonnement Requis',
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            isActive ? '$daysRemaining jours restants' : 'Accédez à toutes les fonctionnalités',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildBusinessIdCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('ID du commerce', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(
            controller: _businessIdController,
            decoration: InputDecoration(
              hintText: 'ex: B-4567-JP, R-1234-MK, H-5678-AB',
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.divider)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.primaryGreen, width: 2)),
            ),
            onChanged: (_) => setState(() { _error = null; _success = null; }),
          ),
        ],
      ),
    );
  }

  Widget _buildVoucherCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.card_membership, color: AppColors.primaryGreen, size: 20),
              const SizedBox(width: 8),
              const Text('Voucher', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _voucherController,
            decoration: InputDecoration(
              hintText: 'Entrez votre code voucher (OFF-PRO-XXXX-XXXX)',
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.divider)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.primaryGreen, width: 2)),
            ),
            onChanged: (_) => setState(() { _error = null; _success = null; }),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _activateWithVoucher,
              icon: _isLoading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check, size: 18),
              label: Text(_isLoading ? 'Activation...' : 'Activer avec voucher'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPointsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.stars, color: AppColors.primaryAmber, size: 20),
              const SizedBox(width: 8),
              const Text('Points', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          Text('Payer avec vos points (5 000 pts requis)', style: TextStyle(fontSize: 13, color: Colors.grey[600])),
          const SizedBox(height: 12),
          FutureBuilder<int>(
            future: ProprioPointsService.instance.points,
            builder: (context, snapshot) {
              final points = snapshot.data ?? 0;
              return Text('Solde: $points points', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: points >= 5000 ? AppColors.primaryGreen : AppColors.primaryRed));
            },
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _activateWithPoints,
              icon: _isLoading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.stars, size: 18),
              label: Text(_isLoading ? 'Activation...' : 'Payer 5 000 points'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryAmber,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickSubscribeCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flash_on, color: AppColors.primaryBlue, size: 20),
              const SizedBox(width: 8),
              const Text('One Click', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          Text('Essai gratuit de 7 jours sans engagement', style: TextStyle(fontSize: 13, color: Colors.grey[600])),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _quickSubscribe,
              icon: _isLoading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.play_arrow, size: 18),
              label: Text(_isLoading ? 'Activation...' : 'Essai gratuit 7 jours'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
