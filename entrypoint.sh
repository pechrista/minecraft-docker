#!/bin/sh
set -e

MARKER_FILE="/bedrock/.current_version"

echo 'Checking Mojang API for the latest Bedrock server version...'
API_RESPONSE=$(curl -s https://net-secondary.web.minecraft-services.net/api/v1.0/download/links)
DOWNLOAD_URL=$(echo "$API_RESPONSE" | jq -r '.result.links[] | select(.downloadType=="serverBedrockLinux") | .downloadUrl')

if [ -z "$DOWNLOAD_URL" ] || [ "$DOWNLOAD_URL" = "null" ]; then
    echo "Warning: Could not fetch download URL from API. Falling back to existing local installation..."
else
    # Extract a unique identifier from the URL (Mojang URLs usually contain the version number)
    # Example: https://.../bedrock-server-1.21.2.02.zip -> 1.21.2.02
    LATEST_VERSION=$(echo "$DOWNLOAD_URL" | grep -oE 'bedrock-server-[0-9.]+' | sed 's/bedrock-server-//' || echo "$DOWNLOAD_URL")

    # Read the previously installed version if it exists
    INSTALLED_VERSION=""
    if [ -f "$MARKER_FILE" ]; then
        INSTALLED_VERSION=$(cat "$MARKER_FILE")
    fi

    if [ "$LATEST_VERSION" = "$INSTALLED_VERSION" ] && [ -f "/bedrock/bedrock_server" ]; then
        echo "Server is up to date (Version: $LATEST_VERSION). Skipping download."
    else
        echo "New version detected or fresh install required!"
        echo "Installed: [${INSTALLED_VERSION:-None}] -> Latest: [$LATEST_VERSION]"
        echo "Downloading version from: $DOWNLOAD_URL"

        mkdir -p /tmp/bedrock_download
        cd /tmp/bedrock_download

        if curl -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64)" -fsSL "$DOWNLOAD_URL" -o bedrock-server.zip; then
            unzip -q bedrock-server.zip
            rm bedrock-server.zip

            echo 'Syncing core executable and system files to persistent storage...'
            cp -f bedrock_server /bedrock/
            cp -f *.so /bedrock/ 2>/dev/null || true
            cp -rf behavior_packs /bedrock/
            cp -rf resource_packs /bedrock/
            cp -f *_packs.json /bedrock/ 2>/dev/null || true

            if [ ! -f /bedrock/server.properties ]; then cp server.properties /bedrock/; fi
            if [ ! -f /bedrock/allowlist.json ]; then cp allowlist.json /bedrock/; fi
            if [ ! -f /bedrock/permissions.json ]; then cp permissions.json /bedrock/; fi

            # Save the version token to your persistent directory so it survives restarts
            echo "$LATEST_VERSION" > "$MARKER_FILE"
        else
            echo "Error: Download failed. Sticking with existing installation."
        fi

        cd /bedrock
        rm -rf /tmp/bedrock_download
    fi
fi

# Apply server.properties overrides from environment variables.
# Any key in server.properties can be overridden with MC_<KEY>, where the key is
# uppercased and '-' / '.' become '_' (e.g. level-name -> MC_LEVEL_NAME).
# Keys without a matching variable keep their current value. MC_* variables with no
# matching key (e.g. keys Mojang ships commented out) are appended as new keys
# (MC_SERVER_IP -> server-ip).
PROPS_FILE="/bedrock/server.properties"
if [ -f "$PROPS_FILE" ]; then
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
                if (var == "MC_HOMES_MAX") continue
                if (var !~ /^MC_[A-Z0-9_]+$/ || (var in used)) continue
                key = tolower(substr(var, 4))
                gsub(/_/, "-", key)
                print key "=" ENVIRON[var]
                printf "Adding new key to server.properties: %s (from %s) - check spelling if unexpected\n", key, var > "/dev/stderr"
            }
        }
    ' "$PROPS_FILE" > "$TMP_PROPS"
    # Write in place to preserve ownership/permissions of the mounted file
    cat "$TMP_PROPS" > "$PROPS_FILE"
    rm -f "$TMP_PROPS"
else
    echo "Warning: $PROPS_FILE not found; skipping environment overrides."
fi

PACK_ID="225b3118-de01-4cca-83a1-fe2d675e0142"
PACK_MODULE_ID="7e0a1f8a-01cc-4057-8643-c7098bd449c3"
PACK_VERSION='[1, 1, 0]'
PACK_SOURCE="/opt/behavior-packs/home-commands"
PACK_DESTINATION="/bedrock/behavior_packs/home-commands"
PACK_CONFIG_DIR="/bedrock/config/$PACK_MODULE_ID"

rm -rf "$PACK_DESTINATION"
mkdir -p "$(dirname "$PACK_DESTINATION")"
cp -R "$PACK_SOURCE" "$PACK_DESTINATION"
mkdir -p "$PACK_CONFIG_DIR"
cp /opt/script-config/home-commands-permissions.json "$PACK_CONFIG_DIR/permissions.json"

MAX_HOMES=${MC_HOMES_MAX:-10}
case "$MAX_HOMES" in
    ''|*[!0-9]*)
        echo "Error: MC_HOMES_MAX must be an integer from 1 to 50." >&2
        exit 1
        ;;
esac
if [ "$MAX_HOMES" -lt 1 ] || [ "$MAX_HOMES" -gt 50 ]; then
    echo "Error: MC_HOMES_MAX must be an integer from 1 to 50." >&2
    exit 1
fi
printf 'export const MAX_HOMES = %s;\n' "$MAX_HOMES" > "$PACK_DESTINATION/scripts/config.js"

LEVEL_NAME=$(awk -F= '$1 == "level-name" { print substr($0, index($0, "=") + 1); exit }' "$PROPS_FILE")
LEVEL_NAME=${LEVEL_NAME:-Bedrock level}
WORLD_DIR="/bedrock/worlds/$LEVEL_NAME"
PACKS_FILE="$WORLD_DIR/world_behavior_packs.json"
mkdir -p "$WORLD_DIR"

if [ -f "$PACKS_FILE" ]; then
    TMP_PACKS=$(mktemp)
    jq \
        --arg pack_id "$PACK_ID" \
        --argjson version "$PACK_VERSION" \
        'if type != "array" then
            error("world_behavior_packs.json must contain an array")
        else
            map(select(.pack_id != $pack_id)) + [{"pack_id": $pack_id, "version": $version}]
        end' \
        "$PACKS_FILE" > "$TMP_PACKS"
    cat "$TMP_PACKS" > "$PACKS_FILE"
    rm -f "$TMP_PACKS"
else
    printf '[{"pack_id":"%s","version":%s}]\n' "$PACK_ID" "$PACK_VERSION" > "$PACKS_FILE"
fi

# Launch the server
cd /bedrock
chmod +x bedrock_server
exec ./bedrock_server