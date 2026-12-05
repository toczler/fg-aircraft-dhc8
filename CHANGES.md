# Changes compared to the FGAddon DHC-8

Base: DHC-8 from the FGAddon development branch (trunk), downloaded on 2026-10-16 (first commit of this repository, unmodified).
To see every change in detail: `git diff <first commit> HEAD`.

Tested in FlightGear 2024.1.7 and FlightGear next (2024.2 development builds) unless noted otherwise.

## Flight model and engines

### PW123D fuel consumption (-200/-300) – `Engines/PW123D.xml`
- The table `CombustionEfficiency_N1` was commented out. JSBSim then uses a default efficiency (about 0.31 in cruise), which roughly tripled the fuel flow (about 1150 lb/h per engine). At the same time `psfc` was too low (0.23).
- Table restored (efficiency ≈ 1.0 in normal operation), `psfc` 0.23 → 0.45 lb/h/hp.
- Result: about 440 lb/h per engine in cruise (FL170, 246 KTAS). Test flight Keflavík → Aberdeen, 727 nm with 2670 lb of fuel.

### Propeller 14SF-23, power table at 0° blade angle (-100/-200/-300) – `Engines/14SF23.xml`
- The 0° column of `C_POWER` was positive and rose with the advance ratio J, so between 0° and 15° the propeller absorbed less power the coarser the blade. The governor became unstable: on a 3° approach (flaps 35, 89 kt) thrust jumped between +120 lb and 4300 lb and the power levers oscillated.
- Only the 0° column from J 0.2 changed: `C_P(0°) = min(0.3 · C_T(0°) · J, C_P(15°))`, a windmilling state as in measured data (NACA Report 640, cf. `c172p/Engines/prop_75in_2f_NACA_15-30deg.xml`). `C_THRUST` and all other columns unchanged.
- Result: thrust changes smoothly with the levers. Take-off, climb, cruise and fuel flow unchanged.

### Q400: idle power and propeller – `Engines/PW150A.xml`, `Engines/R408.xml`
- `R408.xml`, `C_POWER`: same problem as above in the −5° column (thrust jumps of 1400–1700 lb at 108–115 kt). New support column at 16° (minimum blade angle, EASA TCDS flight fine 16.0°/16.5°), interpolated from the existing 17° and 28° columns.
- `R408.xml`, `C_THRUST`: with `ct_factor` 1.5 the propeller produced up to 1.6 times more thrust power than shaft power (climb rate up to 6344 ft/min). 36 of 105 points (blade angle ≥ 16°, C_T > 0) lowered to 90 % of the momentum-theory limit. Reverse columns unchanged.
- `PW150A.xml`, `EnginePowerRPM_N1`: flight idle (N1 24.6 %) gave 11 % torque. New support point with 5 % torque (AAIB Bulletin 9/2006, G-JEDW: "about 5 % torque" at flight idle).
- Result (standalone JSBSim): flight idle 5.0 % torque; flaps 15, 120 kt, 3° approach 16.3 % (AAIB: 16–18 %); idle glide angle with flaps 35 now steep-approach capable; climb rate 4373 ft/min.

### Q400: propeller speed and feathering from the condition lever – `Nasal/400/fadec.nas`
- MAX 1020 / 900 / MIN 850 only changed the FADEC power level, never the propeller speed (always 850 rpm, 1020 rpm only after using EMERG power, then for the rest of the flight). Feather from START&FEATHER stayed set at 900 and 1020.
- Now 1020 / 900 / 850 rpm follow the condition lever and feather is released. EMERG unchanged.

### Q400: RATING detent switched to emergency power – `Nasal/400/fadec.nas`, `Systems/FDM/fadec.xml`
- FlightGear stores the power lever as a 32-bit float; 0.8 becomes 0.800000011920929, which is greater than 0.8. A lever exactly in the RATING detent was treated as EMERG and the condition lever was ignored.
- Threshold 0.805 instead of 0.8 in both files.

### Q400: drag of flaps 35 – `Systems/FDM/dhc-8-400-aerodynamics.xml`
- Flap drag was linear. Flaps 15 matched (16 % torque on a 3° approach), flaps 35 needed only 19 %; Q400 pilots quote about 23–28 %.
- Table over flap angle: unchanged up to 15°, 0.10 instead of 0.0665 at 35°. Result: 23–27 % torque on a 3° approach with flaps 35.

### -200 cargo limit – `dhc-8-200-set.xml`
- Maximum of the weight station "Cargo" 4710 lb (marked `TODO check`) → 2000 lb (EASA TCDS IM.A.191 Issue 16, Series 200: rear baggage compartment max. 907 kg). With 4710 lb in the back the aircraft tipped onto its tail with little fuel.

