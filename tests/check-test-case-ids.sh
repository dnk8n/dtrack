#!/usr/bin/env bash
# Traceability between the tests, the test case catalog and the spec:
#
#   1. Every TC-… id an automated test references is in the catalog.
#   2. No id is defined twice in the catalog.
#   3. Every catalog id is cited by at least one spec requirement, and every
#      TC-… id the spec cites is in the catalog.
#   4. No spec requirement id (**ABC-123**) is defined twice.
#
# (The catalog may hold manual and planned cases with no automation yet.)
set -euo pipefail
cd "$(dirname "$0")/.."

catalog=docs/development/test-cases.md
spec=docs/spec
tc='TC-[A-Z0-9]+-[0-9]+'
failed=0
fail() {
    echo "$*"
    failed=1
}

# Ids defined in the catalog: the first cell of a table row.
defined=$(grep -oE "^\| ${tc} " "$catalog" | grep -oE "$tc")

# 1. Referenced by tests (suffixes such as TC-E2E-010a cite TC-E2E-010).
referenced=$(grep -rhoE "$tc" tests/db tests/api tests/e2e tests/run-ops-tests.sh \
    .github/workflows/bundle.yml dtrack/ui/src | sort -u)
for id in $referenced; do
    grep -qx "$id" <<<"$defined" || fail "MISSING from $catalog: $id (referenced by a test)"
done

# 2. Unique in the catalog.
for id in $(sort <<<"$defined" | uniq -d); do
    fail "DUPLICATE in $catalog: $id"
done

# 3. Catalog <-> spec.
cited=$(grep -rhoE "$tc" "$spec" | sort -u)
while read -r id; do
    grep -qx "$id" <<<"$cited" || fail "NOT CITED by any requirement in $spec/: $id"
done < <(sort -u <<<"$defined")
for id in $cited; do
    grep -qx "$id" <<<"$defined" || fail "MISSING from $catalog: $id (cited in $spec/)"
done

# 4. Requirement ids unique.
for id in $(grep -rhoE '^\*\*[A-Z]+-[0-9]{3}' "$spec" | tr -d '*' | sort | uniq -d); do
    fail "DUPLICATE requirement id in $spec/: $id"
done

if [[ "$failed" -ne 0 ]]; then
    exit 1
fi
echo "Traceability OK: $(wc -l <<<"$defined") test cases, all referenced ids documented, all cited by the spec."
