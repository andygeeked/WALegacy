#!/bin/bash
# Builds a static Cydia/Sileo repository in ./docs/repo from the .deb files in ./packages.
# Run inside WSL/Ubuntu: sudo apt install dpkg-dev bzip2 gzip   Then commit docs/repo and push (GitHub Pages serves it).
set -e
cd "$(dirname "$0")/.."
make package
mkdir -p docs/repo/debs
# Never delete anything in debs/: other packages (tweaks) live there too. Only our own .deb files are copied in (same name = replaced).
cp packages/*.deb docs/repo/debs/
cd docs/repo
dpkg-scanpackages -m debs /dev/null > Packages 2>/dev/null
bzip2 -kf Packages
gzip -kf Packages
cat > Release <<REL
Origin: WALegacy
Label: WALegacy
Suite: stable
Version: 1.0
Codename: ios
Architectures: iphoneos-arm
Components: main
Description: WALegacy - unofficial native companion client for iOS 6
REL
echo "Done. Commit docs/repo (e.g. GitHub Pages) and add its URL as a source in Cydia."
