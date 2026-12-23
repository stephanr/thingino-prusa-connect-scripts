#!/bin/sh

SCRIPT_NAME=$(realpath $0)
SCRIPT_DIR=$(dirname $SCRIPT_NAME)

$SCRIPT_DIR/prusa-connect-camera.sh &
