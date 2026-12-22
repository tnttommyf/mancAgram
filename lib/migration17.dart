// Only the retired local gate used this key. Never open its value or depend
// on successful deletion to start the app. Retry on every launch.
Future<bool> clearLegacyGate(Future<void> Function(String) erase) async {
  try {
    await erase('app-lock').timeout(const Duration(seconds: 2));
    return true;
  } catch (_) {
    return false;
  }
}
