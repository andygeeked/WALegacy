#!/bin/bash
# Usage: tools/set_github_user.sh YourGitHubName
# Points every link (website, Cydia source, README) at your own GitHub account.
set -e
[ -n "$1" ] || { echo "Usage: $0 <github-username>"; exit 1; }
cd "$(dirname "$0")/.."
U="$1"; L=$(echo "$U" | tr 'A-Z' 'a-z')
grep -rIl --exclude-dir=.git --exclude-dir=.theos --exclude-dir=packages -e 'github.com/andygeeked/' -e 'andygeeked.github.io' . | while read f; do
  sed -i "s#github.com/andygeeked/#github.com/$U/#g; s#andygeeked.github.io#$L.github.io#g" "$f"; echo "updated $f"
done
echo "Done. Website: https://$L.github.io/WALegacy/   Cydia source: https://$L.github.io/WALegacy/repo/"
