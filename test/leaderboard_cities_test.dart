import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/data/leaderboard_locations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('worldwide city IDs resolve to names and legacy regions remain valid', () async {
    await LeaderboardLocations.load();
    expect(LeaderboardLocations.countries.length, greaterThan(200));
    final cities = LeaderboardLocations.cities('telangana');
    final hyderabad = cities.firstWhere((city) => city.name == 'Hyderabad');
    expect(hyderabad.key, startsWith('city-'));
    expect(LeaderboardLocations.districtName('telangana', hyderabad.key), 'Hyderabad');
    final us = LeaderboardLocations.regions('us').firstWhere((region) => region.name == 'California');
    expect(LeaderboardLocations.cities(us.key), isNotEmpty);
    expect(LeaderboardLocations.districtName(us.key, 'whole-region'), 'Whole region');
  });
}
