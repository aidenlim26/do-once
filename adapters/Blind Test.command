#!/bin/sh
set -eu
cd "$(dirname "$0")"
report="$PWD/Blind Test $(date +%Y%m%d-%H%M%S).html"
/bin/sh ./doonce probe "$report"
/usr/bin/open "$report"
