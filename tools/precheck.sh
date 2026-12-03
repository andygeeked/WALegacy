#!/bin/bash
# Run before the first "git push": looks for files and words that must never be published.
cd "$(dirname "$0")/.."
bad=0
for p in '*.p12' '*.pem' '*.mobileprovision' '*.log' '*.corrotto' '*.bak' '.env' 'signal_store*' 'wa_session*'; do
  f=$(find . -path ./.git -prune -o -path ./.theos -prune -o -name "$p" -print | head -5); [ -n "$f" ] && { echo "FOUND $p:"; echo "$f"; bad=1; }
done
g=$(grep -rIlE --exclude-dir=.git --exclude-dir=.theos --exclude=precheck.sh -e 'BEGIN (RSA |EC )?PRIVATE KEY' -e 'ghp_[A-Za-z0-9]{20,}' -e 'password *= *"' . | head -5)
[ -n "$g" ] && { echo "SECRET-LIKE TEXT in:"; echo "$g"; bad=1; }
[ $bad = 0 ] && echo "OK: nothing suspicious found." || echo "Check the files above before publishing."
du -sh --exclude=.git --exclude=.theos . 2>/dev/null | tail -1
