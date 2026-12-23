# thingino-prusa-connect-scripts

Simple scripts that will upload camera attributes and regular camera snapshots to prusa connect / Prusa Camera Service

## License

MIT License

## Installation

  1. Copy scripts `prusa-connect-camera.sh` and `run.sh` to sdcard 
  2. Copy and rename `.env.template` as `.env` to sdcard
  3. Open Prusa Connect
     - Select Printer
     - Add camera by clicking `Add new web camera` an note the displayes `Token`
  4. Generate an (unique) identifier
     - Use web service like https://uuidgen.org/v/4
     - Or create with console tools like `uuidgen`
  5. Edit `.env`
     - Enter camera Token (from step 3) to `PRUSA_CONNECT_CAMERA_TOKEN=`
     - Enter identifier to `PRUSA_CONNECT_CAMERA_FINGERPRINT=` 
  6. Insert sdcard into webcam
  7. Reboot

## Troubleshooting

If uploaded images contain artifacts, tearing, or other issues, it might help to reduce the upload speed by setting `MAX_UPLOAD_SPEED=64k` in `.env`

## Status

It is working with Thingino Firmware build 2026/12 stable`ciao` (with `prudynt`) as well as the master branch (with `raptor`).
This was tested on the LSC 3215672 camera (https://thingino.com/cameras/33).