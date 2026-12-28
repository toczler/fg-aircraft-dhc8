# DHC-8 (Dash 8) for FlightGear – improved

[Deutsch](README.de.md)

![DHC-8-200 in the fictional Air Toczler livery](docs/images/exterior-air-toczler.jpg)
![DHC-8-400 (Q400) in the fictional Air Toczler livery](docs/images/exterior-air-toczler-q400.jpg)

This is a **fork of the De Havilland Canada DHC-8 from FGAddon** (development branch, October 2026) with fixes and improvements for **FlightGear 2024.1** and **FlightGear next**. It contains the -100, -200, -300 and the Q400 (-400). Most of the work went into the **-200**.

## What is different

- **Realistic fuel flow** for the PW123 (it was about three times too high) and **smoother propeller and engine behaviour** on approach (-100/-200/-300 and Q400).
- **Working FMS Universal UNS-1** in all variants: flight plan, Direct-To, NAV pages, fuel and performance pages (FUEL, PERF), waypoint lists (LIST) – and the autopilot flies the FMS route in **LNAV**, shown on the EHSI as RNV1 (Q400: on PFD and map).
- **Weather radar Primus 660** with a real display and echoes from FlightGear's weather: wide rain areas, shower and thunderstorm cells, colours by rain rate.
- **Master warning and caution** work in the -100/-200/-300, including the low fuel caution.
- **Cockpit in HD**: many textures upscaled to 4096², new matte lining, darker blue-grey panel like the real -100/-200/-300.
- **New crew seats**, darker matte yokes with a **checklist card** in the chart holder, **rudder pedals with toe brakes**, a **captain and first officer** in the cockpit.
- **FlightGear next**: livery, night lighting, light layers and screens work with the new renderer.
- **Q400 speeds**: V1/VR/V2/VREF for weight and flaps, set on the PFD with callouts; airspeed tape scale, speed bugs and trend arrow fixed. **Taxi window** for all variants.
- **Pushback truck**: works on the -300 too, no more flicker in turns, hinged truck with turning wheels, smooth start and stop.
- **Instruments checked** in the -200 and Q400: flight director and glideslope pointers no longer reversed, torque, NH, oil and electrical values fixed.
- **Q400**: realistic fuel flow, crew in the cockpit, idle power, propeller speed from the condition lever, flaps-35 drag, RATING detent fixed; loads without errors.
- **Damage model** (new, FlightGear 2024.1): exceeding g, speed, flap or gear limits causes damage; single landing gear legs can jam or fold, with sparks when the airframe scrapes along the runway. Can be switched off in the menu *Damage and Landing Gear*.
- **Engine fire protection and de-ice** (new, FlightGear 2024.1): working fire handles with test, bottles and fire bell, visible flames and smoke; boot de-ice sequence, Q400 propeller de-ice and standby battery. Start a fire from the *Damage and Landing Gear* menu.
- Several bug fixes (EADI, ID-802, EHSI heading bug, CRT shader, -200 cargo limit).
- Four fictional **Air Toczler** liveries for the -200 and one for the Q400 (D-ATOC).

Full list with reasons and sources: [CHANGES.md](CHANGES.md). The first commit of this repository is the unmodified FGAddon version, so `git diff` against it shows every change.

## Screenshots

![Cockpit of the -200 with HD textures](docs/images/cockpit.jpg)
*Cockpit of the -200 with HD textures*

![New crew seats](docs/images/seats.jpg)
*New crew seats*

![Darker, matte control yokes](docs/images/yokes.jpg)
*Darker, matte control yokes*

![Checklist card in the yoke chart holder](docs/images/yoke-checklist.jpg)
*Checklist card in the yoke chart holder*

![EHSI heading bug fixed](docs/images/ehsi-heading-bug.jpg)
*EHSI heading bug fixed*

## Installation

1. Download the ZIP from the [latest release](../../releases/latest) (or clone this repository).
2. Put the folder `DHC-8` into a folder that FlightGear knows as an aircraft path (launcher: *Add-ons → Additional aircraft folders*, or `--fg-aircraft=<folder>`).
3. If you also installed the DHC-8 from the FlightGear hangar, remove it or make sure this folder comes first – both use the same name.
4. Start with `--aircraft=dhc-8-200` or choose *De Havilland Canada DHC-8-200* in the launcher.

Liveries: menu *De Havilland Canada DHC-8-200 → Select Livery* (Q400: *DHC-8-400 → Select Livery*).

## Using the FMS and LNAV

1. Switch on the FMS (ON/OFF key), confirm the INIT page with ACCEPT.
2. FPL: type waypoint identifiers and press ENTER; confirm each with ACCEPT. The flight plan is the one in FlightGear's route manager.
3. Autopilot panel: AUX (source FMS), then NAV → LNAV. The EHSI shows RNV1, course and deviation of the active leg. Q400: turn the NAV SOURCE knob on the glareshield to FMS, then press NAV.
4. DTO: Direct-To a waypoint by number or identifier.
5. FUEL: before take-off page 1/5 with weights and fuel on board (preset from the aircraft, change with the line keys, confirm the fuel with ENTER); in flight pages 2/5 – 5/5 with elapsed time, ETE/ETA, fuel and endurance now and over the destination, range, reserves, fuel flow per engine. PERF shows a summary.
6. LIST (with the cursor in FPL, or in DTO): airports, VORs, NDBs or waypoints around the aircraft – type the number and press ENTER.

## Known limitations

- FMS: no VNAV, SID/STAR, no independent second FMS (in the Q400 both units show the same FMS).
- FMS TUNE is left out on purpose: the -100/-200/-300 radios are tuned on their own Collins control heads; FMS radio tuning is not documented for these models.
- Weather radar echoes are generated from FlightGear's METAR weather (rain areas, shower and thunderstorm cells), not from a 3D weather model.
- Not every texture was checked at night or for frame rate.

## Credits

The DHC-8 was created by the FlightGear community. Main authors of the original: **MaverickAlex** (original Dash 8 Q300), **Florian K** (3D, cockpit, exterior, pushback), **Bea Wolf (D-ECHO)** (systems, instruments, FDM, 3D), **Joshua Davidson (Octal450)** (FDM). See [DHC-8/README.md](DHC-8/README.md) for all contributors, sound sources and thanks.

Additional sources in this fork:
- Crew figures from FGData `Aircraft/Generic/Human`, seated poses from the c172p.
- HDR shader files in `DHC-8/Shaders/HDR/` copied from FGData (FlightGear next), needed by the new lighting effects.
- Textures upscaled with Real-ESRGAN (model RealESRGAN_x4plus_anime_6B, BSD-3-Clause). Some texture details (seat fabric, yoke grain) were created with the help of an AI image generator; the matte lining was made with TextureCraft.

Improvements by Toczler, developed with Claude (AI).

## License

[GPL-2.0-or-later](LICENSE), like the original (see `DHC-8/COPYING`). "De Havilland Canada" and "Dash 8" are names of the real aircraft and its manufacturer; this is an unofficial simulator model. "Air Toczler" is a fictional airline.
