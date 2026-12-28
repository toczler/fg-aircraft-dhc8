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
- **Q400 loading errors** (`dhc-8-400-set.xml`): path to `cautionlights.nas` corrected; modules `procedures`, `displaypages`, `cdu` removed because their files are missing (also in the official 2024 package). The Q400 FMS works since 2026-12-26, see below.
- **CRT display shader** (`Models/Effects/interior/display-crt.vert`, new): fixes the error "fragment shader varying VNormal not written by vertex shader".

## Speeds and taxiing

### Q400: airspeed tape and speed bugs – `EIS/canvas/pfd/PFD.nas`, `Systems/pfd.xml`
- The airspeed tape moved with the wrong scale and showed about twice the airspeed of the digital readout (scale 6.33 instead of 2.90 px per knot; the scale of the tape group was not included).
- Setting a speed bug stopped the PFD code (undefined variables), and bug 2 used the wrong property node. Both bugs work now.
- The speed trend arrows were drawn in the SVG but not connected; the predicted airspeed was not computed, so the HUD always showed a full downward arrow. Look-ahead 10 s (assumption, the real value is not known). No arrow within 1 kt of the predicted speed.
- `IAS FAIL`: when the airspeed indicator fails, the tape is replaced by an open white rectangle with a red IAS FAIL.

### Q400: V-speeds – menu *V-Speeds*, `Nasal/400/vspeeds.nas`
- V1, VR, V2, VFRI, VCLIMB and VREF for the current weight and flaps, from a Q400 takeoff and landing data card of 12 Dec 2012 (values from the AFM, no icing). One button puts them on the PFD: marks 1, R, 2 beside the tape, VFRI as solid and VCLIMB as open bug. The style of the 1/R/2 marks is our own.
- Callouts "V1, rotate" and "V2" as text, spoken if FlightGear's voices are switched on.
- Scripts: set `/instrumentation/vspeeds/request` to `takeoff`, `landing-15`, `landing-35` or `clear`.
- Not for the -100/-200/-300: no reliable table found.

### Taxi window (all variants) – menu *Taxi Info*
- Ground speed, heading, nose wheel angle, brakes, parking brake and pushback state in one small window.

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
- Fictional "Air Toczler" livery for the Q400: D-ATOC (purple, same colours as D-BTOC), `Models/Liveries/dhc-8-400-jsb/toc.png`. Painted by a script on the plain Q400 texture; the areas of the existing Bombardier and Wideroe liveries were used only as shapes, none of their artwork is kept. Font: DejaVu Sans.

### Low fuel master caution – `Nasal/cautionlights.nas`
- The check of the tank quantities (`consumables/fuel/tank[n]/level-kg` below 60 kg) used listeners, which cannot be added to these tied properties ("Cannot add listener to tied property"), so MASTER CAUTION never came on for low fuel. Now checked once per second by a timer.

## Known, not changed

- Warning "Error in mk-viii config logic" (GPWS): harmless.
- The forward passenger door with stairs is wired inversely (`passengerF/position-norm`: 1 = closed).
- FlightGear 2024.1 logs "technique scheme hdr-forward/hdr-geometry is undefined" for the extra FlightGear next techniques. Harmless: 2024.1 skips them.

## Pushback truck (2026-12-26, tested in FlightGear 2024.1 only)

- **"Two trucks" in turns** – `Systems/autopush-config.xml`, `Models/DH8B.xml`, `DH8C.xml`, `DH8D.xml`: truck and nose wheel used `/gear/gear[0]/steering-norm`. FlightGear resets that value to the pedal position in every frame; in frames without an FDM step (more than 120 fps) the truck jumped to straight ahead. Both now use `fdm/jsbsim/fcs/steer-pos-norm`.
- **-300 did not move at all** – `dhc-8-300-jsb.xml`: the external force was called `pushback`, but `tractor` is driven. Renamed. `max_steer` 70 → 120 like the other variants, because the common steering code divides by 120 (full pedal gave only 41° instead of 70°).
- **Truck model**: split into towbar, body and wheels (geometry unchanged). The truck is hinged at the towbar and bends into the turn, the wheels roll and the axle at the cab steers (assumption). It swings only while rolling, also the nose wheel (10° per metre).
- **Smooth start and stop**: 2 km/h per second (`speed-rate`) instead of full force.
- The steering command is centred when the truck is connected or disconnected; before, the nose wheel stayed turned.
- **Automatic push ends on the drawn course** – `Nasal/Autopush/driver.nas`, `route.nas`: it used to stop about 10–15 m early and 9–13° short after a corner. On the last leg it now follows the line through the last point and brakes for the point itself (test after a 60° corner: heading within 0.2°, 0.5 m (-400) and 2 m (-200) from the point).
- Speed and steering commands are reset when the truck is disconnected.

## Rudder pedals (2026-12-26)

- **Q400**: the pedals of the -100/-200/-300 are now fitted here as well (`cockpit-400.xml`); it had none.
- `Models/Cockpit/Pedals/`: each pair is now centred on its control column (0.50 m from the aircraft centre line instead of 0.46 m).

