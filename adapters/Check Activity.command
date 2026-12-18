#!/bin/sh
set -eu
cd "$(dirname "$0")"
report="$PWD/Activity $(date +%Y%m%d-%H%M%S).html"
/bin/sh ./doonce activity --capture "$report"
/usr/bin/open "$report"
