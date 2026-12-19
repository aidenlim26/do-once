#!/bin/bash
# Development-only CSV decoder. Neither app depends on Python.
set -euo pipefail
cd "$(dirname "$0")/.."
out=.build/test
xcrun swiftc -parse-as-library -swift-version 6 -target "$(uname -m)-apple-macosx14.0" -module-cache-path .build/modules -I "$out" -L "$out" -lDoOnceCore Tools/Measure.swift Tools/ActivationCases.swift -o "$out/Measure"
python3 -B -c 'import csv,json; print(json.dumps(list(csv.DictReader(open("../evaluation/desktop-trials.csv",encoding="utf-8")))))' | "$out/Measure"
