'use strict';

const fs = require('node:fs');
const path = require('node:path');

const [dumpDirectory, backendDirectory] = process.argv.slice(2);
if (!dumpDirectory || !backendDirectory) {
  console.error('Usage: node tools/build_leaderboard_locations.js <GeoNames dump folder> <backend checkout>');
  process.exit(1);
}

function rows(file) {
  return fs.readFileSync(path.join(dumpDirectory, file), 'utf8')
    .split(/\r?\n/)
    .filter((line) => line && !line.startsWith('#'))
    .map((line) => line.split('\t'));
}

const countries = Object.fromEntries(rows('countryInfo.txt')
  .filter(([code]) => /^[A-Z]{2}$/.test(code))
  .sort((left, right) => left[4].localeCompare(right[4], 'en'))
  .map(([code, , , , name]) => [code.toLowerCase(), [name, {}]]));

const regionByCode = new Map();
for (const [code, name, , id] of rows('admin1CodesASCII.txt')) {
  const country = code.split('.')[0].toLowerCase();
  // The existing India catalogue uses keys already in production.
  if (country === 'in' || !countries[country] || !name || !/^\d+$/.test(id)) continue;
  countries[country][1][id] = [name, {}];
  regionByCode.set(code, id);
}

for (const [code, name, , id] of rows('admin2Codes.txt')) {
  const parts = code.split('.');
  const country = parts[0].toLowerCase();
  if (country === 'in' || !countries[country] || !name || !/^\d+$/.test(id)) continue;
  const regions = countries[country][1];
  const region = regionByCode.get(parts.slice(0, 2).join('.')) || '0';
  regions[region] ??= ['Other regions', {}];
  regions[region][1][id] = name;
}

const regionKeys = [];
for (const [country, [, regions]] of Object.entries(countries)) {
  if (country === 'in') continue;
  const keys = Object.keys(regions);
  if (keys.length === 0) regions['0'] = ['Countrywide', {}];
  else if (keys.length === 1 && regions['0']) regions['0'][0] = 'Countrywide';
  regionKeys.push(...Object.keys(regions).map((id) => `geo-${country}-${id}`));
}

const appData = path.resolve(__dirname, '../assets/data/leaderboard_locations.json');
const serverData = path.join(backendDirectory, 'leaderboard_regions.json');
fs.writeFileSync(appData, JSON.stringify(countries) + '\n');
fs.writeFileSync(serverData, JSON.stringify(regionKeys.sort()) + '\n');
