# DHC-8 (Dash 8) für FlightGear – verbessert

[English](README.md)

![DHC-8-200 in der erfundenen Lackierung Air Toczler](docs/images/exterior-air-toczler.jpg)
![DHC-8-400 (Q400) in der erfundenen Lackierung Air Toczler](docs/images/exterior-air-toczler-q400.jpg)

Dies ist ein **Fork der De Havilland Canada DHC-8 aus FGAddon** (Entwicklungszweig, Oktober 2026) mit Fehlerkorrekturen und Verbesserungen für **FlightGear 2024.1** und **FlightGear next**. Enthalten sind die -100, -200, -300 und die Q400 (-400). Die meiste Arbeit steckt in der **-200**.

## Was anders ist

- **Realistischer Verbrauch** des PW123 (war etwa dreimal zu hoch) und **ruhigeres Propeller- und Triebwerksverhalten** im Anflug (-100/-200/-300 und Q400).
- **Bedienbares FMS Universal UNS-1** in allen Varianten: Flugplan, Direct-To, NAV-Seiten, Treibstoff- und Leistungsseiten (FUEL, PERF), Wegpunktlisten (LIST) – und der Autopilot fliegt die FMS-Strecke in **LNAV**, auf dem EHSI als RNV1 angezeigt.
- **Wetterradar Primus 660** mit echter Anzeige und Echos aus dem FlightGear-Wetter: weite Regengebiete, Schauer- und Gewitterzellen, Farben nach Regenmenge.
- **Master Warning und Caution** funktionieren in der -100/-200/-300, auch die Warnung bei wenig Treibstoff.
- **Cockpit in HD**: viele Texturen auf 4096² hochgerechnet, neue matte Verkleidung, dunkel blaugraue Tafel wie in der echten -100/-200/-300.
- **Neue Pilotensitze**, dunklere matte Steuerhörner mit **Checkliste** im Kartenhalter, **Seitenruderpedale mit Fußbremse**, **Kapitän und Erste Offizierin** im Cockpit.
- **FlightGear next**: Lackierung, Nachtbeleuchtung, Leuchtschichten und Bildschirme funktionieren mit dem neuen Renderer.
- **Q400-Geschwindigkeiten**: V1/VR/V2/VREF nach Gewicht und Klappen, auf Knopfdruck im PFD und mit Ansagen; Maßstab der Fahrtskala, Geschwindigkeitsmarken und Trendpfeil korrigiert. **Rollfenster** für alle Varianten.
- **Schlepper**: schiebt jetzt auch die -300, kein Flackern in Kurven, Schlepper mit Gelenk und drehenden Rädern, sanftes Anfahren und Halten.
- **Instrumente geprüft** in der -200 und der Q400: Zeiger von Flight Director und Gleitweg liefen verkehrt herum, Drehmoment-, NH-, Öl- und Bordnetzwerte korrigiert.
- **Q400**: realistischer Verbrauch, Besatzung im Cockpit, Leerlaufleistung, Propellerdrehzahl über den Zustandshebel, Widerstand Klappen 35, Raste RATING korrigiert; lädt ohne Fehlermeldung.
- **Schadensmodell** (neu, FlightGear 2024.1): Zu viel g, zu hohe Fahrt oder zu schnell bewegte Klappen und Räder verursachen Schäden; einzelne Fahrwerksbeine können klemmen oder einknicken, beim Schleifen auf der Bahn fliegen Funken. Abschaltbar im Menü *Damage and Landing Gear*.
- **Triebwerksbrand und Enteisung** (neu, FlightGear 2024.1): Feuergriffe mit Test, Löschflaschen und Feuerglocke, sichtbare Flammen und Rauch; Enteiserschläuche in Folge, Propeller-Enteisung und Standby-Batterie der Q400. Brand auslösen im Menü *Damage and Landing Gear*.
- Mehrere Fehlerkorrekturen (EADI, ID-802, Heading-Marke im EHSI, CRT-Shader, Frachtgrenze der -200).
- Vier erfundene **Air-Toczler**-Lackierungen für die -200 und eine für die Q400 (D-ATOC).

Vollständige Liste mit Begründungen und Quellen (englisch): [CHANGES.md](CHANGES.md). Der erste Commit dieses Repos ist die unveränderte FGAddon-Fassung, `git diff` dagegen zeigt also jede Änderung.

## Bilder

![Cockpit der -200 mit HD-Texturen](docs/images/cockpit.jpg)
*Cockpit der -200 mit HD-Texturen*

![Neue Pilotensitze](docs/images/seats.jpg)
*Neue Pilotensitze*

![Dunklere, matte Steuerhörner](docs/images/yokes.jpg)
*Dunklere, matte Steuerhörner*

