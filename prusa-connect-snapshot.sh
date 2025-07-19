#!/bin/sh
SCRIPT_NAME=$(realpath $0)
SCRIPT_DIR=$(dirname $SCRIPT_NAME)

SNAPSHOT_NAME=/tmp/snapshot
IMAGE_NAME=/tmp/prusa-connect-snapshot

. $SCRIPT_DIR/.env

test -n "$PRUSA_CONNECT_CAMERA_FINGERPRINT" || echo "WARNING \$PRUSA_CONNECT_CAMERA_FINGERPRINT not set, exiting."
test -n "$PRUSA_CONNECT_CAMERA_FINGERPRINT" || exit 5
test -n "$PRUSA_CONNECT_CAMERA_TOKEN" || echo "WARNING \$PRUSA_CONNECT_CAMERA_TOKEN not set, exiting."
test -n "$PRUSA_CONNECT_CAMERA_TOKEN" || exit 5



trap "logger -s -t prusa-connect SIGINT received, exiting...; exit 0" INT

logger -s -t prusa-connect "Starting camera loop..."
while true; do
  rm -f $IMAGE_NAME.jpg
  cp $SNAPSHOT_NAME.jpg $IMAGE_NAME.jpg

  image_size=$(stat -c %s $IMAGE_NAME.jpg)

  # push image to Prusa Connect, print return code, it should be 204 if all is ok, if not then you will see error message
  $CURL_BIN -X PUT "${PRUSA_CONNECT_URL}" \
    -H "Accept: text/plain" \
    -H "Content-type: image/jpg" \
    -H "Fingerprint: ${PRUSA_CONNECT_CAMERA_FINGERPRINT}" \
    -H "Token: ${PRUSA_CONNECT_CAMERA_TOKEN}" \
    -H "Content-length: ${image_size}" \
    --data-binary "@$IMAGE_NAME.jpg" \
    --no-progress-meter \
    --compressed \
    --output $IMAGE_NAME.response \
    -w "Snapshot upload status: %{http_code}\n" \
    ${CURL_EXTRA_PARAMS} | logger -t prusa-connect

  sleep "${SLEEP:-60}"

done

