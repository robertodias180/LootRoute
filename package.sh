#!/bin/sh
# Builds dist/LootRoute-<version>.zip: unzip it into World of Warcraft/_<client>_/Interface/AddOns.
set -e
cd "$(dirname "$0")"
version=$(sed -n 's/^## Version: //p' LootRoute/LootRoute.toc | tr -d '\r')
mkdir -p dist
rm -f "dist/LootRoute-$version.zip"
zip -qr "dist/LootRoute-$version.zip" LootRoute -x '*.DS_Store'
echo "dist/LootRoute-$version.zip"
