#!/bin/sh
#
# This source file is part of the Stanford Spezi open-source project.
#
# SPDX-FileCopyrightText: 2026 Stanford University and the project authors (see CONTRIBUTORS.md)
#
# SPDX-License-Identifier: MIT
#

set -eu

helper="$(cd "$(dirname "$0")/.." && pwd)/skills/spezi-platform-selection/scripts/clone-template.sh"
workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT
cd "$workdir"
mkdir bin
export PATH="$PWD/bin:$PATH"
cat > bin/npx <<'STUB'
#!/bin/sh
set -eu
[ "$1" = create-spezivibe-app ]
echo "$2" >> invocations
case "$STUB_RESULT" in
  cancel) exit 0 ;;
  partial|complete)
    mkdir -p "$2/app"
    echo '{"main":"expo-router/entry"}' > "$2/package.json"
    echo 'module.exports = {}' > "$2/app.config.js"
    if [ "$STUB_RESULT" = complete ]; then
      echo 'export default function Layout() { return null }' > "$2/app/_layout.tsx"
    fi
    ;;
esac
STUB
chmod +x bin/npx

expect_failure() {
  if STUB_RESULT="$1" sh "$helper" react-native "$2" > stdout 2> stderr; then
    echo "Unexpected success for $1 generation into $2" >&2
    exit 1
  fi
  [ -s stderr ]
  if grep -q 'Generated a SpeziVibe React Native app' stdout; then
    echo "Reported successful generation into $2" >&2
    exit 1
  fi
}

expect_failure cancel missing
[ ! -e missing ]

mkdir existing
expect_failure cancel existing
[ ! -e existing/package.json ]

ln -s missing-target dangling-link
expect_failure cancel dangling-link
[ -L dangling-link ]
[ ! -e missing-target ]

expect_failure partial unfinished
[ -f unfinished/package.json ]

STUB_RESULT=complete sh "$helper" react-native generated > stdout
grep -q 'Generated a SpeziVibe React Native app in generated' stdout

# Existing project files must never be mistaken for fresh generator output.
echo 'keep my changes' > generated/app/_layout.tsx
expect_failure complete generated
[ "$(cat generated/app/_layout.tsx)" = 'keep my changes' ]
[ "$(cat invocations)" = "$(printf '%s\n' missing unfinished generated)" ]
