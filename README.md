# DisasterAR

Indoor evacuation for iPhone that works with no internet. Scan a printed QR code on the wall and AR arrows lead you to the nearest safe exit. If someone reports a fire on the way, every nearby phone routes around it.

No Wi-Fi network, no mobile data, no beacons and no server.

![Two maps of the sample building. From Room 204 the way out is the north exit. After a fire is reported there, the route changes to the west exit.](docs/reroute.svg)

*The sample building, drawn from `venue.json` with the app's own rule: `python3 draw_map.py`.*

## How it works

| Part | How | Runs on |
|---|---|---|
| Finding where you are | Scans a QR code (Vision), then tracks movement (ARKit) | The phone |
| Finding the way out | A\* over a map of the building, skipping blocked points | The phone |
| Showing the way | AR arrows (RealityKit) and spoken directions for smoke (AVSpeechSynthesizer) | The phone |
| Sharing a hazard | Phone to phone over Bluetooth and peer-to-peer Wi-Fi (MultipeerConnectivity) | Nearby phones |
| The building map | `venue.json`, inside the app | The phone |

When someone marks a point as unsafe, that point is removed from the map, the route is worked out again, and the report goes out to nearby phones.

## Run it

You need a Mac with Xcode 15 or newer and a real iPhone on iOS 16 or later. ARKit doesn't run in the Simulator.

```bash
brew install xcodegen
git clone https://github.com/Swastikkkkk/disasterevac.git
cd disasterevac
xcodegen
open DisasterAR.xcodeproj
```

In Xcode, set your team and a bundle ID of your own under **Signing & Capabilities**, pick your iPhone and press **Run**.

## Try the demo

1. Make a QR code for every point on the sample map:
   ```bash
   pip install "qrcode[pil]"
   python3 make_qrs.py      # writes qr_codes/*.png
   ```
   Print them and put them up at the positions in `venue.json`, which are in metres.
2. Scan the `L1_ENTRANCE` code. Arrows point to the nearest safe exit.
3. Tap **Report Hazard** and mark `L1_EXIT_N`, the north exit. The route changes to the west exit.
4. Walk on and scan the next code. Your position is corrected each time you scan.

## Map your own building

Edit [`venue.json`](DisasterAR/Resources/venue.json). Add a `waypoint` for each junction, room and exit with its position in metres, then join them with `edges`. Mark exits with `"kind": "exit"`. Print a code for each waypoint. The code doesn't need to change.

## Limits

- ARKit drifts by about 1 m for every 10 to 15 m walked. Scanning a code corrects it.
- The app assumes you face the code straight on when you scan it, so a scan from the side turns the arrows.
- The sample map is one floor with 10 points.

## Layout

```
DisasterAR/
  Models/        waypoints, building map, hazards
  Navigation/    A* that avoids hazards
  AR/            ARKit session, QR scanning, arrows, voice
  Mesh/          hazard reports between phones
  Resources/     venue.json, the building map
make_qrs.py      prints a QR code for every waypoint
draw_map.py      draws the picture above from venue.json
project.yml      XcodeGen project
```
