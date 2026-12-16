import '../models/meal_record.dart';

/// Gives an edit a newer version even if the device clock moved backwards.
DateTime nextMealEditTime(DateTime previous, DateTime now) =>
    now.isAfter(previous) ? now : previous.add(const Duration(microseconds: 1));

/// Merges a cloud snapshot with the current local records by meal ID.
/// Equal timestamps favor the cloud, matching the Firestore write check.
({
  List<MealRecord> meals,
  Set<String> added,
  Set<String> localNewer,
  bool changed,
})
mergeMealRecords({
  required List<MealRecord> local,
  required Iterable<MealRecord> cloud,
  required Set<String> pendingDeletes,
}) {
  final meals = List<MealRecord>.of(local);
  final indexes = {for (var i = 0; i < meals.length; i++) meals[i].id: i};
  final added = <String>{};
  final localNewer = <String>{};
  var changed = false;
  for (final remote in cloud) {
    if (pendingDeletes.contains(remote.id)) continue;
    final index = indexes[remote.id];
    if (index == null) {
      indexes[remote.id] = meals.length;
      meals.add(remote);
      added.add(remote.id);
      changed = true;
    } else {
      final current = meals[index];
      if (current.updatedAt.isAfter(remote.updatedAt)) {
        localNewer.add(remote.id);
      } else {
        // A path from another device cannot be used on this device.
        meals[index] = remote.withImagePath(current.imagePath);
        changed = true;
      }
    }
  }
  return (meals: meals, added: added, localNewer: localNewer, changed: changed);
}
