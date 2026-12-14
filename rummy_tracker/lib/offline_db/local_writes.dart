/// Serializes score writes and retries failed snapshots before a Play restart.
class LocalWrites {
  // ponytail: app-wide queue; split by storage key if write volume becomes a bottleneck.
  static Future<void> _tail = Future.value();
  static final _failed = <String, Future<bool> Function()>{};

  static Future<void> run(String key, Future<bool> Function() write) {
    final result = _tail.then((_) async {
      if (!await write()) throw StateError('Could not save $key');
    });
    _tail = result.then(
      (_) {
        _failed.remove(key);
      },
      onError: (Object error, StackTrace stack) {
        _failed[key] = write;
      },
    );
    return result;
  }

  static Future<void> flush() async {
    await _tail;
    for (final entry in Map.of(_failed).entries) {
      await run(entry.key, entry.value);
    }
    await _tail;
  }
}
