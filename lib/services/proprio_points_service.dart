import 'package:shared_preferences/shared_preferences.dart';

class ProprioPointsService {
  static final ProprioPointsService instance = ProprioPointsService._();
  ProprioPointsService._();

  static const String _pointsKey = 'proprio_points';

  Future<int> get points async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_pointsKey) ?? 0;
  }

  Future<void> addPoints(int amount) async {
    final current = await points;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_pointsKey, current + amount);
  }

  Future<bool> deductPoints(int amount) async {
    final current = await points;
    if (current < amount) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_pointsKey, current - amount);
    return true;
  }

  Future<void> resetPoints() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_pointsKey, 0);
  }
}
