import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

class ProprioSubscriptionService {
  static final ProprioSubscriptionService instance = ProprioSubscriptionService._();
  ProprioSubscriptionService._();

  static const String _hasSubscriptionKey = 'proprio_has_subscription';
  static const String _subscriptionExpiresKey = 'proprio_subscription_expires';
  static const String _subscriptionPlanKey = 'proprio_subscription_plan';
  static const String _businessIdKey = 'proprio_business_id';

  static const String _plan = 'PRO';
  static const double _planPrice = 5000;

  StreamController<bool>? _subscriptionController;

  Stream<bool> get subscriptionStream => _subscriptionController?.stream ?? const Stream.empty();

  Future<bool> get isValid async {
    final prefs = await SharedPreferences.getInstance();
    final hasSub = prefs.getBool(_hasSubscriptionKey) ?? false;
    if (!hasSub) return false;

    final expiresStr = prefs.getString(_subscriptionExpiresKey);
    if (expiresStr == null) return false;

    try {
      final expires = DateTime.parse(expiresStr);
      if (expires.isBefore(DateTime.now())) {
        await deactivate();
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> get businessId async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_businessIdKey);
  }

  Future<void> setBusinessId(String businessId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_businessIdKey, businessId);
  }

  Future<DateTime?> get expiryDate async {
    final prefs = await SharedPreferences.getInstance();
    final expiresStr = prefs.getString(_subscriptionExpiresKey);
    if (expiresStr == null) return null;
    try {
      return DateTime.parse(expiresStr);
    } catch (_) {
      return null;
    }
  }

  Future<int> get daysRemaining async {
    final expires = await expiryDate;
    if (expires == null) return 0;
    final now = DateTime.now();
    final diff = expires.difference(now);
    return diff.inDays > 0 ? diff.inDays : 0;
  }

  Future<void> activate({int days = 30}) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final expires = now.add(Duration(days: days));
    await prefs.setBool(_hasSubscriptionKey, true);
    await prefs.setString(_subscriptionExpiresKey, expires.toIso8601String());
    await prefs.setString(_subscriptionPlanKey, _plan);
    _subscriptionController?.add(true);
  }

  Future<void> deactivate() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hasSubscriptionKey, false);
    await prefs.remove(_subscriptionExpiresKey);
    await prefs.remove(_subscriptionPlanKey);
    _subscriptionController?.add(false);
  }

  Future<void> init() async {
    _subscriptionController ??= StreamController<bool>.broadcast();
    final valid = await isValid;
    _subscriptionController!.add(valid);
  }

  void dispose() {
    _subscriptionController?.close();
    _subscriptionController = null;
  }
}