## Autopilot and navigation

### Heading mode at low speed – `Nasal/it-autoflight.nas`
- The heading gain was not reduced below 140 kt. At 88 kt with flaps the autopilot oscillated in HDG mode (±65 m, up to 24° bank). The gain is now reduced in proportion to airspeed below 140 kt.

### FMS Universal UNS-1 (-100/-200/-300) – `Models/Cockpit/Instruments/FMS/`
- Before, the FMS only showed a DATA menu; only ON/OFF, PREV and NEXT were clickable.
- `FMS.ac`: combined button objects split into single keys (geometry and texture unchanged). `FMS.xml`: one pick animation per key (63 keys).
- `FMS.nas` rewritten: 24 × 11 character display, pages INIT, NAV 1/2 and 2/2 (FR/TO/NX, course, distance, ETE, ETA, XTK, GS, wind, BRG, TKE), DTO (by number or identifier), FPL (enter, insert, delete waypoints), waypoint confirmation (ACCEPT/RETURN, PREV/NEXT for several matches), FPL MENU (DELETE FPL), DATA menu, MESSAGE, ON/OFF DIM menu.
- The computing core is FlightGear's route manager: the FMS shows and edits its active flight plan (activation can be switched off with `/instrumentation/FMS/config/activate-route-manager`).
- Control without a mouse: `/instrumentation/FMS/inputs/key` (key name) and `inputs/text` (string); screen text in `/instrumentation/FMS/screen/line[0..10]`.
- The FMS was moved 1 cm forward (`front-pedestal-123.xml`); it overlapped the upper key row of the EFIS control panel.
- Not implemented: VNAV (its use is not approved in the -200/-300), SID/STAR, second FMS. TUNE is left out on purpose: the -100/-200/-300 radios are tuned on their own Collins control heads, and FMS radio tuning is not documented for these models (UNS-1 remote tuning needs dedicated radio tuning hardware; in the Q400 the FMS tunes the radios through the ARCDU).

### FMS fuel, performance and waypoint lists (-100/-200/-300) – `FMS.nas`
- FUEL 1/5 – 5/5: weights (BASIC WT from empty weight and crew, passengers, cargo, ZFW, GROSS WT; preset from the model at power-up, editable), reserves (alternate, hold, extra or total), fuel on board, take-off time and elapsed time, ETE/ETA to the destination (UTC and local), fuel and endurance now and over the destination, range, required fuel and excess, gross weight over the destination, specific range (ground and air NM/LB), TAS and wind component, fuel flow and fuel used per engine with manual entry.
- As in the real unit, fuel on board is the initial quantity minus the summed-up fuel flow; it is not linked to the tank gauges. A fuel flow sensor without signal for more than four minutes in flight shows FAIL and the message FUEL FLOW FAIL until the crew enters a value or resets it.
- PERF 1/1: summary (GS, wind, ESAD, temperature, distance, ETE/ETA, weights, fuel, endurance, range now and over the destination).
- LIST from FPL or DTO: airports, VORs, NDBs and waypoints around the present position, and the flight plan, selected by number.
- Values for scripts: `/instrumentation/FMS/fuel/*` (onboard-lbs, flow-pph, used-lbs[n], gross-weight-lbs, overhead-lbs, endurance-min, range-nm, reserves-lbs, destination-distance-nm, flow-fail[n]).
- Inserting a waypoint at the TO waypoint keeps the TO waypoint (the active leg does not change).

### LNAV: the autopilot flies the FMS flight plan (-100/-200/-300)
- Select AUX on the autopilot panel (source FMS), then NAV → LNAV. Before, LNAV only flew the bearing to the waypoint, never the leg.
- The FMS outputs a desired track five times per second (`/instrumentation/FMS/steer/*`): leg course, plus 30° per NM of cross-track error back to the leg (max. 45°); after Direct-To the leg starts where the turn is complete. While the FMS navigates, only the FMS sequences waypoints, with turn anticipation.
- `Systems/it-autoflight.xml`, `Nasal/it-autoflight.nas`, `Nasal/autoflight-helpers.nas`: use the FMS track in LNAV; changing the navigation source V/L ↔ AUX cancels LNAV or VOR/LOC as in the real aircraft. Without an FMS flight plan the autopilot behaves exactly as before; the Q400 is unchanged.
- `EHSI.nas`: source AUX shows RNV1 (blue), course pointer and deviation bar of the FMS leg (3.75 NM per dot), distance to the waypoint, and the WPT alert 15 s before sequencing. Before, the EHSI wrote "Not yet implemented" to the log ten times per second.
- Test flight Erfurt → Leipzig: sequencing 0.7–0.9 NM before the waypoints, cross-track error 0.04 NM.

