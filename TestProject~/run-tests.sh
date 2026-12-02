#!/bin/sh
# Runs the package's EditMode tests in a throwaway URP host project and prints a summary.
#
#   ./run-tests.sh
#
# The host project is generated outside the package (so it never nests inside the package it tests), in
# URPTOON_TEST_HOST (default: $TMPDIR/urp-toon-test-host), from manifest.json and ProjectVersion.txt here. Its
# manifest points at this checkout, and reusing the folder keeps Unity's import cache between runs.
# UNITY may name the editor binary; otherwise the Unity Hub install matching ProjectVersion.txt is used (the -arm64
# install first on Apple silicon). The run keeps a graphics device (no -nographics), because the tests compile the
# shader. Exits with Unity's code: 0 when every test passed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
package=$(cd "$here/.." && pwd)
host=${URPTOON_TEST_HOST:-"${TMPDIR:-/tmp}/urp-toon-test-host"}
mkdir -p "$host/Assets" "$host/Packages" "$host/ProjectSettings" "$host/TestResults" "$host/Logs"
cp "$here/ProjectVersion.txt" "$host/ProjectSettings/ProjectVersion.txt"
sed "s|@PACKAGE@|$package|" "$here/manifest.json" > "$host/Packages/manifest.json"

version=$(sed -n 's/^m_EditorVersion: //p' "$here/ProjectVersion.txt")
hub=/Applications/Unity/Hub/Editor
if [ -z "${UNITY:-}" ]; then
  if [ "$(uname -m)" = arm64 ] && [ -x "$hub/$version-arm64/Unity.app/Contents/MacOS/Unity" ]; then
    UNITY="$hub/$version-arm64/Unity.app/Contents/MacOS/Unity"
  else
    UNITY="$hub/$version/Unity.app/Contents/MacOS/Unity"
  fi
fi
# Always pass a target: without one, Unity reopens the host project on whichever target the last run used.
if [ "$(uname)" = Darwin ]; then target=OSXUniversal; else target=Linux64; fi
results="$host/TestResults/editmode.xml"
log="$host/Logs/editmode.log"
rm -f "$results"

set +e
"$UNITY" -batchmode -projectPath "$host" -buildTarget "$target" -runTests -testPlatform EditMode \
  -testResults "$results" -logFile "$log"
status=$?
set -e

if [ -f "$results" ]; then
  sed -n 's/.*<test-run [^>]*result="\([^"]*\)"[^>]*total="\([0-9]*\)"[^>]*passed="\([0-9]*\)"[^>]*failed="\([0-9]*\)".*/result=\1 total=\2 passed=\3 failed=\4/p' "$results" | head -1
  grep '<test-case ' "$results" | grep 'result="Failed"' | sed 's/.*fullname="\([^"]*\)".*/FAILED \1/' || true
else
  echo "No test results; see $log (compile errors appear there)."
fi
echo "Unity exited with $status. Results: $results Log: $log"
exit $status
