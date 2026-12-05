# Weather radar echoes for the Dash 8 (Primus 660)
#
# FlightGear's basic weather has no localized rain cells, only cloud layers (/environment/clouds/layer[n]),
# the local rain intensity (/environment/rain-norm) and the METAR text (/environment/metar/data).
# From these a precipitation field is generated that is fixed to the terrain (pseudo-random per grid point,
# so the echoes stay in place as you fly on):
#   - stratiform rain (RA/DZ/SN without SH/TS, broken/overcast): large connected areas, mostly light.
#     Real stratiform rain covers areas of tens to hundreds of km.
#   - showers (SHRA ...): single cells, core a few nm, with a light rim.
#   - thunderstorms (TS, CB, or a layer >= 8000 ft thick): small hard cores (red, partly magenta) with a wide
#     light rim, between them some light rain.
#   - fair weather, few/scattered without precipitation: no echoes.
# The rain rate (mm/h) is shown in the Primus 660 colours: green 1-4, yellow 4-12, red 12-50, magenta > 50
# (Honeywell Primus 660 pilot's guide, table 3-2).
# Antenna tilt: beam height at distance r = altitude + r * tan(tilt). Above the top of the precipitation there
# is no echo. FlightGear layers are only 750-1000 ft thick, real rain reaches much higher, so the top is at
# least 12000 ft (stratiform), 15000 ft (showers) or 35000 ft (thunderstorms).
#
# Usage:      var st = wx_echo.staerke(lat, lon, alt_ft, bearing_deg, dist_nm, tilt_deg);  # 0..4
#             0 = nothing, 1 = green, 2 = yellow, 3 = red, 4 = magenta
#             wx_echo.FARBEN[st] returns the canvas colour.

var FARBEN = [nil, [0.1, 0.8, 0.2, 1], [0.95, 0.9, 0.1, 1], [0.95, 0.15, 0.1, 1], [0.9, 0.16, 0.9, 1]];
var GRENZEN = [1.0, 4.0, 12.0, 50.0];         # mm/h, lower bound of level 1..4
var FLAECHE = {broken: 0.40, overcast: 0.70};  # share of the area with stratiform rain
var SPITZE_FLAECHE = {"-": 3.5, "": 7.5, "+": 20.0};      # peak rain rate in mm/h by intensity
var SPITZE_SCHAUER = {"-": 8.0, "": 20.0, "+": 40.0};
var SPITZE_GEWITTER = {"-": 35.0, "": 60.0, "+": 110.0};
var OBEN_MIN = {flaeche: 12000, schauer: 15000, gewitter: 35000};
var GROSS_NM = 22.0;    # scales of the stratiform field (two octaves)
var KLEIN_NM = 6.0;
var ZELLE_NM = 7.0;     # grid of shower/thunderstorm cells
var NIEDERSCHLAG = ["RA", "DZ", "SN", "GR", "GS", "PL"];

var frac = func(v) { return v - math.floor(v); };
var zufall = func(i, j, k) {    # 0..1, fixed per grid point
	return frac(math.sin(i * 12.9898 + j * 78.233 + k * 37.719) * 43758.5453);
};

# smooth value noise 0..1
var rauschen = func(x, y, k) {
	var i = math.floor(x); var j = math.floor(y);
	var fx = x - i; var fy = y - j;
	var u = fx * fx * (3 - 2 * fx); var v = fy * fy * (3 - 2 * fy);
	var a = zufall(i, j, k); var b = zufall(i + 1, j, k); var c = zufall(i, j + 1, k); var d = zufall(i + 1, j + 1, k);
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
};
var feld = func(xn, yn) {
	return 0.7 * rauschen(xn / GROSS_NM, yn / GROSS_NM, 11) + 0.3 * rauschen(xn / KLEIN_NM, yn / KLEIN_NM, 12);
};
# threshold of the field so that about `anteil` of the area has echoes (measured over 60000 points)
var SCHWELLEN = [[0.10, 0.72], [0.25, 0.621], [0.40, 0.547], [0.55, 0.478], [0.70, 0.407], [0.85, 0.32]];
var schwelle_fuer = func(anteil) {
	if (anteil <= 0) return 2;
	foreach (var e; SCHWELLEN) if (anteil <= e[0]) return e[1];
	return 0.25;
};

# precipitation in the METAR: intensity ("-", "", "+"), showers, thunderstorm
var metar_lesen = func(m) {
	var r = {gefunden: 0, stufe: "", schauer: 0, ts: 0, cb: find("CB", m) >= 0};
	foreach (var t; split(" ", m)) {
		if (t == "RMK") break;
		var s = "";
		if (left(t, 1) == "-" or left(t, 1) == "+") { s = left(t, 1); t = substr(t, 1); }
		if (left(t, 2) == "VC") t = substr(t, 2);
		var art = "";
		if (left(t, 2) == "TS" or left(t, 2) == "SH") { art = left(t, 2); t = substr(t, 2); }
		if (art == "TS") r.ts = 1;
		if (r.gefunden) continue;
		foreach (var n; NIEDERSCHLAG) {
			if (left(t, 2) == n) {
				r.gefunden = 1; r.stufe = s; r.schauer = (art == "SH");
				break;
			}
		}
	}
	return r;
};

