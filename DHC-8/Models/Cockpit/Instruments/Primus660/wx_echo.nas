# Weather radar echoes – shared module for the Dash 8 (Primus 660) and the TX-1 (G1000/GWX)
# Status: draft.
#
# Idea: FlightGear's basic weather has no localized rain cells, only cloud layers
# (/environment/clouds/layer[n]: coverage, elevation-ft, thickness-ft) and the local rain intensity
# (/environment/rain-norm). From these a field of cells is generated that is fixed to the terrain
# (lat/lon grid, pseudo-random per grid cell -> cells stay in place as you fly on).
# How many cells there are and how strong they are comes from the FlightGear weather:
#   - fair weather (few/scattered, thin layers, no rain) -> no echoes
#   - broken/overcast with rain -> green/yellow areas
#   - very thick layer (Cb, >= 8000 ft) -> thunderstorm cells with yellow/red core
# Antenna tilt: beam height at distance r = altitude + r * tan(tilt). If the beam is above the
# cloud top there is no echo (precipitation reaches from the top down to the ground).
#
# Usage:      var st = wx_echo.staerke(lat, lon, alt_ft, peilung_deg, dist_nm, tilt_deg);  # 0..3
#             0 = nothing, 1 = green, 2 = yellow, 3 = red
#             wx_echo.FARBEN[st] returns the canvas colour.

var FARBEN = [nil, [0.1, 0.8, 0.2, 1], [0.95, 0.9, 0.1, 1], [0.95, 0.15, 0.1, 1]];
var GITTER_GRAD = 0.07;     # cell grid approx. 4 nm
var DECKUNG = {clear: 0, few: 0, scattered: 0, broken: 0.12, overcast: 0.22};

var frac = func(v) { return v - math.floor(v); };
var zufall = func(i, j, k) {    # 0..1, fixed per grid cell
	return frac(math.sin(i * 12.9898 + j * 78.233 + k * 37.719) * 43758.5453);
};

# read the weather once per radar sweep (not for every pixel)
var lage = {wahrsch: 0, kraft: 0, oben_ft: 0, gewitter: 0};
var lage_lesen = func {
	var regen = getprop("/environment/rain-norm") or 0;
	var w = 0; var oben = 0; var dick_max = 0;
	foreach (var l; props.globals.getNode("/environment/clouds").getChildren("layer")) {
		var bed = l.getValue("coverage") or "clear";
		var p = DECKUNG[bed] != nil ? DECKUNG[bed] : 0;
		var dick = l.getValue("thickness-ft") or 0;
		if (p == 0) continue;     # few/scattered: no echo. Thickness does not matter: FG rain layers are often only 300-900 ft thick
		w = math.max(w, p);
		oben = math.max(oben, (l.getValue("elevation-ft") or 0) + dick);
		dick_max = math.max(dick_max, dick);
	}
	var gewitter = dick_max >= 8000;
	var kraft = math.max(regen, gewitter ? 0.8 : 0);
	if (kraft < 0.05) w = 0;                            # clouds without rain: radar stays empty
	lage = {wahrsch: gewitter ? w * 0.7 : w, kraft: kraft, oben_ft: oben, gewitter: gewitter};
	return lage;
};

# strength at a grid point (lat/lon in degrees) from the neighbouring cells
var staerke_ort = func(lat, lon) {
	if (lage.wahrsch <= 0) return 0;
	var gi = math.floor(lat / GITTER_GRAD); var gj = math.floor(lon / GITTER_GRAD);
	var coslat = math.cos(lat * D2R);
	var best = 0;
	for (var di = -1; di <= 1; di += 1) for (var dj = -1; dj <= 1; dj += 1) {
		var i = gi + di; var j = gj + dj;
		if (zufall(i, j, 1) > lage.wahrsch) continue;   # no cell in this grid cell
		var clat = (i + zufall(i, j, 2)) * GITTER_GRAD;
		var clon = (j + zufall(i, j, 3)) * GITTER_GRAD;
		var radius = (lage.gewitter ? 1.0 : 1.2) + 1.3 * zufall(i, j, 4);   # nm (previously the whole sector was green)
		var dn = (lat - clat) * 60; var de = (lon - clon) * 60 * coslat;
		var d = math.sqrt(dn * dn + de * de);
		if (d >= radius) continue;
		var kern = 1 - d / radius;
		if (lage.gewitter) kern = kern * kern * 1.6;    # thunderstorm: small, hard core
		best = math.max(best, kern * lage.kraft * (0.6 + 0.6 * zufall(i, j, 5)));
	}
	return best;
};

# level thresholds lowered (previously almost only green)
var stufe = func(s) { return s < 0.12 ? 0 : (s < 0.3 ? 1 : (s < 0.55 ? 2 : 3)); };

# echo for one radar point: aircraft position, bearing (true), distance, antenna tilt
var staerke = func(lat, lon, alt_ft, peilung_deg, dist_nm, tilt_deg) {
	if (lage.wahrsch <= 0) return 0;
	var strahl_ft = alt_ft + dist_nm * 6076 * math.tan(tilt_deg * D2R);
	if (strahl_ft > lage.oben_ft) return 0;           # beam passes over the weather
	var b = peilung_deg * D2R;
	var plat = lat + dist_nm * math.cos(b) / 60;
	var plon = lon + dist_nm * math.sin(b) / (60 * math.cos(lat * D2R));
	return stufe(staerke_ort(plat, plon));
};
