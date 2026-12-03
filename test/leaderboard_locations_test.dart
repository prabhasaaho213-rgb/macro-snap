import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/data/leaderboard_locations.dart';
import 'package:macro_snap/services/leaderboard_remote.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'offline catalogue includes country, region and district options',
    () async {
      await LeaderboardLocations.load();
      final countries = LeaderboardLocations.countries.map(
        (country) => country.key,
      );
      expect(
        countries,
        containsAll(['in', 'us', 'ca', 'gb', 'jp', 'au', 'br', 'za']),
      );
      expect(countries.length, greaterThanOrEqualTo(249));

      final california = LeaderboardLocations.regions(
        'us',
      ).singleWhere((region) => region.name == 'California');
      final losAngeles = LeaderboardLocations.districts(
        california.key,
      ).singleWhere((district) => district.name == 'Los Angeles County');
      expect(LeaderboardLocations.countryName('us'), 'United States');
      expect(
        LeaderboardLocations.districtName(california.key, losAngeles.key),
        losAngeles.name,
      );
      expect(
        LeaderboardRemote.boardsFor(
          stateKey: california.key,
          district: losAngeles.key,
        ),
        [
          'country_us',
          'state_geo-us-5332921',
          'district_geo-us-5332921_geo-5368381',
        ],
      );
      expect(LeaderboardLocations.regions('aq').single.name, 'Countrywide');
    },
  );
}