## Q400: working FMS (2026-12-26, tested in FlightGear 2024.1 only)

- `dhc-8-400-set.xml` loads the FMS UNS-1 of the -100/-200/-300 (`Models/Cockpit/Instruments/FMS/FMS.nas`). Both control units on the pedestal were already in the model, but dead. They show the same FMS; a second independent computer with crossfill is not built.
- NAV SOURCE knob to FMS, then NAV: LNAV flies the legs of the flight plan with the same steering and waypoint sequencing as in the other variants. Changing the source cancels LNAV or VOR/LOC (assumed to be the same as in the -200/-300).
- **PFD** (`PFD.nas`): with source FMS the course pointer, deviation bar, course, distance and waypoint name follow the FMS leg. Before, the pointer stood still and the course was true instead of magnetic. Full scale (2 dots) is 5 NM en route and 1 NM within 30 NM of the first or last waypoint (UNS-1E training document).
- **PFD distance for NAV1/NAV2** was shown in metres, now in NM; source NAV2 used an undefined variable.
- **Map** (`nd/style.nas`): the distance to the waypoint disappeared for good as soon as it was missing once. It now shows dashes. It is also rounded.
- VNAV and TUNE have no function here either.

## Smaller changes (2026-12-26)

- **Feathered after FUEL OFF** – `Nasal/common.nas`: the condition lever at FUEL OFF took the propeller out of feather again. It now stays feathered; moving the lever to MIN/MAX unfeathers it.
- **Pushback window** – `gui/dialogs/autopush.xml`: opens at the upper right edge instead of in the middle, where it covered the aircraft in the top view for drawing the route.

## Q400: fuel flow, propeller and crew (2026-12-26, tested in FlightGear 2024.1 only)
- `Engines/PW150A.xml`: the table `CombustionEfficiency_N1` was commented out as in the PW123D and `psfc` was 0.23. Table restored, `psfc` 0.433 lb/h/hp. Cruise at 15000 ft and 250 KIAS: 2223 instead of 3623 lb/h (standalone JSBSim); about 180 lb/h per engine at ground idle.
- `Engines/R408.xml`: column at 85° and rows up to J 4.0 added. The power coefficient ended at 0.96, so with the levers in the RATING detent the blades ran against the coarse stop, where the thrust table goes to zero. The new values are assumptions, no propeller map was found. Maximum cruise about 346 KTAS at 15000 ft, 360 at 20000 ft, 372 at 25000 ft.
- `Models/DH8D.xml`, `dhc-8-400-set.xml`: captain and first officer as in the -200.

## Instrument check (2026-12-26, tested in FlightGear 2024.1 only)
Every value on the screens and gauges of the -200 and the Q400 was compared with the simulation in 15 situations (cold and dark, battery, idle, unequal power, climb, turn, VOR, FMS, ILS above and below the glideslope, one engine out). The -100 and -300 share most of the changed files with the -200 and were not flown separately.

### Wrong direction or wrong engine
- PFD (Q400): the glideslope pointer was reversed. An ILS on NAV 2 stopped the PFD with a Nasal error.
- EADI (-100/-200/-300): the pitch bar of the flight director was reversed; both bars are now scaled and limited.
- ED (Q400): the right NL showed the left engine. MFD: engine 2 values and the first MFD page used the wrong index. Overhead panel: the #2 ENG OIL PRESS light depended on engine 1.
- EHSI (-100/-200/-300): the localizer bar was five times too sensitive; glideslope from the selected NAV; the VOR and waypoint bearing pointers use the right reference and appear only with a valid source.
- RMI: the compass card shows magnetic heading (was true heading).

### Wrong values
- Torque (-100/-200/-300), `Systems/instruments-123.xml`: 100 % is now 10417 lbf ft per engine (2380 shp at 1200 rpm). Take-off read up to 157 % before, **so torque readings are lower than in earlier versions**. MFD torque (Q400) uses the same scale as the ED.
- NH: the displays used the propeller speed. New property `/engines/engine[n]/nh-percent`, derived from N1 (an approximation).
- Oil pressure: tables from start to take-off power without the old factor 4.5 (approximate values). The Q400 had two different oil temperatures for needle and digits.
- PFD (Q400): `SPD DES` instead of `SPD DSC`, armed modes, radio altitude 0 with the wheels on the ground, ground strip on the altitude tape. ND: heading no longer 1° too high. Distances only with DME in range and rounded.
- MFD (Q400): AC volts, battery loads, external power, rudder, spoiler, PK BRK and STBY pressure pointers now follow the systems (some never moved).
- ID-802: "SYSTEM TEST" disappears after the test.

### Electrical system and flaps
- `Nasal/400/electrical.nas`, `Nasal/123/electrical-123.nas`: battery loads were charged to the wrong battery, the essential buses kept their last voltage without a source, and in the -200 they stayed on the battery although the generators were running. The main buses are tied, so one generator supplies both sides. The variable frequency AC buses stayed at 115 V after both engines were shut down; they now follow the generators.
- Flaps selected without hydraulic pressure now move as soon as pressure is available.