### EHSI heading bug – `Models/Cockpit/Instruments/EHSI/EHSI.svg`
- The heading bug rotated around a point below the compass rose centre (rotation centre twice as far as needed, the rose is in a group scaled by 0.5). It was only correct when heading = selected heading. Fixed (`inkscape:transform-center-y` −364.29 → −182.12). Also present in the FGAddon original.

## Systems and errors

- **EADI** (`EADI.xml`): load error "Unknown condition comparison left child: use" in FlightGear 2024.1 – `<use alias=…>` → `<property alias=…>`.
- **ID-802** (`id-802.nas`): Nasal error ten times per second in IAS mode – the property is `/it-autoflight/input/kts`, not `ias`.
- **Master warning/caution (-100/-200/-300)**: `Nasal/cautionlights.nas` was only loaded by the Q400, so MASTER WARNING and CAUTION stayed dark (e.g. engine failure). Now also loaded by `dhc-8-123-common.xml`. The `*.lit` faces of the master buttons lie behind the buttons; the buttons themselves now light up.
- **Q400 loading errors** (`dhc-8-400-set.xml`): path to `cautionlights.nas` corrected; modules `procedures`, `displaypages`, `cdu` removed because their files are missing (also in the official 2024 package). The Q400 FMS stays without function.
- **CRT display shader** (`Models/Effects/interior/display-crt.vert`, new): fixes the error "fragment shader varying VNormal not written by vertex shader".

## Weather radar Primus 660 (-100/-200/-300)

- Before, the radar screen was a black part without function. New canvas display (`primus660.nas`): 120° sector, range arcs, sweep, WX/STBY, range by height above ground, tilt. The display face sat 5 mm behind the bezel facing backwards (`primus660.ac`) – moved and turned.
- Echoes (`wx_echo.nas`), generated from FlightGear's weather (METAR text, cloud layers, rain intensity) and fixed to the terrain:
  - stratiform rain (RA/DZ/SN with broken/overcast clouds): large connected areas, mostly light – real stratiform rain covers tens to hundreds of km;
  - showers (SH): single cells, core a few nm with a light rim;
  - thunderstorms (TS, CB or a very thick layer): small hard cores with a wide light rim, light rain in between;
  - fair weather and few/scattered clouds without precipitation: no echo.
