#!/bin/sh
# Crops and reads the labeled photos with the app's own code. Needs a Mac. Free.
set -eu
cd "$(dirname "$0")/.."
swiftc -O -o data/eval/phone-tool phone/main.swift ../../apps/ios/WatchApp/Services/WatchPhotoPreparer.swift
for set in ${1:-photos fresh held}; do ./data/eval/phone-tool "data/eval/$set" "data/eval/phone-$set"; done
