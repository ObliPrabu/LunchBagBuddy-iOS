#!/bin/sh
set -e
cd "$(dirname "$0")/.."
mkdir -p build
swiftc LunchPick/LunchPicker.swift LunchPick/LunchData.swift LunchPick/Catalog.swift tests/main.swift -o build/logic-tests
./build/logic-tests
