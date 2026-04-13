#!/usr/bin/env bash
# Install NTRGhidra (NDS loader) into a Ghidra installation, with a headless-mode
# patch applied so it can be driven programmatically (via GhidraMCP or -import).
#
# Usage: GHIDRA_INSTALL_DIR=/path/to/ghidra ./scripts/install-nds-loader.sh
#
# See docs/NDS_LOADER_SETUP.md for details on what the patch does.
set -euo pipefail

if [[ -z "${GHIDRA_INSTALL_DIR:-}" ]]; then
    echo "error: GHIDRA_INSTALL_DIR not set" >&2
    exit 1
fi

if [[ ! -d "$GHIDRA_INSTALL_DIR/Ghidra" ]]; then
    echo "error: $GHIDRA_INSTALL_DIR doesn't look like a Ghidra install (no Ghidra/ subdir)" >&2
    exit 1
fi

NTRGHIDRA_VERSION="${NTRGHIDRA_VERSION:-v1.5.1}"
RELEASE_URL="https://github.com/pedro-javierf/NTRGhidra/releases/download/${NTRGHIDRA_VERSION}/NTRGhidra-build.zip"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PATCH_SRC="$REPO_ROOT/ntrghidra-patch/NTRGhidraLoader.java"
EXT_DIR="$GHIDRA_INSTALL_DIR/Ghidra/Extensions"

if [[ ! -f "$PATCH_SRC" ]]; then
    echo "error: missing $PATCH_SRC" >&2
    exit 1
fi

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

echo "==> downloading NTRGhidra $NTRGHIDRA_VERSION"
curl -fsSL "$RELEASE_URL" -o "$TMPDIR/NTRGhidra-build.zip"

echo "==> extracting release archive"
(cd "$TMPDIR" && unzip -q NTRGhidra-build.zip)
# Release contains an inner zip — find and extract it into Extensions/.
INNER_ZIP="$(find "$TMPDIR" -maxdepth 2 -name 'ghidra_*_NTRGhidra.zip' | head -n1)"
if [[ -z "$INNER_ZIP" ]]; then
    echo "error: could not find inner zip in release archive" >&2
    exit 1
fi

echo "==> installing NTRGhidra into $EXT_DIR"
rm -rf "$EXT_DIR/NTRGhidra"
(cd "$EXT_DIR" && unzip -q "$INNER_ZIP")

echo "==> compiling headless-mode patch"
GH="$GHIDRA_INSTALL_DIR/Ghidra"
CP="$GH/Features/Base/lib/Base.jar:$GH/Framework/Docking/lib/Docking.jar:$GH/Framework/Generic/lib/Generic.jar:$GH/Framework/Gui/lib/Gui.jar:$GH/Framework/Project/lib/Project.jar:$GH/Framework/SoftwareModeling/lib/SoftwareModeling.jar:$GH/Framework/Utility/lib/Utility.jar:$EXT_DIR/NTRGhidra/lib/NTRGhidra.jar"
# Add everything else under Framework/Features to be safe (commons, bouncycastle, guava, ...)
CP="$CP:$(find "$GH" -name '*.jar' -path '*/Framework/*/lib/*' -o -name '*.jar' -path '*/Features/Base/lib/*' | tr '\n' ':')"

mkdir -p "$TMPDIR/classes"
javac -proc:none -cp "$CP" -d "$TMPDIR/classes" "$PATCH_SRC" 2>&1 | grep -v "^Note:" || true

if [[ ! -f "$TMPDIR/classes/ntrghidra/NTRGhidraLoader.class" ]]; then
    echo "error: compilation produced no output class" >&2
    exit 1
fi

echo "==> swapping patched class into NTRGhidra.jar"
(cd "$TMPDIR/classes" && jar uf "$EXT_DIR/NTRGhidra/lib/NTRGhidra.jar" ntrghidra/NTRGhidraLoader.class)

echo "done — NTRGhidra (patched) installed at $EXT_DIR/NTRGhidra"
echo
echo "To verify, run:"
echo "  $GHIDRA_INSTALL_DIR/support/analyzeHeadless <PROJECT_DIR> <PROJECT_NAME> \\"
echo "      -import /path/to/game.nds"
