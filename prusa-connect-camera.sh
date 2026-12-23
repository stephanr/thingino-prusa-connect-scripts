#!/bin/sh
SCRIPT_NAME=$(realpath $0)
SCRIPT_DIR=$(dirname $SCRIPT_NAME)
SCRIPT_BNAME=$(basename $SCRIPT_NAME .sh)

INFO_USER_AGENT=ThinginoScripts/2.0
INFO_TMP=/tmp/prusa-connect-camera-current.json
INFO_LAST=/tmp/prusa-connect-camera-last.json
INFO_PIDFILE="/run/lock/${SCRIPT_BNAME}.pid"
INFO_IMAGE_NAME=/tmp/prusa-connect-camera

. $SCRIPT_DIR/.env

test -n "$PRUSA_CONNECT_CAMERA_FINGERPRINT" || echo "WARNING \$PRUSA_CONNECT_CAMERA_FINGERPRINT not set, exiting."
test -n "$PRUSA_CONNECT_CAMERA_FINGERPRINT" || exit 5
test -n "$PRUSA_CONNECT_CAMERA_TOKEN" || echo "WARNING \$PRUSA_CONNECT_CAMERA_TOKEN not set, exiting."
test -n "$PRUSA_CONNECT_CAMERA_TOKEN" || exit 5

#
# Lock pidfile or exit
#
exec 9>>"$INFO_PIDFILE" || exit 1
if ! flock -n 9; then
    echo "Aborted: ${SCRIPT_BNAME} already running at pid $(cat ${INFO_PIDFILE})" >&2
    exit 0
fi
echo "$$" > "$INFO_PIDFILE"

#
# ONKLINE CHECK
#

trap "logger -s -t prusa-connect SIGINT received, exiting...; exit 0" INT

# WAIT TO BE ONLINE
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

#
# UPDATE INFO
#

info_config_name=$(hostname -s)
info_sensor_width=$(sensor width 2>/dev/null)
info_sensor_height=$(sensor height 2>/dev/null)
#info_sensor_name=$(sensor name 2>/dev/null)
info_build_id=$( grep "^BUILD_ID=" /etc/os-release | cut -d '=' -f 2- | tr -d '"' | cut -d',' -f 1 | cut -b1-16 )
info_image_id=$( grep "^IMAGE_ID=" /etc/os-release | cut -d '=' -f 2- | tr -d '"' | cut -b1-32 )
info_manufacturer_id=$( grep "^ID=" /etc/os-release | cut -d'=' -f 2 | tr -d '"' )
info_wifi_ssid=$(wlan info | grep "ssid=" | cut -d'=' -f 2-)
info_ipv4=$(sh -c ". /etc/profile >/dev/null; echo \$ip4")
info_mac=$(sh -c ". /etc/profile >/dev/null; echo \$mac")
info_name=$( grep "^NAME=" /etc/os-release | cut -d'=' -f 2 | tr -d '"' )

echo "{
  \"config\": {
    \"name\": \"${info_config_name}\",
    \"resolution\": {
      \"width\": ${info_sensor_width:-0},
      \"height\": ${info_sensor_height:-0}
    },
    \"network_info\": {
      \"wifi_mac\": \"${info_mac:-00:00:00:00:00:00}\",
      \"wifi_ipv4\": \"${info_ipv4:-0.0.0.0}\",
      \"wifi_ssid\": \"${info_wifi_ssid:-UNKNOWN}\"
    }
  },
  \"features\": [\"snapshot\"],
  \"device\": {
    \"type\": \"ESP32\",
    \"model\": \"${info_name:-unknown}-webcam\",
    \"firmware_version\": \"${info_build_id:-unknown}\",
    \"hardware_version\": \"${info_image_id:-unknown}\",
    \"manufacturer\": \"${info_manufacturer_id}\"
  }
}" >$INFO_TMP

touch $INFO_LAST || (logger -s -t prusa-connect "Could not create $INFO_LAST, aborting" ; exit 1)

if  diff -q "$INFO_TMP" "$INFO_LAST" >/dev/null;
then
  logger -s -t prusa-connect "Camera info not changed, skipping update."
else
  logger -s -t prusa-connect "Camera info changed, updating ..."
  (  
    $CURL_BIN -X PUT "${PRUSA_CONNECT_URL_INFO}" \
      -H "Content-type: application/json" \
      -H "Fingerprint: ${PRUSA_CONNECT_CAMERA_FINGERPRINT}" \
      -H "Token: ${PRUSA_CONNECT_CAMERA_TOKEN}" \
      -H "User-Agent: ${INFO_USER_AGENT}" \
      --data "@$INFO_TMP" \
      --no-progress-meter \
      --limit-rate ${MAX_UPLOAD_SPEED:-256k} \
      -w "\nInfo update status: %{http_code}\n" \
      ${CURL_EXTRA_PARAMS} \
      && cat "$INFO_TMP" > "$INFO_LAST" 
   ) | logger -t prusa-connect 
fi

#
# CAMERA LOOP
#

logger -s -t prusa-connect "Starting camera loop..."
while true; do
  rm -f $INFO_IMAGE_NAME.jpg

  test -x /bin/prudyntctl && /bin/prudyntctl snapshot -c 0 > $INFO_IMAGE_NAME.jpg
  test -x /bin/raptorctl && /bin/raptorctl rvd save jpeg $INFO_IMAGE_NAME.jpg 0 >/dev/null

  image_size=$(stat -c %s $INFO_IMAGE_NAME.jpg)

  $CURL_BIN -X PUT "${PRUSA_CONNECT_URL}" \
    -H "Accept: text/plain" \
    -H "Content-type: image/jpg" \
    -H "Fingerprint: ${PRUSA_CONNECT_CAMERA_FINGERPRINT}" \
    -H "Token: ${PRUSA_CONNECT_CAMERA_TOKEN}" \
    -H "Content-length: ${image_size}" \
    -H "User-Agent: ${INFO_USER_AGENT}" \
    --data-binary "@$INFO_IMAGE_NAME.jpg" \
    --no-progress-meter \
    --limit-rate ${MAX_UPLOAD_SPEED:-256k} \
    --output $INFO_IMAGE_NAME.response \
    -w "Snapshot upload status: %{http_code}\n" \
    ${CURL_EXTRA_PARAMS} | logger -t prusa-connect

  sleep "${SLEEP:-60}"

done
# End of Script