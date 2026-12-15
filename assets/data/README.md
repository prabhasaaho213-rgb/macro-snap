# Leaderboard locations

The country, first-level region and second-level district names are adapted
from the [GeoNames Gazetteer](https://www.geonames.org/) under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The app preserves
its existing India catalogue and board identifiers.

Download `countryInfo.txt`, `admin1CodesASCII.txt` and `admin2Codes.txt` from
the [GeoNames export directory](https://download.geonames.org/export/dump/).
Run `node tools/build_leaderboard_locations.js <dump-folder> <backend-checkout>`
from the app checkout to rebuild the bundled picker and backend region list
together.
