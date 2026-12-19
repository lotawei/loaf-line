#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
GDFORMAT="${GDFORMAT:-gdformat}"
GDLINT="${GDLINT:-gdlint}"

FILES=()
while IFS= read -r f; do
  FILES+=("$f")
done < <(find core sim view platform tests -name '*.gd' -type f | sort)
if [[ ${#FILES[@]} -eq 0 ]]; then
  echo "no gd files under core/sim/view/platform/tests"
  exit 1
fi

echo "gdformat --check ${#FILES[@]} files"
"$GDFORMAT" --check "${FILES[@]}"
echo "gdlint ${#FILES[@]} files"
"$GDLINT" "${FILES[@]}"
echo "lint ok"
