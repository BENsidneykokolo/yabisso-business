import 'package:bcrypt/bcrypt.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class PinService {
  static const String _pinHashKey = 'owner_pin_hash';
  static const String _pinEnabledKey = 'pin_enabled';
  static const String _failCountKey = 'pin_fail_count';
  static const String _lockoutKey = 'pin_lockout_until';
  static final _storage = const FlutterSecureStorage();

  static Future<bool> isPinSet() async {
    return await _storage.read(key: _pinHashKey) != null;
  }

  static Future<bool> isPinEnabled() async {
    final enabled = await _storage.read(key: _pinEnabledKey);
    return enabled == 'true';
  }

  static Future<bool> isLocked() async {
    final lockoutStr = await _storage.read(key: _lockoutKey);
    if (lockoutStr == null) return false;
    final lockoutUntil = DateTime.tryParse(lockoutStr);
    if (lockoutUntil == null) return false;
    if (DateTime.now().isBefore(lockoutUntil)) return true;
    await _storage.delete(key: _lockoutKey);
    await _storage.delete(key: _failCountKey);
    return false;
  }

  static Future<void> setPin(String pin) async {
    final hash = BCrypt.hashpw(pin, BCrypt.gensalt());
    await _storage.write(key: _pinHashKey, value: hash);
    await _storage.write(key: _pinEnabledKey, value: 'true');
    await _storage.delete(key: _failCountKey);
    await _storage.delete(key: _lockoutKey);
  }

  static Future<bool> verifyPin(String pin) async {
    if (await isLocked()) return false;

    final savedHash = await _storage.read(key: _pinHashKey);
    if (savedHash == null) return false;

    final valid = BCrypt.checkpw(pin, savedHash);
    if (valid) {
      await _storage.delete(key: _failCountKey);
      await _storage.delete(key: _lockoutKey);
      return true;
    } else {
      final failCountStr = await _storage.read(key: _failCountKey) ?? '0';
      final failCount = int.parse(failCountStr) + 1;
      await _storage.write(key: _failCountKey, value: failCount.toString());

      if (failCount >= 5) {
        final lockoutUntil = DateTime.now().add(const Duration(minutes: 5));
        await _storage.write(key: _lockoutKey, value: lockoutUntil.toIso8601String());
      }
      return false;
    }
  }

  static Future<void> removePin() async {
    await _storage.delete(key: _pinHashKey);
    await _storage.write(key: _pinEnabledKey, value: 'false');
    await _storage.delete(key: _failCountKey);
    await _storage.delete(key: _lockoutKey);
  }

  static Future<void> togglePin(bool enabled) async {
    await _storage.write(key: _pinEnabledKey, value: enabled.toString());
  }
}
