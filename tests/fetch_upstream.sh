#!/bin/sh
# Downloads the public AtlasLootClassic (the project AtlasLoot Forever is based on) into tests/fixtures,
# so tests/test_atlasloot_real.lua can run against real data. To test against AtlasLoot Forever itself,
# copy its AtlasLootClassic* folders from your game's Interface/AddOns into tests/fixtures instead
# (or set ATLASLOOT_DIR to that folder).
set -e
cd "$(dirname "$0")/.."
rm -rf tests/fixtures /tmp/lootroute-alc
git clone -q --depth 1 https://github.com/Hoizame/AtlasLootClassic /tmp/lootroute-alc
mkdir -p tests/fixtures
for module in AtlasLootClassic AtlasLootClassic_DungeonsAndRaids AtlasLootClassic_Factions AtlasLootClassic_Collections; do
	cp -R "/tmp/lootroute-alc/$module" tests/fixtures/
done
echo "AtlasLoot test data in tests/fixtures"
