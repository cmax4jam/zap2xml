#!/bin/sh
# Offline smoke test of a built image: scripts/smoke-test.sh IMAGE
# The listings API is replaced by a stub, everything else is the real container.
set -eu

IMAGE=$1
NAME="zap2xml-smoke-$$"
TMP=$(mktemp -d)
trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT

fail() {
    echo "FAIL: $1" >&2
    docker logs "$NAME" >&2 2>&1 || true
    exit 1
}

cat > "$TMP/stub.mjs" <<'STUB'
globalThis.fetch = async () =>
  Response.json({
    channels: [{
      callSign: "TEST", channelId: "1", channelNo: "2.1", affiliateName: null, thumbnail: null,
      events: [{
        startTime: "2025-07-18T19:00:00Z", endTime: "2025-07-18T20:00:00Z", duration: "60",
        flag: [], tags: [], program: { title: "A & B", id: "SH000000010000" },
      }],
    }],
  });
STUB
chmod 755 "$TMP"
chmod 644 "$TMP/stub.mjs"

# Hardened the way the README recommends
docker run -d --name "$NAME" --read-only --cap-drop ALL \
    --security-opt no-new-privileges --tmpfs /data:uid=1000,gid=1000 \
    -e OUTPUT_FILE=/data/xmltv.xml -e TIMESPAN=6 \
    -e NODE_OPTIONS="--import=/stub.mjs" -v "$TMP/stub.mjs:/stub.mjs:ro" \
    "$IMAGE" >/dev/null

i=0
until docker logs "$NAME" 2>&1 | grep -q "Will run in"; do
    i=$((i + 1))
    [ "$i" -lt 30 ] || fail "no completed run after 30s"
    sleep 1
done

docker exec "$NAME" cat /data/xmltv.xml > "$TMP/out.xml" || fail "no output file"
grep -q "<title>A &amp; B</title>" "$TMP/out.xml" || fail "unexpected output"
[ "$(docker exec "$NAME" id -u)" = 1000 ] || fail "running as root"
docker exec "$NAME" sh -c '! command -v npm' >/dev/null || fail "npm is in the image"

docker stop -t 10 "$NAME" >/dev/null
[ "$(docker inspect -f '{{.State.ExitCode}}' "$NAME")" = 0 ] || fail "did not stop cleanly"

for value in abc 0 09000; do
    if timeout 20 docker run --rm -e SLEEP_TIME=$value "$IMAGE" >/dev/null 2>&1; then
        fail "accepted SLEEP_TIME=$value"
    fi
done

# Without a read-only root: default output works, the code stays protected
docker run --rm --entrypoint sh "$IMAGE" -c \
    'touch /app/xmltv.xml && ! touch /opt/zap2xml/dist/x 2>/dev/null && ! mv /opt/zap2xml/dist /tmp/x 2>/dev/null' \
    || fail "unexpected permissions on /app or /opt/zap2xml"

echo "OK: $IMAGE"
