"""Build city picker data from GeoNames cities15000.zip and admin1CodesASCII.txt.

Usage: python tools/generate_leaderboard_cities.py CITIES_ZIP ADMIN1_FILE BACKEND_REGIONS_JSON
GeoNames data is licensed CC BY 4.0. Existing region identifiers are preserved.
"""
import json
import re
import sys
import unicodedata
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def normalize(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-z0-9]", "", s.lower().replace("and", ""))

def main():
    cities_zip, admin_file, backend_file = map(Path, sys.argv[1:4])
    locations = json.loads((ROOT / "assets/data/leaderboard_locations.json").read_text(encoding="utf8"))
    dart = (ROOT / "lib/services/leaderboard_remote.dart").read_text(encoding="utf8")
    states = dict(re.findall(r"key: '([^']+)',\s*name: '([^']+)'", dart))
    aliases = {normalize(name): key for key, name in states.items()}
    aliases.update({"jammuandkashmir": "jammu-kashmir", "jammu kashmir".replace(" ", ""): "jammu-kashmir",
                    "andamanandnicobarislands": "andaman-nicobar",
                    "dadranagarhavelianddamananddiu": "dadra-nagar-haveli-daman-diu"})
    admin = {}
    for line in admin_file.read_text(encoding="utf8").splitlines():
        fields = line.split("\t")
        if len(fields) >= 4:
            admin[fields[0]] = (fields[2], fields[3])
    regions = {}
    fallback = {}
    skipped = 0
    with zipfile.ZipFile(cities_zip) as archive:
        for line in archive.read("cities15000.txt").decode("utf8").splitlines():
            f = line.split("\t")
            if len(f) < 15 or f[8].lower() not in locations:
                continue
            country = f[8].lower()
            info = admin.get(f[8] + "." + f[10])
            region = None
            if country == "in" and info:
                region = aliases.get(normalize(info[0]))
            elif info and info[1] in locations[country][1]:
                region = "geo-" + country + "-" + info[1]
            if not region:
                if country == "in":
                    skipped += 1
                    continue
                region = "geo-" + country + "-0"
                fallback[region] = locations[country][0]
            regions.setdefault(region, []).append([f[0], f[1]])
    for country, data in locations.items():
        if country != "in" and not data[1]:
            fallback["geo-" + country + "-0"] = data[0]
    for values in regions.values():
        values.sort(key=lambda x: x[1].casefold())
    out = {"cities": dict(sorted(regions.items())), "fallbackRegions": dict(sorted(fallback.items()))}
    (ROOT / "assets/data/leaderboard_cities.json").write_text(
        json.dumps(out, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf8")
    allowed = set(json.loads(backend_file.read_text(encoding="utf8"))) | set(fallback)
    backend_file.write_text(json.dumps(sorted(allowed), separators=(",", ":")) + "\n", encoding="utf8")
    print("Cities", sum(map(len, regions.values())), "regions", len(regions), "fallbacks", len(fallback), "India unmatched", skipped)

if __name__ == "__main__":
    main()
