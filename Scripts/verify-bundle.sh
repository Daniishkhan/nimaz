#!/bin/sh
set -eu

bundle=${1:-.build/Nimaz.app}
plist="$bundle/Contents/Info.plist"

[ -f "$plist" ] || { echo "Missing Info.plist: $plist" >&2; exit 1; }
[ -x "$bundle/Contents/MacOS/NimazApp" ] || { echo "Missing NimazApp executable" >&2; exit 1; }
[ -f "$bundle/Contents/Resources/ThirdPartyNotices/Adhan-LICENSE.txt" ] || {
  echo "Missing Adhan MIT notice" >&2
  exit 1
}

plutil -lint "$plist"

assert_plist_value() {
  key=$1
  expected=$2
  actual=$(plutil -extract "$key" raw -o - "$plist")
  [ "$actual" = "$expected" ] || {
    echo "Expected $key=$expected, got $actual" >&2
    exit 1
  }
}

assert_plist_value CFBundleExecutable NimazApp
assert_plist_value CFBundleIdentifier com.danish.nimaz
assert_plist_value CFBundlePackageType APPL
assert_plist_value LSMinimumSystemVersion 26.0
assert_plist_value LSUIElement true

codesign --verify --strict --verbose=2 "$bundle"
