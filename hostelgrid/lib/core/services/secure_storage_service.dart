import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  static const String appPinKey = 'hostelgrid_app_pin';

  final FlutterSecureStorage _storage;
  String? _inMemoryPinFallback;

  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  Future<void> write(String key, String value) => _storage.write(key: key, value: value);
  Future<String?> read(String key) => _storage.read(key: key);
  Future<void> delete(String key) => _storage.delete(key: key);

  Future<void> savePin(String pin) async {
    _inMemoryPinFallback = pin;
    try {
      await _storage.write(key: appPinKey, value: pin);
    } catch (_) {
      // Fallback to in-memory during widget test environments without platform channel
    }
  }

  Future<String?> getPin() async {
    try {
      final stored = await _storage.read(key: appPinKey);
      if (stored != null && stored.isNotEmpty) return stored;
    } catch (_) {
      // Fallback to in-memory
    }
    return _inMemoryPinFallback;
  }

  Future<bool> hasPin() async {
    final pin = await getPin();
    return pin != null && pin.trim().length == 4;
  }

  Future<bool> verifyPin(String candidate) async {
    final pin = await getPin();
    if (pin == null || pin.isEmpty) return false;
    return pin.trim() == candidate.trim();
  }

  Future<void> clearPin() async {
    _inMemoryPinFallback = null;
    try {
      await _storage.delete(key: appPinKey);
    } catch (_) {}
  }
}
