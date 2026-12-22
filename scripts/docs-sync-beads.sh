#!/usr/bin/env bash
# docs-sync-beads — refresh docs/vendor/beads/ from upstream
#
# Clones the Beads repo at the pinned v1.4.2 tag, copies the curated subset
# (docs -> site/, CHANGELOG.md) into docs/vendor/beads/, and records the
# upstream commit in UPSTREAM_COMMIT.txt.
#
# Usage:
#   mise run docs-sync-beads         # refresh from v1.4.2
#   BEADS_REF=main mise run docs-sync-beads   # refresh from main (for testing)
#
# Needs the docs/ layout Beads uses today; tags up to v1.1.0 keep the site in
# website/docs and are refused.
#
# Idempotent: overwrites the vendored tree, never leaves stale files.
# Exit non-zero on any failure (no half-refreshed state).

set -euo pipefail

REF="${BEADS_REF:-v1.4.2}"
REPO="https://github.com/gastownhall/beads.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
VENDOR_DIR="$PROJECT_DIR/docs/vendor/beads"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "==> Cloning $REPO @ $REF into $TMP"
git clone --depth 1 --branch "$REF" --quiet "$REPO" "$TMP/beads"

cd "$TMP/beads"
UPSTREAM_SHA="$(git rev-parse HEAD)"
echo "==> Upstream commit: $UPSTREAM_SHA"

# Check the layout before touching the vendored copy, so an upstream move
# aborts here instead of leaving a half-refreshed tree.
for f in CHANGELOG.md docs/index.md docs/cli-reference docs/integrations/claude-code.md \
         docs/reference/worktrees.md docs/multi-agent/multi-repo-migration.md; do
    [ -e "$f" ] || { echo "ERROR: $f not found in $REF — upstream docs layout changed" >&2; exit 1; }
done

STAGE="$TMP/stage"
mkdir -p "$STAGE"
cp CHANGELOG.md "$STAGE/CHANGELOG.md"
cp -r docs "$STAGE/site"

# Scoped prune: keep only the integrations we use
echo "==> Pruning non-Claude integrations from site/"
find "$STAGE/site/integrations" -type f \
    ! -name 'index.md' ! -name 'claude-code.md' ! -name 'claude-code-plugin.md' \
    ! -name 'mcp-server.md' -delete

# Drop site tooling and images, the single-page CLI reference (duplicate of
# cli-reference/) and the pointer stub for old links
rm -rf "$STAGE/site/images" "$STAGE/site/diagrams"
rm -f "$STAGE/site/docs.json" "$STAGE/site/cli-docs.pin" \
      "$STAGE/site/CLI_REFERENCE.md" "$STAGE/site/RECOVERY.md"

echo "$UPSTREAM_SHA" > "$STAGE/UPSTREAM_COMMIT.txt"

echo "==> Refreshing $VENDOR_DIR"
rm -rf "$VENDOR_DIR"
mkdir -p "$(dirname "$VENDOR_DIR")"
cp -r "$STAGE" "$VENDOR_DIR"

echo "==> Done. Vendored $(find "$VENDOR_DIR" -type f | wc -l) files."
echo "    Pin: $REF @ $UPSTREAM_SHA"
