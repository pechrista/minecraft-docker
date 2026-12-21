#!/bin/sh
set -eu

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    echo "Usage: $0 <pack-name> <output-directory> [expected-version]" >&2
    exit 1
fi

PACK_NAME=$1
OUTPUT_DIR=$2
EXPECTED_VERSION=${3:-}
REPO_ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
PACK_DIR="$REPO_ROOT/behavior_packs/$PACK_NAME"
MANIFEST="$PACK_DIR/manifest.json"

case "$PACK_NAME" in
    ''|*[!a-z0-9-]*)
        echo "Error: pack name must use lowercase letters, numbers, and hyphens." >&2
        exit 1
        ;;
esac

if [ ! -f "$MANIFEST" ]; then
    echo "Error: behavior pack '$PACK_NAME' does not contain manifest.json." >&2
    exit 1
fi

VERSION=$(jq -er '.header.version | map(tostring) | join(".")' "$MANIFEST")
if [ -n "$EXPECTED_VERSION" ] && [ "$VERSION" != "$EXPECTED_VERSION" ]; then
    echo "Error: manifest version $VERSION does not match tag version $EXPECTED_VERSION." >&2
    exit 1
fi

jq -e '
    (.format_version == 2) and
    (.header.uuid | test("^[0-9a-fA-F-]{36}$")) and
    ([.header.uuid, (.modules[]?.uuid)] | length == (unique | length)) and
    ([.modules[] | select(.type == "script")] | length > 0)
' "$MANIFEST" >/dev/null

jq -r '.modules[] | select(.type == "script") | .entry' "$MANIFEST" |
while IFS= read -r entry; do
    if [ ! -f "$PACK_DIR/$entry" ]; then
        echo "Error: script entry '$entry' does not exist in '$PACK_NAME'." >&2
        exit 1
    fi
done

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR=$(CDPATH= cd -- "$OUTPUT_DIR" && pwd)
ARCHIVE="$OUTPUT_DIR/$PACK_NAME-$VERSION.mcpack"

rm -f "$ARCHIVE"
(
    cd "$PACK_DIR"
    zip -qr "$ARCHIVE" . -x 'README.md' '*.DS_Store'
)

echo "$ARCHIVE"
