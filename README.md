# DisasterAR: offline AR evacuation guide

Infrastructure-free indoor evacuation navigation for iPhone. **Works 100% offline** —
no WiFi, no cell data, no beacons, no cloud. Uses **printed QR codes** as position anchors,
**ARKit** for tracking, on-device **A\*** for routing, and **dynamic hazard-aware re-routing**
so it steers you *around* fire/collapse to the nearest **safe** exit.

## Why it works with no network
| Feature | Tech | Needs network? |
|---|---|---|
| Camera position tracking | ARKit world tracking (visual-inertial) | No, on-device |
| Knowing exactly where you are | QR scan (Vision framework) | No, on-device |
| Shortest safe route | A\* over bundled graph | No, on-device |
| AR arrows | RealityKit | No, on-device |
| Voice guidance (for smoke) | AVSpeechSynthesizer | No, on-device |
| Venue map | bundled `venue.json` (<5 MB) | No shipped in app |

The only novelty vs. the stadium concept: hazards block nodes, and A\* **re-routes live**
(`HazardStore` → Combine → `recomputeRoute`). Mark "fire here" and the arrows change.

## How to run (on a Mac — can't build on Windows)
You develop on Windows and push to GitHub; build/run happens on macOS + Xcode.

1. On the Mac: `git clone <your-repo>`
2. Open **Xcode 15+**. `File ▸ New ▸ Project ▸ iOS App` named **DisasterAR**
   (SwiftUI lifecycle, Swift). *Or* use XcodeGen (see below) to skip manual setup.
3. Delete the template `ContentView.swift`/`App.swift`, then **drag the `DisasterAR/` source
   folder** into the project navigator → check *"Copy items if needed"* and your app target.
4. Make sure `Resources/venue.json` is in **Target ▸ Build Phases ▸ Copy Bundle Resources**.
5. In the target's **Info** tab, confirm `NSCameraUsageDescription` exists (see `Info.plist`).
6. **Plug in a real iPhone** (ARKit does NOT work in the Simulator — needs a real camera).
   Select it as the run destination, set your Team under *Signing & Capabilities*, press ▶.

### Optional: generate the Xcode project automatically
Install [XcodeGen](https://github.com/yonwoo9/XcodeGen) and run `xcodegen` in this folder
(uses `project.yml`). Then open `DisasterAR.xcodeproj`.

## Try the demo
1. Generate QR codes for each waypoint. Each QR's text is the node's JSON, e.g.:
   ```json
   {"id":"L1_ENTRANCE","x":0.0,"y":0.0,"level":1,"heading":0}
   ```
   Easiest: run the included generator to make PNGs for **all** waypoints at once:
   ```bash
   pip install "qrcode[pil]"
   python3 make_qrs.py      # writes ./qr_codes/*.png
   ```
   (Or any free QR generator / offline `qrencode -o entrance.png '<json>'`.)
   Stick them on walls at roughly the grid spacing in `venue.json` (meters).
2. Run app → point at the `L1_ENTRANCE` QR → it says *"Located… re-anchored"* and green
   arrows appear pointing toward the nearest safe exit.
3. Tap **Report Hazard** → mark `L1_EXIT_N` (North Exit) as on fire → watch the route
   instantly re-compute toward the **West Exit** instead. That's the pitch moment.
4. Walk to the next QR, scan it → position re-anchors (drift correction).

## Files
- `Models/` — `Waypoint`, `Edge`, `VenueGraph`, `HazardStore`
- `Navigation/Pathfinder.swift` — hazard-aware A\* with a binary-heap priority queue
- `AR/ARNavigationController.swift` — ARKit session + Vision QR scan + arrow rendering
- `AR/AudioGuide.swift` — offline voice guidance
- `Resources/venue.json` — the bundled venue map (edit this for your building)

## Mapping your own building
Edit `venue.json`: add a `waypoint` per junction/room/exit with real meter coordinates from
a floor plan, connect them with `edges` (walkable distances). Mark exits with `"kind":"exit"`.
Print a QR per waypoint. Done — no code changes needed.

## Known demo limitations (be honest in the pitch)
- ARKit odometry drifts ~1m per 10–15m; QR re-scans at junctions correct it.
- Heading alignment assumes the user faces the QR's `heading` at scan time. `.gravityAndHeading`
  world alignment + compass improves this; a fuller version detects the QR's on-screen pose
  to set an exact origin transform.
- Simulator won't work — needs a physical ARKit device.
