/// Retries a rejected local preference write once before reporting failure.
///
/// SharedPreferences may update its in-memory cache before the platform write
/// succeeds, so reading the cached value cannot confirm persistence.
Future<void> writeLocalPreference(
  String field,
  Future<bool> Function() write,
) async {
  Object? lastError;
  StackTrace? lastStack;
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      if (await write().timeout(const Duration(seconds: 4))) return;
      lastError = StateError('Local preference write rejected: $field');
      lastStack = StackTrace.current;
    } catch (error, stack) {
      lastError = error;
      lastStack = stack;
    }
  }
  Error.throwWithStackTrace(lastError!, lastStack!);
}
