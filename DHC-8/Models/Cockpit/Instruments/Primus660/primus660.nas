# Weather radar Honeywell Primus 660 – basic display
# Previously the screen was just a black 3D part without function.
# Shows: 120-degree sector with range arcs, aircraft symbol, sweep, mode, range, tilt.
# Echoes come from wx_echo.nas (shared module, also used in the Toczler TX-1).
# Only precipitation produces echoes, fair-weather clouds do not.
# On the ground the radar is in STBY (no transmitting on the ground, radiation hazard for ground crew).

var BREITE = 512;
var HOEHE = 384;
var MX = 256;            # antenna position (bottom centre)
var MY = 360;
var R = 300;             # radius of full range in pixels
var SEKTOR = 60;         # +-60 degrees
var GRUEN = [0.1, 0.95, 0.2, 1];
var CYAN = [0.2, 0.85, 0.95, 1];
var WEISS = [0.9, 0.9, 0.9, 1];

var radar = {
	reichweite_nm: 40,
	winkel: -SEKTOR,
	richtung: 1,
};

var punkt = func(r, grad) {
	var w = grad * D2R;
	return [MX + r * math.sin(w), MY - r * math.cos(w)];
};

var bogen = func(gruppe, r, farbe, breite) {
	var p = gruppe.createChild("path").setColor(farbe).setStrokeLineWidth(breite);
	var a = punkt(r, -SEKTOR);
	p.moveTo(a[0], a[1]);
	for (var g = -SEKTOR + 2; g <= SEKTOR; g += 2) {
		var b = punkt(r, g);
		p.lineTo(b[0], b[1]);
	}
	return p;
};

var text = func(gruppe, inhalt, x, y, farbe, groesse, ausrichtung) {
	return gruppe.createChild("text")
		.setFont("LiberationFonts/LiberationSans-Bold.ttf")
		.setFontSize(groesse, 1.0)
		.setAlignment(ausrichtung)
		.setColor(farbe)
		.setTranslation(x, y)
		.setText(inhalt);
};

var anzeige = canvas.new({"name": "Primus660", "size": [BREITE, HOEHE], "view": [BREITE, HOEHE], "mipmapping": 1});
anzeige.addPlacement({"node": "primus660.display"});
anzeige.addPlacement({"node": "primus660.display", "texture": "emissive"});   # next: glows (2024.1: no texture of this name)
anzeige.setColorBackground(0, 0, 0, 1);
var wurzel = anzeige.createGroup();
var bild = wurzel.createChild("group");

# range arcs (quarter, half, three quarters, full range) and side lines
var marken = [];
for (var i = 1; i <= 4; i += 1) {
	bogen(bild, R * i / 4, CYAN, i == 4 ? 2 : 1);
	if (i == 4) continue;   # full range is shown top right, a label on the arc would be outside the picture
	var m = punkt(R * i / 4, SEKTOR);
	append(marken, text(bild, "", m[0] + 6, m[1], CYAN, 18, "left-center"));
}
foreach (var g; [-SEKTOR, SEKTOR]) {
	var e = punkt(R, g);
	bild.createChild("path").setColor(CYAN).setStrokeLineWidth(1).moveTo(MX, MY).lineTo(e[0], e[1]);
}
# aircraft symbol at the antenna
wurzel.createChild("path").setColor(WEISS).setStrokeLineWidth(2)
	.moveTo(MX, MY - 14).lineTo(MX, MY + 10).moveTo(MX - 12, MY - 2).lineTo(MX + 12, MY - 2)
	.moveTo(MX - 5, MY + 8).lineTo(MX + 5, MY + 8);
# sweep line
var strahl = bild.createChild("path").setColor(GRUEN).setStrokeLineWidth(2).moveTo(0, 0).lineTo(0, -R);
strahl.setTranslation(MX, MY);

var modus = text(wurzel, "", 14, 26, GRUEN, 24, "left-baseline");
var tilt = text(wurzel, "", 14, HOEHE - 14, CYAN, 20, "left-baseline");
var rng = text(wurzel, "", BREITE - 14, 26, CYAN, 24, "right-baseline");

# weather echoes: one strip per beam position (3 degrees), redrawn on the next sweep
io.load_nasal(getprop("/sim/aircraft-dir") ~ "/Models/Cockpit/Instruments/Primus660/wx_echo.nas", "wx_echo");
var echos = bild.createChild("group");
echos.set("z-index", -1);                 # below arcs and sweep
var streifen = {};
var BINS = 50;   # finer, cells looked blocky
var zeichne_echos = func(winkel, tilt_grad) {
	var schluessel = sprintf("%d", winkel);
	if (streifen[schluessel] != nil) streifen[schluessel].del();
	var g = echos.createChild("group");
	streifen[schluessel] = g;
	var lat = getprop("/position/latitude-deg");
	var lon = getprop("/position/longitude-deg");
	var alt = getprop("/position/altitude-ft") or 0;
	var peilung = (getprop("/orientation/heading-deg") or 0) + winkel;
	for (var k = 0; k < BINS; k += 1) {
		var d = radar.reichweite_nm * (k + 0.5) / BINS;
		var st = wx_echo.staerke(lat, lon, alt, peilung, d, tilt_grad);
		if (st == 0) continue;
		var r0 = R * k / BINS; var r1 = R * (k + 1) / BINS;
		var a = punkt(r0, winkel); var b = punkt(r1, winkel);
		g.createChild("path").setColor(wx_echo.FARBEN[st])
			.setStrokeLineWidth(math.max(3, r1 * 3 * D2R + 2))   # +2: no gaps between beam strips
			.moveTo(a[0], a[1]).lineTo(b[0], b[1]);
	}
};

var strom = func {
	return (getprop("/systems/electrical/DC/lmain-bus/volts") or 0) >= 10;
};

var am_boden = func {
	return getprop("/gear/gear[1]/wow") or getprop("/gear/gear[2]/wow");
};

var aktualisieren = func {
	if (!strom()) {
		wurzel.hide();
		return;
	}
	wurzel.show();
	# range by height above ground: low 20 nm, in cruise 80 nm
	var agl = getprop("/position/altitude-agl-ft") or 0;
	radar.reichweite_nm = agl < 3000 ? 20 : (agl < 10000 ? 40 : 80);
	rng.setText(radar.reichweite_nm ~ " NM");
	forindex (var i; marken) {
		marken[i].setText(sprintf("%g", radar.reichweite_nm * (i + 1) / 4));
	}
	if (am_boden()) {
		modus.setText("STBY");
		tilt.setText("");
		bild.hide();
		return;
	}
	bild.show();
	modus.setText("WX");
	# tilt: the higher, the further down (pilots' rule of thumb)
	var tilt_grad = agl < 3000 ? 2.0 : (agl < 10000 ? 0.0 : -1.5);
	tilt.setText(sprintf("TILT %+.1f", tilt_grad));
	radar.winkel += radar.richtung * 3;
	if (radar.winkel >= SEKTOR) {
		radar.winkel = SEKTOR;
		radar.richtung = -1;
		wx_echo.lage_lesen();
	} elsif (radar.winkel <= -SEKTOR) {
		radar.winkel = -SEKTOR;
		radar.richtung = 1;
		wx_echo.lage_lesen();
	}
	strahl.setRotation(radar.winkel * D2R);
	zeichne_echos(radar.winkel, tilt_grad);
};

var takt = maketimer(0.05, aktualisieren);
takt.start();
