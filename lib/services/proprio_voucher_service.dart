import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

class ProprioVoucherService {
  static const _usedVouchersKey = 'used_proprio_vouchers';

  static const _chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static String _hashId(String id) {
    int hash = 0;
    for (var i = 0; i < id.length; i++) {
      hash = ((hash << 5) - hash) + id.codeUnitAt(i);
      hash = hash.toSigned(32);
    }
    final positive = hash.abs();
    var result = '';
    var num = positive;
    for (var i = 0; i < 4; i++) {
      result = '${_chars[num % _chars.length]}$result';
      num = num ~/ _chars.length;
    }
    return result;
  }

  static String _randomChars(int length) {
    final rng = Random();
    return List.generate(length, (_) => _chars[rng.nextInt(_chars.length)]).join();
  }

  static String generateOfflineVoucher(String businessId) {
    final hash = _hashId(businessId);
    final random = _randomChars(4);
    return 'OFF-PRO-$hash-$random';
  }

  static String generatePointsVoucher(String businessId, int points) {
    final hash = _hashId(businessId);
    final hexPoints = points.toRadixString(16).toUpperCase().padLeft(4, '0');
    final check = _randomChars(2);
    return 'PTS-PRO-$hash-$hexPoints-$check';
  }

  static String? extractBusinessHash(String code) {
    final parts = code.trim().toUpperCase().split('-');
    if (parts.length >= 3 && (parts[0] == 'OFF' || parts[0] == 'PTS') && parts[1] == 'PRO') {
      return parts[2];
    }
    return null;
  }

  static bool codeBelongsToBusiness(String code, String businessId) {
    final codeHash = extractBusinessHash(code);
    if (codeHash == null) return false;
    final expectedHash = _hashId(businessId);
    return codeHash == expectedHash;
  }

  static Future<bool> isCodeUsed(String code) async {
    final prefs = await SharedPreferences.getInstance();
    final used = prefs.getStringList(_usedVouchersKey) ?? [];
    return used.contains(code.trim().toUpperCase());
  }

  static Future<void> markCodeUsed(String code) async {
    final prefs = await SharedPreferences.getInstance();
    final used = prefs.getStringList(_usedVouchersKey) ?? [];
    used.add(code.trim().toUpperCase());
    await prefs.setStringList(_usedVouchersKey, used);
  }

  static Future<String?> validateOfflineVoucher(String code, String businessId) async {
    final trimmedCode = code.trim().toUpperCase();
    final parts = trimmedCode.split('-');
    if (parts.length != 4 || parts[0] != 'OFF' || parts[1] != 'PRO') {
      return 'Code invalide. Format attendu: OFF-PRO-XXXX-XXXX';
    }

    if (!codeBelongsToBusiness(trimmedCode, businessId)) {
      return 'Ce code ne correspond pas à votre établissement';
    }

    if (await isCodeUsed(trimmedCode)) {
      return 'Ce code a déjà été utilisé. Contactez le support pour un nouveau voucher.';
    }

    return null;
  }

  static Future<String?> validatePointsVoucher(String code, String businessId) async {
    final trimmedCode = code.trim().toUpperCase();
    final parts = trimmedCode.split('-');
    if (parts.length != 5 || parts[0] != 'PTS' || parts[1] != 'PRO') {
      return 'Code invalide. Format attendu: PTS-PRO-XXXX-XXXX-XXXX';
    }

    if (!codeBelongsToBusiness(trimmedCode, businessId)) {
      return 'Ce code ne correspond pas à votre établissement';
    }

    if (await isCodeUsed(trimmedCode)) {
      return 'Ce code a déjà été utilisé. Contactez le support pour un nouveau voucher.';
    }

    return null;
  }

  static int? extractPointsFromCode(String code) {
    final parts = code.trim().toUpperCase().split('-');
    if (parts.length != 5 || parts[0] != 'PTS' || parts[1] != 'PRO') return null;
    try {
      return int.parse(parts[3], radix: 16);
    } catch (_) {
      return null;
    }
  }
}