# read the weather once per radar sweep (not for every point)
var lage = {flaeche: 0, schwelle: 2, spitze_f: 0, schauer: 0, spitze_z: 0, gew: 0, oben_ft: -1};
var lage_lesen = func {
	var regen = getprop("/environment/rain-norm") or 0;
	var metar = getprop("/environment/metar/data") or "";
	var deck = ""; var oben = 0; var dick_max = 0;
	foreach (var l; props.globals.getNode("/environment/clouds").getChildren("layer")) {
		var c = l.getValue("coverage") or "clear";
		if (c == "broken" or c == "overcast")
			deck = (deck == "overcast" or c == "overcast") ? "overcast" : "broken";
		if (c != "clear") {
			var dick = l.getValue("thickness-ft") or 0;
			oben = math.max(oben, (l.getValue("elevation-ft") or 0) + dick);
			dick_max = math.max(dick_max, dick);
		}
	}
	var w = metar_lesen(metar);
	var ts = w.ts or w.cb or dick_max >= 8000;
	var stufe = w.stufe;
	if (metar == "") stufe = regen < 0.4 ? "-" : (regen < 0.8 ? "" : "+");
	var niederschlag = regen >= 0.05 or w.gefunden or ts;
	var flaeche = 0;
	if (niederschlag and !w.schauer and !ts and (w.gefunden or metar == ""))
		flaeche = deck != "" ? FLAECHE[deck] : 0;
	elsif (ts and deck != "")
		flaeche = 0.25;
	var art = ts ? "gewitter" : (w.schauer ? "schauer" : "flaeche");
	lage = {
		flaeche: flaeche,
		schwelle: schwelle_fuer(flaeche),
		spitze_f: ts ? 3.0 : SPITZE_FLAECHE[stufe],
		schauer: ts ? 0.22 : (w.schauer ? 0.30 : 0),
		spitze_z: ts ? SPITZE_GEWITTER[stufe] : SPITZE_SCHAUER[stufe],
		gew: ts,
		oben_ft: niederschlag ? math.max(oben, OBEN_MIN[art]) : -1,
	};
	return lage;
};

# rain rate (mm/h) at a point
var rate_ort = func(lat, lon) {
	var xn = lat * 60; var yn = lon * 60 * math.cos(lat * D2R);
	var best = 0;
	if (lage.flaeche > 0) {
		var f = feld(xn, yn);
		if (f > lage.schwelle) {
			var t = math.min(1, (f - lage.schwelle) / math.max(0.05, 0.85 - lage.schwelle));   # field rarely exceeds 0.85
			best = 1.0 + (lage.spitze_f - 1.0) * math.pow(t, 1.5);
		}
	}
	if (lage.schauer > 0) {
		var gi = math.floor(xn / ZELLE_NM); var gj = math.floor(yn / ZELLE_NM);
		for (var di = -1; di <= 1; di += 1) for (var dj = -1; dj <= 1; dj += 1) {
			var i = gi + di; var j = gj + dj;
			if (zufall(i, j, 21) > lage.schauer) continue;    # no cell in this grid cell
			var cx = (i + zufall(i, j, 22)) * ZELLE_NM; var cy = (j + zufall(i, j, 23)) * ZELLE_NM;
			var staerke = 0.45 + 0.55 * zufall(i, j, 25);
			var kern = (lage.gew ? 1.0 : 1.3) + 1.6 * zufall(i, j, 24) * staerke;   # nm
			var hof = kern * (lage.gew ? 3.2 : 2.2);
			var dx = xn - cx; var dy = yn - cy;
			var d = math.sqrt(dx * dx + dy * dy);
			if (d >= hof) continue;
			var r = 0;
			if (d < kern) {
				r = lage.spitze_z * staerke * (1 - 0.75 * d / kern);
			} else {
				var q = (d - kern) / (hof - kern);
				r = lage.spitze_z * staerke * 0.25 * math.pow(1 - q, 1.5) + 1.5 * (1 - q);
			}
			best = math.max(best, r);
		}
	}
	return best;
};

var stufe = func(r) {
	var s = 0;
	forindex (var k; GRENZEN) if (r >= GRENZEN[k]) s = k + 1;
	return s;
};

# echo for one radar point: aircraft position, bearing (true), distance, antenna tilt
var staerke = func(lat, lon, alt_ft, peilung_deg, dist_nm, tilt_deg) {
	if (lage.oben_ft < 0) return 0;
	var strahl_ft = alt_ft + dist_nm * 6076 * math.tan(tilt_deg * D2R);
	if (strahl_ft > lage.oben_ft) return 0;           # beam passes over the weather
	var b = peilung_deg * D2R;
	var plat = lat + dist_nm * math.cos(b) / 60;
	var plon = lon + dist_nm * math.sin(b) / (60 * math.cos(lat * D2R));
	return stufe(rate_ort(plat, plon));
};
