#!/bin/sh
# Compiles the native module and puts the release archives in dist/.
set -eu
cd "$(dirname "$0")"
${CC:-cc} -shared -fPIC -O2 -s -Wall -Wextra -fvisibility=hidden faim/src/script_pack.c -o faim/libfaim.so -lpthread
rm -rf dist
mkdir -p dist/pengvin
cp -r faim dist/pengvin/
cp README.md LICENSE dist/pengvin/faim/
if [ -d licenses ]; then cp -r licenses dist/pengvin/faim/; fi
(cd dist/pengvin && zip -qrX ../hunger-2.1.0-pengvin.zip faim)
mkdir -p dist/vise/scripts/faim
cp -r faim/scripts/. dist/vise/scripts/
cp README.md LICENSE dist/vise/scripts/faim/
if [ -d licenses ]; then cp -r licenses dist/vise/scripts/faim/; fi
(cd dist/vise && zip -qrX ../hunger-2.1.0-vise-scripts.zip scripts)
rm -rf dist/pengvin dist/vise
