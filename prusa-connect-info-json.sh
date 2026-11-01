#!/bin/sh
SCRIPT_NAME=$(realpath $0)
SCRIPT_DIR=$(dirname $SCRIPT_NAME)

INFO_TMP=/tmp/prusa-connect-info.json
INFO_LAST=$SCRIPT_DIR/prusa-connect-info-json.last

. /usr/share/common
. $OS_RELEASE_FILE
. $SCRIPT_DIR/.env

test -n "$PRUSA_CONNECT_CAMERA_FINGERPRINT" || echo "WARNING \$PRUSA_CONNECT_CAMERA_FINGERPRINT not set, exiting."
test -n "$PRUSA_CONNECT_CAMERA_FINGERPRINT" || exit 5
test -n "$PRUSA_CONNECT_CAMERA_TOKEN" || echo "WARNING \$PRUSA_CONNECT_CAMERA_TOKEN not set, exiting."
test -n "$PRUSA_CONNECT_CAMERA_TOKEN" || exit 5

wlan_dev=$(iface_default)
wlan_ip=$(ip r | sed -nE "/$wlan_dev/s/.+src ([0-9\.]+).+?/\1/p" | uniq)

echo "{
  \"config\": {
    \"name\": \"$(hostname -s)\",
    \"resolution\": {
      \"width\": $(sensor width),
      \"height\": $(sensor height)
    },
    \"network_info\": {
      \"wifi_mac\": \"$wlan_mac\",
      \"wifi_ipv4\": \"$wlan_ip\",
      \"wifi_ssid\": \"$wlan_ssid\"
    }
  },
  \"features\": [\"snapshot\"],
  \"device\": {
    \"type\": \"ESP32\",
    \"model\": \"${NAME}-webcam\",
    \"firmware_version\": \"$(echo $BUILD_ID | cut -d',' -f 1 | cut -b0-16)\",
    \"hardware_version\": \"$(echo $IMAGE_ID | cut -b0-32)\"
  }
}" >$INFO_TMP

#cat $INFO_TMP

touch $INFO_LAST || (logger -s -t prusa-connect "Could not create $INFO_LAST, aborting" ; exit 1)

if  diff -q "$INFO_TMP" "$INFO_LAST" >/dev/null;
then
  logger -s -t prusa-connect "Camera info not changed, skipping update."
else
  logger -s -t prusa-connect "Camera info changed, updating ..."
  
  if [[ -n "$ONLINE_CHECK_HOST" ]]; then
    while true; do  
      if ping -q -4 -c1 -w2 "$ONLINE_CHECK_HOST" >/dev/null; then
        logger -s -t prusa-connect "API reacable (ping)"
        break
      else
        logger -s -t prusa-connect "API not reachable (ping), waiting 60 seconds"
        sleep 60
      fi
    done
  fi

  (  
    $CURL_BIN -X PUT "${PRUSA_CONNECT_URL_INFO}" \
      -H "Accept: text/plain" \
      -H "Content-type: application/json" \
      -H "Fingerprint: ${PRUSA_CONNECT_CAMERA_FINGERPRINT}" \
      -H "Token: ${PRUSA_CONNECT_CAMERA_TOKEN}" \
      --data "@$INFO_TMP" \
      --no-progress-meter \
      --compressed \
      -w "\nInfo update status: %{http_code}\n" \
      ${CURL_EXTRA_PARAMS} \
      && cat "$INFO_TMP" > "$INFO_LAST" 
   ) | logger -t prusa-connect 
fi
