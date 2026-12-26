/// Selects edits by their original edit time, independently for each field.
/// Legacy documents use their document timestamp until a field is edited.
({Map<String, dynamic> fields, Map<String, int> times}) mergeDietFields({
  required Map<String, dynamic> remote,
  required Map<String, int> remoteTimes,
  required int legacyTime,
  required Map<String, dynamic> local,
  required Map<String, int> localTimes,
}) {
  final fields = <String, dynamic>{};
  final times = Map<String, int>.of(remoteTimes);
  for (final entry in local.entries) {
    final localTime = localTimes[entry.key] ?? 0;
    final remoteTime = times[entry.key] ?? legacyTime;
    if (!remote.containsKey(entry.key) || localTime > remoteTime) {
      fields[entry.key] = entry.value;
      times[entry.key] = localTime;
    }
  }
  return (fields: fields, times: times);
}
