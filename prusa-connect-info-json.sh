#!/bin/sh
SCRIPT_NAME=$(realpath $0)
SCRIPT_DIR=$(dirname $SCRIPT_NAME)

INFO_TMP=/tmp/prusa-connect-info-current.json
INFO_LAST=/tmp/prusa-connect-info-last.json

. /etc/os-release
. /etc/profile > /dev/null
. $SCRIPT_DIR/.env

test -n "$PRUSA_CONNECT_CAMERA_FINGERPRINT" || echo "WARNING \$PRUSA_CONNECT_CAMERA_FINGERPRINT not set, exiting."
test -n "$PRUSA_CONNECT_CAMERA_FINGERPRINT" || exit 5
test -n "$PRUSA_CONNECT_CAMERA_TOKEN" || echo "WARNING \$PRUSA_CONNECT_CAMERA_TOKEN not set, exiting."
test -n "$PRUSA_CONNECT_CAMERA_TOKEN" || exit 5


if [[ -n "$ONLINE_CHECK_HOST" ]]; then
  while true; do  
    if ping -q -4 -c1 -w2 "$ONLINE_CHECK_HOST" >/dev/null; then
      logger -s -t prusa-connect "API reachable (ping)"
      break
    else
      logger -s -t prusa-connect "API not reachable (ping), waiting 60 seconds"
      sleep 60
    fi
  done
fi

#set
#      \"wifi_ssid\": \"$wlan_ssid\"

config_name=$(hostname -s)
sensor_width=$(sensor width 2>/dev/null)
sensor_height=$(sensor height 2>/dev/null)
sensor_name=$(sensor name 2>/dev/null)
build_id=$(echo "${BUILD_ID:-unknown}" | cut -d',' -f 1 | cut -b1-16 )
image_id=$(echo "${IMAGE_ID:-unknown}" | cut -b1-32 )
manufacturer_id=${ID:-thingino}

echo "{
  \"config\": {
    \"name\": \"${config_name}\",
    \"resolution\": {
      \"width\": ${sensor_width:-0},
      \"height\": ${sensor_height:-0}
    },
    \"network_info\": {
      \"wifi_mac\": \"${mac:-}\",
      \"wifi_ipv4\": \"${ip4:-}\"
    }
  },
  \"features\": [\"snapshot\"],
  \"device\": {
    \"type\": \"ESP32\",
    \"model\": \"${NAME}-webcam\",
    \"firmware_version\": \"${build_id}\",
    \"hardware_version\": \"${image_id}\",
    \"manufacturer\": \"${manufacturer_id}\"
  }
}" >$INFO_TMP

#cat $INFO_TMP

touch $INFO_LAST || (logger -s -t prusa-connect "Could not create $INFO_LAST, aborting" ; exit 1)

if  diff -q "$INFO_TMP" "$INFO_LAST" >/dev/null;
then
  logger -s -t prusa-connect "Camera info not changed, skipping update."
else
  logger -s -t prusa-connect "Camera info changed, updating ..."
  

#      -H "Accept: text/plain" \
#      --compressed \
  (  
    $CURL_BIN -X PUT "${PRUSA_CONNECT_URL_INFO}" \
      -H "Content-type: application/json" \
      -H "Fingerprint: ${PRUSA_CONNECT_CAMERA_FINGERPRINT}" \
      -H "Token: ${PRUSA_CONNECT_CAMERA_TOKEN}" \
      --data "@$INFO_TMP" \
      --no-progress-meter \
      -w "\nInfo update status: %{http_code}\n" \
      ${CURL_EXTRA_PARAMS} \
      && cat "$INFO_TMP" > "$INFO_LAST" 
   ) | logger -t prusa-connect 
fi