- Colours by rain rate as on the Primus 660: green 1–4 mm/h, yellow 4–12, red 12–50, magenta above 50 (Primus 660 pilot's guide). Light/moderate/heavy (`-`, none, `+` in the METAR) sets the peak rate.
- Antenna tilt is taken into account. FlightGear's cloud layers are only 750–1000 ft thick, so the top of the precipitation is at least 12 000 ft (stratiform), 15 000 ft (showers) or 35 000 ft (thunderstorms) – otherwise the radar was empty when flying above a rain layer.
- The first version drew only small cells of 2–5 nm, even for widespread rain, and showed red already for moderate rain. Tested in flight (Erfurt – Leipzig at 6000 ft): thunderstorm METAR in 2024.1, rain METAR in next; the cells stay fixed to the ground.

## Cockpit

### Crew
- Captain and first officer in the cockpit (`Models/Human/`, figures from FGData `Aircraft/Generic/Human`, seated poses from the c172p). The captain is hidden in the captain's view, the first officer in the copilot's view. All figures off: `/sim/model/crew/hide = true`.
- Positions and poses adjusted so that both sit on the cushion. The captain holds the yoke; the first officer sits with hands resting and knees bent.

### Rudder pedals with toe brakes (-100/-200/-300) – `Models/Cockpit/Pedals/`
- The original model has no pedals. New floor-pivoted pedals for both pilots, built by a script (`pedals.ac`); they move with the rudder (±12°) and the toe brakes tilt the pads with the left and right brake. Generic layout: the exact Dash 8 pedal shape is not documented (no detail photos). The Q400 has no pedals yet.

### New crew seats
- `Models/Cockpit/Seats/` (new): Ipeco-type seats built in Blender – floor rails, column with bellows, shaped cushions with sheepskin, headrest on chrome rods, armrests, 5-point harness; 8 tileable textures. The loose harness is only shown when no crew figure sits on the seat.
- The old seat object stays in `cockpit.ac` and is hidden; `/sim/model/dhc8/old-seats = true` shows it again for comparison.

### Autostart closes the doors – `dhc-8-common.xml`
- Menu Autostart ran the start-up checklist but left the doors open and the FMS off. It now closes all doors (including the forward airstair door, which is wired inversely) and switches the FMS on.

### Darker and matte yokes
- `yoke.png` darker, material less glossy (looked like chrome in next), grain effect removed (gave a green tint in 2024.1).

### Checklist on the yoke chart holder
- The plate on each control wheel is the chart holder (the DHC-8-100/200/300 MMEL lists two "control wheel chart holders"). It was plain white and now carries a clipped checklist card with the aircraft's own normal checklist (`Checklists/checklists-123.xml`: pre start-up, engine start), drawn into `yoke.png`.

### Panel colour (-100/-200/-300)
- Photos of real -100/-200/-300 show a panel of matte painted metal in dark blue-grey; in the model it was light grey. Panel textures shifted to dark blue-grey (shading, screws, labels, scales unchanged). The Q400 shares these files and stays unchanged: dark copies `cockpit-123.png`, `glareshield-123.png` are selected via `/sim/dhc8-panel/*` from `dhc-8-123-common.xml`.

### HD textures
- Many cockpit textures upscaled with Real-ESRGAN (model RealESRGAN_x4plus_anime_6B, BSD-3-Clause), mostly 2048² → 4096²: overhead panel and its labels, cockpit atlas, side panels, circuit breaker panels, centre and rear pedestal, engine instruments, ASI, altimeter, VSI, RMI, flaps indicator, standby horizon, PFCS, M811 clock, annunciator panel, audio panels, Collins radios, FMS, weather radar, hydraulics panel, ID-802, glareshield, autopilot panel. Existing labels were sharpened, nothing was redrawn; alpha channels were scaled separately and checked pixel by pixel.
- Crew seat fabric/fur (old seat `seat.png`) and the plastic grain of the yokes were created with the help of an AI image generator and then upscaled.
- New matte lining for walls and ceiling (`cockpit_verkleidung`, effect `verkleidung-matt.eff`, textures made with TextureCraft) and a matte panel material (`tafel-matt.eff`).
- Seat sides: 14 faces whose texture coordinates pointed to a thin line of the atlas (up to 55× stretched) remapped to a fabric patch.

## FlightGear next

- **Livery** (`Models/DH8B.xml`): FlightGear next no longer knows the `material` animation, the aircraft was white. An additional `pbr` animation sets the livery texture; 2024.1 skips it.
- **Night lighting and light layers**: in next the old shaders have no emission and `*.lit` layers without an effect were drawn as white areas. New effects `lit-panel.eff` and `lit-opaque.eff` with an extra technique from next; 2024.1 ignores the technique but needs the shader files, so copies from FGData next are included in `Shaders/HDR/`. 43 model XML files got the matching effect, emissive textures (`*-leucht.png`, `*-leucht-opak.png`) and a `pbr` animation; conditional warning lights as well.
- **Screens**: canvases are also placed in the emissive texture; `display-crt.eff` has an extra PBR technique.
- **Screen brightness by day**: the screens glow by sun angle because next's automatic exposure darkens the cockpit a lot by day. Full brightness was only reached above about 39° sun elevation, so in winter (16° at noon in December) EHSI, radar and FMS were hard to read. Now full brightness (2.5) from about 13° sun elevation, night unchanged (10 files: EADI, EHSI, FMS, ID-802, IESI, M811, Primus 660, VSI, engine instruments, Q400 pedestal).
- **Grey-scale textures** converted to RGB(A) (next showed them red/green), altimeter glass via a texture instead of material transparency, JPEG textures also as PNG.
- 2024.1 checked by day and night after every change: unchanged.

## Liveries

- Four fictional "Air Toczler" liveries for the -200: D-BTOC (purple), D-BTOR (red/white), D-BTOX (red) and D-BTOC "YouTube". Generated with a script.

### Low fuel master caution – `Nasal/cautionlights.nas`
- The check of the tank quantities (`consumables/fuel/tank[n]/level-kg` below 60 kg) used listeners, which cannot be added to these tied properties ("Cannot add listener to tied property"), so MASTER CAUTION never came on for low fuel. Now checked once per second by a timer.

## Known, not changed

- After FUEL OFF the model resets `propeller-feather`; the propeller windmills.
- Warning "Error in mk-viii config logic" (GPWS): harmless.
- The forward passenger door with stairs is wired inversely (`passengerF/position-norm`: 1 = closed).
- Q400 FMS without function (files missing upstream).
- FlightGear 2024.1 logs "technique scheme hdr-forward/hdr-geometry is undefined" for the extra FlightGear next techniques. Harmless: 2024.1 skips them.
