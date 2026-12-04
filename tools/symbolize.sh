#!/bin/bash
# Usage: tools/symbolize.sh <addr> [addr...]   (addresses from the in-app crash report, e.g. 0x0010524d)
# Run it in the project folder after "make package" so the unstripped binary is in .theos/obj.
set -e
BIN=$(find .theos/obj -type f -path '*armv7*' -name WALegacy 2>/dev/null | head -1)
[ -z "$BIN" ] && { echo "Unstripped binary not found in .theos/obj (run make package first)"; exit 1; }
NM=$(command -v llvm-nm || command -v nm || find "$THEOS/toolchain" -name 'llvm-nm' -o -name '*-nm' 2>/dev/null | head -1)
[ -z "$NM" ] && { echo "No nm tool found"; exit 1; }
"$NM" -n "$BIN" 2>/dev/null | awk '$2 ~ /[tT]/' > /tmp/wa_syms.txt
for a in "$@"; do
  awk -v a="$((a))" 'BEGIN{best=""} { v=strtonum("0x"$1); if (v<=a+0x4000) best=$0 } END{print best}' /tmp/wa_syms.txt | sed "s/^/$a -> /"
done
