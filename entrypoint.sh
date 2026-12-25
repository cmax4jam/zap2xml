#!/bin/sh

SLEEP_TIME=${SLEEP_TIME:-21600}

# A value that sleep rejects would turn the loop below into a non-stop stream
# of requests to the listings API.
case $SLEEP_TIME in
    # A leading zero would make the arithmetic below read it as octal
    *[!0-9]* | 0*) VALID=false ;;
    *) [ "$SLEEP_TIME" -ge 60 ] && VALID=true || VALID=false ;;
esac
if [ "$VALID" = false ]; then
    echo "Invalid SLEEP_TIME: '$SLEEP_TIME' (expected seconds, 60 or more)" >&2
    exit 1
fi

# This shell is PID 1, which ignores signals it has no handler for. Children run
# in the background because a trap only fires while the shell is in "wait".
# Waiting for the child lets it finish writing the guide.
trap 'kill "$CHILD" 2>/dev/null; wait "$CHILD"; exit 0' TERM INT

while true; do
    DATE=$(date)
    echo "Starting zap2xml at: $DATE"
    node /opt/zap2xml/dist/index.js &
    CHILD=$!
    wait "$CHILD"
    EXIT_CODE=$?
    echo "Application exited with code: $EXIT_CODE"
    echo "Last run time: $DATE"
    echo "Will run in $((SLEEP_TIME / 60)) minutes"
    sleep "$SLEEP_TIME" &
    CHILD=$!
    wait "$CHILD"
done
