#!/bin/zsh
# Builds and signs build/Glossaries.app. Pass --run to start it afterwards.
set -euo pipefail
cd "${0:A:h}"

certificate="Glossaries Dev"
app=build/Glossaries.app

swift build -c release
rm -rf $app
mkdir -p $app/Contents/MacOS
cp App/Info.plist $app/Contents/
cp .build/release/Glossaries $app/Contents/MacOS/

if security find-identity -p codesigning | grep -q "\"$certificate\""; then
  codesign --force --sign "$certificate" $app
else
  codesign --force --sign - $app
  echo "warning: no \"$certificate\" certificate, so macOS forgets the permission after each rebuild." >&2
fi
echo "Built $PWD/$app"

if [[ ${1:-} == --run ]]; then
  pkill -x Glossaries && sleep 1
  open $app
fi
