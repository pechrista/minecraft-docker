#!/bin/sh
set -e

BEDROCK_DIR="/bedrock"
PLUGINS_DIR="$BEDROCK_DIR/plugins"
PROPS_FILE="$BEDROCK_DIR/server.properties"

mkdir -p "$PLUGINS_DIR"
rm -f "$PLUGINS_DIR"/endstone_essmakitazo-*.whl
cp /opt/endstone-plugins/endstone_essmakitazo-*.whl "$PLUGINS_DIR/"

if [ ! -f "$PROPS_FILE" ]; then
    touch "$PROPS_FILE"
fi

TMP_PROPS=$(mktemp)
awk '
    /^[[:space:]]*[A-Za-z0-9._-]+[[:space:]]*=/ {
        key = $0
        sub(/^[[:space:]]*/, "", key)
        sub(/[[:space:]]*=.*/, "", key)
        var = "MC_" toupper(key)
        gsub(/[-.]/, "_", var)
        if (var in ENVIRON) {
            print key "=" ENVIRON[var]
            used[var] = 1
            printf "Overriding server.properties: %s (from %s)\n", key, var > "/dev/stderr"
            next
        }
    }
    { print }
    END {
        for (var in ENVIRON) {
            if (var !~ /^MC_[A-Z0-9_]+$/ || (var in used)) continue
            key = tolower(substr(var, 4))
            gsub(/_/, "-", key)
            print key "=" ENVIRON[var]
            printf "Adding new key to server.properties: %s (from %s) - check spelling if unexpected\n", key, var > "/dev/stderr"
        }
    }
' "$PROPS_FILE" > "$TMP_PROPS"
cat "$TMP_PROPS" > "$PROPS_FILE"
rm -f "$TMP_PROPS"

exec endstone --server-folder "$BEDROCK_DIR" --yes