![Checkliste im Kartenhalter am Steuerhorn](docs/images/yoke-checklist.jpg)
*Checkliste im Kartenhalter am Steuerhorn*

![EHSI-Heading-Marke korrigiert](docs/images/ehsi-heading-bug.jpg)
*EHSI-Heading-Marke korrigiert*

## Installation

1. ZIP aus dem [neuesten Release](../../releases/latest) herunterladen (oder dieses Repo klonen).
2. Den Ordner `DHC-8` in einen Ordner legen, den FlightGear als Flugzeugpfad kennt (Launcher: *Add-ons → Zusätzliche Flugzeugordner*, oder `--fg-aircraft=<Ordner>`).
3. Wer auch die DHC-8 aus dem FlightGear-Hangar installiert hat, entfernt sie oder sorgt dafür, dass dieser Ordner zuerst kommt – beide heißen gleich.
4. Starten mit `--aircraft=dhc-8-200` oder im Launcher *De Havilland Canada DHC-8-200* wählen.

Lackierungen: Menü *De Havilland Canada DHC-8-200 → Select Livery* (Q400: *DHC-8-400 → Select Livery*).

## FMS und LNAV

1. FMS einschalten (Taste ON/OFF), INIT-Seite mit ACCEPT bestätigen.
2. FPL: Wegpunktkennungen eintippen und ENTER drücken, jeweils mit ACCEPT bestätigen. Der Flugplan ist der des FlightGear-Routen-Managers.
3. Bedienteil des Autopiloten: AUX (Quelle FMS), dann NAV → LNAV. Das EHSI zeigt RNV1, Kurs und Ablage der aktiven Strecke. Q400: Drehknopf NAV SOURCE am Blendschutz auf FMS, dann NAV drücken.
4. DTO: Direct-To zu einem Wegpunkt über Nummer oder Kennung.
5. FUEL: vor dem Start Seite 1/5 mit Gewichten und Treibstoff an Bord (aus dem Flugzeug vorbelegt, mit den Zeilentasten änderbar, Treibstoff mit ENTER bestätigen); im Flug Seiten 2/5 – 5/5 mit Flugzeit, ETE/ETA, Treibstoff und Ausdauer jetzt und über dem Ziel, Reichweite, Reserven, Durchfluss je Triebwerk. PERF zeigt eine Zusammenfassung.
6. LIST (mit Cursor im FPL oder im DTO): Flugplätze, VORs, NDBs oder Wegpunkte rund um das Flugzeug – Nummer eintippen, ENTER.

## Bekannte Grenzen

- FMS: kein VNAV, SID/STAR, kein unabhängiges zweites FMS (in der Q400 zeigen beide Geräte dasselbe FMS).
- TUNE im FMS ist bewusst weggelassen: Die Funkgeräte der -100/-200/-300 werden an eigenen Collins-Bediengeräten eingestellt; ein Einstellen über das FMS ist für diese Muster nicht belegt.
- Die Wetterradar-Echos werden aus dem METAR-Wetter von FlightGear erzeugt (Regengebiete, Schauer- und Gewitterzellen), nicht aus einem 3D-Wettermodell.
- Nicht jede Textur wurde nachts oder auf Bildrate geprüft.

## Mitwirkende

Die DHC-8 stammt aus der FlightGear-Gemeinschaft. Hauptautoren des Originals: **MaverickAlex** (ursprüngliche Dash 8 Q300), **Florian K** (3D, Cockpit, außen, Pushback), **Bea Wolf (D-ECHO)** (Systeme, Instrumente, FDM, 3D), **Joshua Davidson (Octal450)** (FDM). Alle Mitwirkenden, Tonquellen und Danksagungen in [DHC-8/README.md](DHC-8/README.md).

Weitere Quellen in diesem Fork:
- Besatzungsfiguren aus FGData `Aircraft/Generic/Human`, sitzende Posen aus der c172p.
- HDR-Shader in `DHC-8/Shaders/HDR/` aus FGData (FlightGear next) kopiert, die neuen Lichteffekte brauchen sie.
- Texturen mit Real-ESRGAN hochgerechnet (Modell RealESRGAN_x4plus_anime_6B, BSD-3-Clause). Einige Texturdetails (Sitzstoff, Struktur der Steuerhörner) entstanden mithilfe eines KI-Bildgenerators; die matte Verkleidung mit TextureCraft.

Verbesserungen von Toczler, entwickelt mit Claude (KI).

## Lizenz

[GPL-2.0-or-later](LICENSE), wie das Original (siehe `DHC-8/COPYING`). „De Havilland Canada“ und „Dash 8“ sind Namen des echten Flugzeugs und seines Herstellers; dies ist ein inoffizielles Simulatormodell. „Air Toczler“ ist eine erfundene Fluggesellschaft.