## Damage model and single landing gear legs (2026-12-27, tested in FlightGear 2024.1 only)
New: `Nasal/damage.nas`, `gui/dialogs/damage.xml` (menu *Damage and Landing Gear*), `Models/Effects/scrape/`. All state is in `/dhc-8/damage/`; the checkbox in the dialog switches the automatic damage off, *Repair all* resets everything.

### What happens above a limit
The limits come from `/limits` of each variant.

| Limit exceeded | Effect |
|---|---|
| Load factor above the limit (2.5 g) | structure overstressed, flaps jam |
| Load factor above 1.5 × the limit (3.75 g) | structural failure: ailerons and most of the elevator gone |
| More than 1.15 × Vmo for 3 s | aileron flutter, most of the aileron effect gone |
| Flaps out more than 10 kt above their limit speed for 3 s | flaps jam |
| Gear moving more than 15 kt above its limit speed for 1.5 s | one leg jams on its way |
| Touchdown above 600 ft/min | message: inspection needed |
| Touchdown above 900 ft/min | the leg that hits the ground first folds |
| Propeller touches the ground | that engine stops |
| Airframe scrapes along the ground above 12 kt | sparks and dust at the nose, belly, engines or wing tips |

The factor 1.5 between limit and ultimate load is the usual certification value. The other margins, the times and the 600/900 ft/min are assumptions, no Dash 8 data was found.

### Landing gear legs move on their own – `Systems/FDM/dhc-8-123-fcs.xml`, `dhc-8-400-fcs.xml`
- Until now one value moved all three legs. Each leg now has its own position, so any leg can stay up while the others extend. Drag follows the average of the three legs (`*-aerodynamics.xml`).
- `/dhc-8/damage/gear-jam-nose`, `-left`, `-right`: 1 = the leg stays where it is, 2 = it is also blocked mechanically and the alternate extension does not help. `gear-collapsed-*`: 1 = the leg has folded.
- For scripts and key bindings: set `/dhc-8/damage/command/alternate-extension` or `/dhc-8/damage/command/repair` to 1.

### Tests
- -200 and Q400: jammed left and nose legs, alternate extension, gear and flap overspeed, repair, folded left leg with a propeller strike. -200: complete circuit and landing without nose gear.
- -300: the same flight tests without the ground part. -100: loading only.

## Engine fire protection, airframe de-ice, Q400 standby battery (2026-12-28, tested in FlightGear 2024.1 only)
Sources for the behaviour: the Fire Protection, Ice & Rain Protection and Electrical chapters of the public Q400 and Dash 8-200/300 system descriptions (smartcockpit.com). Nothing was copied from them. All new textures and sounds were made for this project.

- **Fire protection** (`Nasal/fire.nas`, all variants; overhead panel `Models/Cockpit/Overhead/firepanel.ac/.xml`).
  - An engine fire triggers the master warning, a flashing ENGINE FIRE light and the fire bell (-100/-200/-300; the Q400 uses its master warning sound).
  - TEST DETECTION ENG 1/ENG 2 tests the detection loops. The LOOP selectors are clickable. CHECK FIRE DET shows a fault.
  - Pulling the fire handle closes the fuel valve (and on the Q400 also the hydraulic shut-off valve). The engine stops and its engine-driven pump drops to 0 psi.
  - The handles sit on a long metal shaft that stays in the panel when a handle is pulled.
  - Lamps OPEN/CLOSED/ARM FWD/ARM AFT. EXTG discharges the forward (right click) or aft (left click) bottle. Each bottle can be used once.
  - Damage dialog: buttons *Engine 1 fire* and *Engine 2 fire*. *Repair all* also resets the fire system and refills the bottles.
  - Properties: `/systems/fire/...` and `/controls/fire/...`.
- **Visible engine fire** (`Models/Effects/fire/`): flames at the nacelle and a rising column of black smoke. The smoke continues for a while after the fire is out.
  - 2026-12-28 (later): the flames now come from the outboard side of the nacelle, between the propeller and the wing, where the exhaust is (positions measured from the 3D models). Before, they sat below the nacelle. Shorter flames in flight.
- **Airframe de-ice** (`Nasal/antiice-airframe.nas`):
  - SLOW and FAST modes run the boot sequence through 6 groups. The manual selector inflates one group.
  - The boot lights on the overhead show the real inflation state. DE-ICE PRESS caution comes on when there is no pressure.
  - Q400 propeller de-ice: TEST cycles left then right, ON alternates below +5 °C SAT.
- **Q400 standby battery:** switch, charging from the left main bus, STBY BATT caution.
- **Simplifications:**
  - No FAULT A/B logic.
  - Discharging a bottle always puts the fire out.
  - No ice accretion model.
  - Windshield, elevator horn and valve heat switches have no effect yet.
