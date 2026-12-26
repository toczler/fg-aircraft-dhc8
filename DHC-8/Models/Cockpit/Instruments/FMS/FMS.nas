# Dash 8 (all variants): FMS Universal UNS-1 (simulation, stages 1 + 2: NAV, DTO, FPL;
# stage 3: steering for the autopilot (LNAV), waypoint sequencing, values for the EHSI)
#
# Original file: Q400 FMS/EFIS by D-ECHO based on A3XX Lower ECAM Canvas,
# Joshua Davidson (it0uchpods).  License GPL v2+ (see COPYING in the aircraft folder).
# Rewritten: pages INIT, DATA (menu only), NAV 1/2 + 2/2,
# DTO, FPL, FPL MENU, waypoint confirmation, MESSAGE; every key works on its own.
#
# Sources for page layout and operation:
#  - training document "UNS rewrite" for the UNS-1E of the Dash 8-400, based on the
#    Universal manual Report 3040sv80X/90X (INIT, FPL, insert/delete, DTO, NAV 1-3)
#  - Universal Avionics, SBAS-FMS brochure (picture of page NAV 1/3, keypad)
#  - Just Flight, UNS-1 FMS Operations Manual (MSFS add-on: DTO by number + ENTER,
#    ACCEPT page, press DEL twice, ON/OFF DIM menu)
#
# The computing core is FlightGear's route manager: flightplan(), findNavaidsByID(),
# findFixesByID(), findAirportsByICAO(), createWPFrom().  The FMS always shows the active
# flight plan of the route manager and changes it only on key presses.
#
# Stage 3:
# The FMS provides the autopilot (Nasal/it-autoflight.nas, Systems/it-autoflight.xml) with the
# desired track over ground for the LNAV mode:
#   /instrumentation/FMS/steer/valid            1 = FMS is navigating (on, TO waypoint present)
#   /instrumentation/FMS/steer/track-true-deg   desired track: leg course, when off track plus an
#                                               intercept angle (max. 45 degrees) back to the leg
#   /instrumentation/FMS/steer/sequencing       1 = the FMS sequences the TO waypoint
#                                               (it-autoflight.nas then leaves it alone)
# While the FMS is off or has no TO waypoint, valid and sequencing are 0 and
# the autopilot works as before.
#
# Stage 4:
# Pages FUEL 1/5 - 5/5 (weights, reserves, fuel on board from the summed-up fuel flow,
# range, fuel over destination, fuel flow per engine with FAIL and manual entry),
# PERF 1/1 (summary), LIST (airports/VOR/NDB/waypoints around the present position, selected
# by number in FPL and DTO), message FUEL FLOW FAIL.  Display and calculation in the FMS only:
# none of it acts on the aircraft, the autopilot or the flight plan unless keys are pressed.
# Values to read: /instrumentation/FMS/fuel/...
# Q400: both control units show the same FMS (one computer; the second unit is not independent).
# VNAV (its use is prohibited in the -200/-300) and TUNE (the radios have their own control
# units) are not built; the keys have no effect.

# ---------------------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------------------
var COLS = 24;                  # characters per line
var ROWS = 11;                  # lines (0 = title, 2/4/6/8/10 are next to the line select keys)
var FONT = "LiberationFonts/LiberationMono-Bold.ttf";
var FONT_SIZE = 60;
var CW = 36;                    # character width in pixels (Liberation Mono: 0.6 x font size)
var X0 = 80;                    # left margin
var Y0 = 54;                    # baseline of line 0
var ROW_H = 56.5;               # line spacing
var BLANK = "                        ";   # exactly COLS spaces
var PER_PAGE = 5;               # waypoints per FPL page (one per line select key)
var DTO_PER_PAGE = 12;          # waypoints per DTO page (6 lines, 2 columns)
var MAX_ENTRY = 5;              # longest identifier
var ERAD = 6371000.0;           # earth radius in m (for the cross-track deviation)
var STEER_GAIN = 30.0;          # intercept angle in degrees per NM of deviation (own choice)
var STEER_MAX = 45.0;           # largest intercept angle (documented: "maximum intercept angle will be 45")
var DTO_TURN_SEC = 90.0;         # maximum time for turning onto the waypoint after a DTO (own choice)
var DTO_TURN_DEG = 3.0;         # turn complete when the ground track points this accurately at the waypoint
var ALERT_SEC = 15.0;           # waypoint alert this many seconds before sequencing (own choice)
# Stage 4
var AVG_PAX_LB = 200;           # weight per passenger on FUEL 1/5 (example value of the training manual)
var FF_MIN_PPH = 20.0;          # below this the fuel flow counts as "no signal" (own choice)
var FF_FAIL_SEC = 240.0;        # this long without a signal in flight -> FAIL (documented: "longer than four minutes")
var LIST_PER_PAGE = 7;          # entries per LIST page (as in the picture of the second source)
var LIST_MAX = 35;              # at most this many entries (own choice)
var LIST_RANGE_APT = 150;       # search radius in NM (own choice)
var LIST_RANGE_NAV = 200;
var LIST_RANGE_INT = 25;

var LAYERS = ["w", "g", "m", "c", "a", "k"];
var COLORS = {
	w: [1.0, 1.0, 1.0],     # white: normal text
	g: [0.2, 1.0, 0.2],     # green
	m: [1.0, 0.35, 1.0],    # magenta: TO waypoint
	c: [0.2, 0.9, 1.0],     # cyan
	a: [1.0, 0.75, 0.1],    # yellow: notes
	k: [0.0, 0.0, 0.0]      # black: text in the cursor (bright field behind it)
};

var PROP = "/instrumentation/FMS/";
var STEER = PROP ~ "steer/";

# Property tree (as before; main-page etc. are kept for external queries)
var mainpage = props.globals.initNode(PROP ~ "inputs/main-page", "STARTUP", "STRING");
var page_number = props.globals.initNode(PROP ~ "inputs/page-number", 1, "INT");
var pages = props.globals.initNode(PROP ~ "pages", 1, "INT");
var onoff = props.globals.initNode(PROP ~ "onoff", 0, "BOOL");
var key_node = props.globals.initNode(PROP ~ "inputs/key", "", "STRING");
var text_node = props.globals.initNode(PROP ~ "inputs/text", "", "STRING");
# 1 = activate the flight plan in the route manager as soon as it has two waypoints (like the FG1000)
var cfg_activate = props.globals.initNode(PROP ~ "config/activate-route-manager", 1, "BOOL");
# Stage 3: steering for the autopilot
var steer_valid = props.globals.initNode(STEER ~ "valid", 0, "BOOL");
var steer_seq = props.globals.initNode(STEER ~ "sequencing", 0, "BOOL");
var steer_track = props.globals.initNode(STEER ~ "track-true-deg", 0, "DOUBLE");
var wpt_alert = props.globals.initNode(PROP ~ "nav/wpt-alert", 0, "BOOL");

# ---------------------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------------------
var st = {
	power: 0,           # 0 off, 1 self test, 2 on
	page: "OFF",        # INIT, DATA, NAV, DTO, FPL, FPLMENU, WPT, MSG, FUEL, PERF, LIST
	prev: "NAV",        # page for RETURN
	pg: 1,              # page number
	entry: "",          # entry in the cursor field
	cursor: -1,         # FPL: index of the line with the cursor (plan length = empty line at the end)
	del_armed: 0,       # DEL / DELETE FPL / OFF pressed once
	dim_menu: 0,        # menu of the ON/OFF DIM key visible
	bright: 1.0,
	init_done: 0,       # ACCEPT pressed on the INIT page
	init_id: "",        # identifier of the nearest airport at power-up
	cands: [],          # database search results (WPT page)
	cand_i: 0,
	pend: nil,          # what happens after ACCEPT: { kind: "FPL", index: i } or { kind: "DTO" }
	dto_idx: -1,        # index of the waypoint of an active DTO
	dto_pos: nil,       # position at the DTO: { lat, lon }
	dto_turn_until: 0,  # stage 3: until then (system time) the aircraft is still turning onto the waypoint
	fr_idx: -2,         # index of the last waypoint passed
	fr_time: nil,       # its UTC seconds
	last_to: -1,
	note: "",           # short note (yellow)
	note_until: 0,
	steer_warned: 0,    # steering error already reported
	nav: { valid: 0 }
};

# Stage 4: fuel (all weights in LBS) and LIST
var fu = {
	basic: 0,           # BASIC WT: empty weight + crew (from the model)
	pax_n: nil,         # number of passengers
	pax_wt: 0,
	cargo: 0,
	zfw_man: nil,       # ZFW entered directly (PAX/CARGO then not used)
	alt: nil,           # reserves: ALTERNATE, HOLD, EXTRA
	hold: nil,
	extra: nil,
	res_man: nil,       # TOTAL RESRVS entered directly
	fob: 0,             # FUEL ONBOARD: initial value minus summed-up fuel flow
	confirmed: 0,       # FUEL ONBOARD confirmed with ENTER
	used: [0, 0],       # used per engine
	man_ff: [nil, nil], # fuel flow entered by hand (FUEL 5/5)
	fail: [0, 0],       # FAIL shown
	low_since: [nil, nil],
	last_t: nil,
	airborne: 0,
	seen_ground: 0,
	to_time: nil,       # take-off time (UTC seconds)
	ldg_time: nil,
	utc_off: 0,         # hours local time - UTC (FUEL 2/5, L3)
	field: ""           # field with the cursor on the FUEL pages
};
var ls = {
	kind: "VOR",        # APT, VOR, NDB, INT, FPLAN
	items: [],
	pg: 1,
	entry: ""
};

var FMS_display = nil;
var grp_startup = nil;
var grp_main = nil;
var cur_el = nil;               # bright field behind the cursor
var txt = {};                   # text elements: txt[layer][line]
var buf = {};                   # desired content
var shown = {};                 # displayed content
var plain = [];                 # all layers combined (for telnet: screen/line[n])
var inv = [];                   # cursor fields: [line, column, length]
var inv_shown = "";
var line_nodes = [];

# ---------------------------------------------------------------------------------------
# small helpers
# ---------------------------------------------------------------------------------------
var absf = func(x) {
	return x < 0 ? -x : x;
};

var maxf = func(a, b) {
	return a > b ? a : b;
};

var asin_ = func(x) {
	if (x > 1) { x = 1; }
	if (x < -1) { x = -1; }
	return math.atan2(x, math.sqrt(1 - x * x));
};

var only_digits = func(s) {
	if (size(s) == 0) { return 0; }
	for (var i = 0; i < size(s); i += 1) {
		if (find(substr(s, i, 1), "0123456789") < 0) { return 0; }
	}
	return 1;
};

var utc_sec = func {
	var s = getprop("/sim/time/utc/day-seconds");
	if (s == nil) { return 0; }
	return s;
};

var fmt_ete = func(minutes) {
	if (minutes == nil) { return "-+--"; }
	var h = int(minutes / 60);
	var m = int(minutes - h * 60);
	if (h > 99) { return "-+--"; }
	return sprintf("%d+%02d", h, m);
};

var fmt_utc = func(sec) {
	if (sec == nil) { return "--:--"; }
	sec = sec - 86400 * int(sec / 86400);
	var h = int(sec / 3600);
	var m = int((sec - h * 3600) / 60);
	return sprintf("%02d:%02d", h, m);
};

var fmt_lat = func(lat) {
	var a = absf(lat);
	var d = int(a);
	var m = (a - d) * 60;
	if (m > 59.99) { m = 59.99; }
	return sprintf("%s %02d %05.2f", lat < 0 ? "S" : "N", d, m);
};

var fmt_lon = func(lon) {
	var a = absf(lon);
	var d = int(a);
	var m = (a - d) * 60;
	if (m > 59.99) { m = 59.99; }
	return sprintf("%s%03d %05.2f", lon < 0 ? "W" : "E", d, m);
};

# true -> magnetic
var mag = func(true_deg) {
	var v = getprop("/environment/magnetic-variation-deg");
	if (v == nil) { v = 0; }
	return geo.normdeg(true_deg - v);
};

# course with three digits; "^" stands for the degree sign in the buffer (one byte, so the columns line up)
var fmt_crs = func(deg) {
	var r = int(geo.normdeg(deg) + 0.5);
	if (r >= 360) { r = r - 360; }
	if (r == 0) { r = 360; }
	return sprintf("%03d^", r);
};

var deg_out = func(s) {
	if (find("^", s) < 0) { return s; }
	var out = "";
	for (var i = 0; i < size(s); i += 1) {
		var ch = substr(s, i, 1);
		out = out ~ (ch == "^" ? "°" : ch);
	}
	return out;
};

# byte at position i (number)
var byte_at = func(s, i) {
	return s[i];
};

# printable ASCII characters only (names from the database may contain accented letters)
var ascii_only = func(s) {
	var out = "";
	for (var i = 0; i < size(s); i += 1) {
		var b = byte_at(s, i);
		if (b >= 32 and b < 127) { out = out ~ substr(s, i, 1); }
	}
	return out;
};

var pad = func(s, n) {
	if (size(s) >= n) { return substr(s, 0, n); }
	return s ~ substr(BLANK, 0, n - size(s));
};

var set_note = func(s) {
	st.note = s;
	st.note_until = systime() + 3;
};

var note_now = func {
	if (st.note == "") { return ""; }
	if (systime() > st.note_until) {
		st.note = "";
		return "";
	}
	return st.note;
};

# ---------------------------------------------------------------------------------------
# Screen: character grid with colour layers
# ---------------------------------------------------------------------------------------
var overlay = func(s, col, text) {
	var n = size(text);
	var res = substr(s, 0, col) ~ text;
	if (col + n < COLS) {
		res = res ~ substr(s, col + n);
	}
	return res;
};

var clear_screen = func {
	foreach (var l; LAYERS) {
		for (var r = 0; r < ROWS; r += 1) {
			buf[l][r] = BLANK;
		}
	}
	for (var r = 0; r < ROWS; r += 1) {
		plain[r] = BLANK;
	}
	inv = [];
};

var put = func(row, col, text, layer = "w") {
	if (row < 0 or row >= ROWS or col >= COLS) { return; }
	if (col < 0) { col = 0; }
	var n = size(text);
	if (n == 0) { return; }
	if (col + n > COLS) {
		n = COLS - col;
		text = substr(text, 0, n);
	}
	var blank = substr(BLANK, 0, n);
	foreach (var l; LAYERS) {
		buf[l][row] = overlay(buf[l][row], col, (l == layer) ? text : blank);
	}
	plain[row] = overlay(plain[row], col, text);
};

# right-aligned to the right margin
var putr = func(row, text, layer = "w") {
	put(row, COLS - size(text), text, layer);
};

# cursor: dark text on a bright field
var puti = func(row, col, text) {
	put(row, col, text, "k");
	append(inv, [row, col, size(text)]);
};

var title = func(name, pg, total, menu = 0) {
	var col = int((16 - size(name)) / 2);
	if (col < 0) { col = 0; }
	put(0, col, name);
	put(0, 16, sprintf("%2d/%-2d", pg, total));
	if (menu) { put(0, 23, "M"); }
	page_number.setValue(pg);
	pages.setValue(total);
};

var flush = func {
	if (grp_main == nil) { return; }
	foreach (var l; LAYERS) {
		for (var r = 0; r < ROWS; r += 1) {
			if (buf[l][r] != shown[l][r]) {
				shown[l][r] = buf[l][r];
				txt[l][r].setText(buf[l][r] == BLANK ? "" : deg_out(buf[l][r]));
			}
		}
	}
	var sig = "";
	foreach (var f; inv) {
		sig = sig ~ f[0] ~ "," ~ f[1] ~ "," ~ f[2] ~ ";";
	}
	if (sig != inv_shown) {
		inv_shown = sig;
		cur_el.reset();
		foreach (var f; inv) {
			cur_el.rect(X0 + f[1] * CW - 3, Y0 + f[0] * ROW_H - 46, f[2] * CW + 6, 56);
		}
		cur_el.setVisible(size(inv) > 0);
	}
	for (var r = 0; r < ROWS; r += 1) {
		line_nodes[r].setValue(plain[r]);
	}
};

var apply_brightness = func {
	if (grp_main == nil) { return; }
	foreach (var l; LAYERS) {
		var c = COLORS[l];
		for (var r = 0; r < ROWS; r += 1) {
			txt[l][r].setColor(c[0] * st.bright, c[1] * st.bright, c[2] * st.bright);
		}
	}
	cur_el.setColorFill(st.bright, st.bright, st.bright);
};

# ---------------------------------------------------------------------------------------
# Access to the route manager's flight plan
# ---------------------------------------------------------------------------------------
var warn = func(what, err) {
	logprint(LOG_WARN, "FMS UNS-1: " ~ what ~ ": " ~ (size(err) > 0 ? err[0] : "?"));
};

var plan_size = func {
	var fp = flightplan();
	if (fp == nil) { return 0; }
	return fp.getPlanSize();
};

# waypoint i as { ident, lat, lon } or nil
var wp_info = func(i) {
	var fp = flightplan();
	if (fp == nil or i < 0 or i >= fp.getPlanSize()) { return nil; }
	var leg = fp.getWP(i);
	if (leg == nil) { return nil; }
	var err = [];
	var info = call(func { return { ident: leg.wp_name, lat: leg.wp_lat, lon: leg.wp_lon }; }, [], nil, nil, err);
	if (size(err) > 0) {
		# other notation of the same data
		err = [];
		info = call(func { return { ident: leg.id, lat: leg.lat, lon: leg.lon }; }, [], nil, nil, err);
		if (size(err) > 0) { return nil; }
	}
	if (info == nil or info.ident == nil or info.lat == nil or info.lon == nil) { return nil; }
	return info;
};

var wp_coord = func(info) {
	return geo.Coord.new().set_latlon(info.lat, info.lon);
};

var rm_active = func {
	return getprop("/autopilot/route-manager/active") ? 1 : 0;
};

var cur_idx = func {
	var fp = flightplan();
	if (fp == nil) { return -1; }
	var c = fp.current;
	if (c == nil) { return -1; }
	return c;
};

# index of the TO waypoint (-1: none).  Without an active pointer the UNS-1 uses:
# first waypoint = FR, second = TO; a single waypoint (departure airport) is not yet a TO.
var to_index = func {
	var n = plan_size();
	if (n == 0) { return -1; }
	var c = cur_idx();
	if (c < 0) { return n >= 2 ? 1 : -1; }
	if (c > n - 1) { return n - 1; }
	return c;
};

var set_current = func(i) {
	var fp = flightplan();
	if (fp == nil) { return; }
	var err = [];
	call(func { fp.current = i; }, [], nil, nil, err);
	if (size(err) > 0) { warn("current = " ~ i, err); }
};

var ensure_active = func {
	if (!cfg_activate.getBoolValue()) { return; }
	if (plan_size() < 2 or rm_active()) { return; }
	fgcommand("activate-flightplan", props.Node.new({ "activate": 1 }));
};

# after every change: activate the route manager, set the TO pointer
var after_edit = func(want, forced = 0) {
	ensure_active();
	var n = plan_size();
	if (n == 0) {
		st.last_to = -1;
		return;
	}
	if (!forced and n < 2) {
		# a single waypoint: no pointer needed
		st.last_to = to_index();
		return;
	}
	if (!forced and want < 1) { want = 1; }
	if (want < 0) { want = 0; }
	if (want > n - 1) { want = n - 1; }
	if (cur_idx() != want) { set_current(want); }
	st.last_to = to_index();
};

var make_wp = func(cand) {
	var err = [];
	var wp = call(func { return createWPFrom(cand.ghost); }, [], nil, nil, err);
	if (size(err) > 0 or wp == nil) {
		err = [];
		wp = call(func { return createWP(cand.lat, cand.lon, cand.ident); }, [], nil, nil, err);
		if (size(err) > 0) {
			warn("createWP " ~ cand.ident, err);
			return nil;
		}
	}
	return wp;
};

# insert waypoint before index i (i >= plan length: append).
# first entry as airport = departure, airport at the end = destination
# (the route manager enters both as waypoints itself).
var plan_insert = func(cand, i, make_to = 0) {
	var fp = flightplan();
	if (fp == nil) { return 0; }
	var n = fp.getPlanSize();
	var c = cur_idx();
	if (i > n) { i = n; }
	var err = [];
	var done = 0;
	if (cand.kind == "APT" and i == 0 and n == 0 and fp.departure == nil) {
		call(func { fp.departure = cand.ghost; }, [], nil, nil, err);
		done = (fp.getPlanSize() == 1);
	} elsif (cand.kind == "APT" and i == n and n >= 1 and fp.destination == nil) {
		call(func { fp.destination = cand.ghost; }, [], nil, nil, err);
		done = (fp.getPlanSize() == n + 1);
	}
	if (!done) {
		var wp = make_wp(cand);
		if (wp == nil) { return 0; }
		err = [];
		if (i >= fp.getPlanSize()) {
			call(func { fp.appendWP(wp); }, [], nil, nil, err);
		} else {
			call(func { fp.insertWP(wp, i); }, [], nil, nil, err);
		}
		if (size(err) > 0) {
			warn("Insert " ~ cand.ident, err);
			return 0;
		}
	}
	# keep the pointer in step: inserted before the TO waypoint -> everything moves up by one
	if (st.dto_idx >= i) { st.dto_idx = st.dto_idx + 1; }
	if (st.fr_idx >= i) { st.fr_idx = st.fr_idx + 1; }
	if (make_to) {
		after_edit(i, 1);
	} else {
		after_edit((c >= 0 and i <= c) ? c + 1 : c);
	}
	return 1;
};

var plan_delete = func(i) {
	var fp = flightplan();
	if (fp == nil) { return 0; }
	var n = fp.getPlanSize();
	if (i < 0 or i >= n) { return 0; }
	var c = cur_idx();
	var info = wp_info(i);
	var name = (info != nil) ? info.ident : "";
	var was_dep = (i == 0 and fp.departure != nil and fp.departure.id == name);
	var was_dest = (i == n - 1 and fp.destination != nil and fp.destination.id == name);
	var err = [];
	call(func { fp.deleteWP(i); }, [], nil, nil, err);
	if (size(err) > 0) {
		warn("Delete " ~ name, err);
		return 0;
	}
	if (was_dep) { call(func { fp.departure = nil; }, [], nil, nil, err); }
	if (was_dest) { call(func { fp.destination = nil; }, [], nil, nil, err); }
	if (st.dto_idx == i) {
		st.dto_idx = -1;
		st.dto_pos = nil;
	} elsif (st.dto_idx > i) {
		st.dto_idx = st.dto_idx - 1;
	}
	if (st.fr_idx == i) {
		st.fr_idx = -2;
	} elsif (st.fr_idx > i) {
		st.fr_idx = st.fr_idx - 1;
	}
	after_edit((c >= 0 and i < c) ? c - 1 : c);
	return 1;
};

var plan_clear = func {
	var fp = flightplan();
	if (fp == nil) { return; }
	var err = [];
	call(func { fp.cleanPlan(); }, [], nil, nil, err);
	var guard = 0;
	while (fp.getPlanSize() > 0 and guard < 1000) {
		err = [];
		call(func { fp.deleteWP(0); }, [], nil, nil, err);
		if (size(err) > 0) {
			warn("Delete flight plan", err);
			break;
		}
		guard += 1;
	}
	err = [];
	call(func { fp.departure = nil; }, [], nil, nil, err);
	call(func { fp.destination = nil; }, [], nil, nil, err);
	st.dto_idx = -1;
	st.dto_pos = nil;
	st.fr_idx = -2;
	st.fr_time = nil;
	st.last_to = -1;
};

# Database search: airports, navaids, fixes with exactly this identifier,
# nearest first
var lookup = func(ident) {
	var res = [];
	var pos = geo.aircraft_position();
	var add = func(g, kind, name) {
		var c = geo.Coord.new().set_latlon(g.lat, g.lon);
		append(res, {
			ghost: g, kind: kind, ident: ident, name: name, lat: g.lat, lon: g.lon,
			dist: pos.distance_to(c) * M2NM, brg: pos.course_to(c)
		});
	};
	var err = [];
	var apts = nil;
	if (size(ident) >= 3) {
		apts = call(func { return findAirportsByICAO(ident, "airport"); }, [], nil, nil, err);
	}
	if (size(err) == 0 and apts != nil) {
		foreach (var a; apts) {
			if (a.id == ident) { add(a, "APT", a.name); }
		}
	}
	err = [];
	var navs = call(func { return findNavaidsByID(ident); }, [], nil, nil, err);
	var dmes = [];
	var have_nav = 0;
	if (size(err) == 0 and navs != nil) {
		foreach (var nv; navs) {
			if (nv.id != ident) { continue; }
			var t = string.uc(nv.type);
			if (t == "VOR" or t == "NDB" or t == "TACAN") {
				add(nv, t, nv.name);
				have_nav = 1;
			} elsif (t == "DME") {
				append(dmes, nv);
			}
		}
	}
	if (!have_nav) {
		foreach (var d; dmes) { add(d, "DME", d.name); }
	}
	err = [];
	var fixes = call(func { return findFixesByID(ident); }, [], nil, nil, err);
	if (size(err) == 0 and fixes != nil) {
		foreach (var f; fixes) {
			if (f.id == ident) { add(f, "WPT", ""); }
		}
	}
	return sort(res, func(a, b) { return a.dist < b.dist ? -1 : (a.dist > b.dist ? 1 : 0); });
};

# find identifier in the flight plan (from the TO waypoint, otherwise from the start); -1: not found
var find_in_plan = func(ident) {
	var n = plan_size();
	var t = to_index();
	if (t < 0) { t = 0; }
	for (var i = t; i < n; i += 1) {
		var info = wp_info(i);
		if (info != nil and info.ident == ident) { return i; }
	}
	for (var i = 0; i < t and i < n; i += 1) {
		var info = wp_info(i);
		if (info != nil and info.ident == ident) { return i; }
	}
	return -1;
};

# ---------------------------------------------------------------------------------------
# Navigation: values of the NAV page
# ---------------------------------------------------------------------------------------
var nav_calc = func {
	var r = { valid: 0, fr_id: "", to_id: "", nx_id: "", gs: 0 };
	var n = plan_size();
	var t = to_index();
	var gs = getprop("/velocities/groundspeed-kt");
	if (gs == nil) { gs = 0; }
	r.gs = gs;
	if (t < 0) { return r; }
	var to = wp_info(t);
	if (to == nil) { return r; }
	var pos = geo.aircraft_position();
	var toc = wp_coord(to);
	var now = utc_sec();
	r.valid = 1;
	r.to_idx = t;
	r.to_id = to.ident;
	r.dist = pos.distance_to(toc) * M2NM;
	r.brg = pos.course_to(toc);
	r.fr_time = nil;

	# FR: position at the DTO or the previous waypoint
	var frc = nil;
	if (st.dto_idx == t and st.dto_pos != nil) {
		r.fr_id = "(PPOS)";
		frc = geo.Coord.new().set_latlon(st.dto_pos.lat, st.dto_pos.lon);
		r.fr_time = st.fr_time;
	} elsif (t > 0) {
		var fr = wp_info(t - 1);
		if (fr != nil) {
			r.fr_id = fr.ident;
			frc = wp_coord(fr);
			if (st.fr_idx == t - 1) { r.fr_time = st.fr_time; }
		}
	}

	# desired course (inbound to the TO waypoint) and deviation: + = right of course
	if (frc != nil and frc.distance_to(toc) > 100) {
		r.crs = geo.normdeg(toc.course_to(frc) + 180);
		var d12 = frc.distance_to(toc);
		var d13 = frc.distance_to(pos) / ERAD;
		var th13 = frc.course_to(pos) * D2R;
		var th12 = frc.course_to(toc) * D2R;
		r.xtk = asin_(math.sin(d13) * math.sin(th13 - th12)) * ERAD * M2NM;
		# leg course abeam the aircraft (stage 3): on long legs it differs from the course at the
		# waypoint (great circle).  along = signed distance along the leg from FR to abeam.
		var along = math.atan2(math.sin(d13) * math.cos(th13 - th12), math.cos(d13)) * ERAD;
		var ab = geo.Coord.new().set_latlon(frc.lat(), frc.lon());
		ab.apply_course_distance(th12 * R2D, along);
		if (along > 0.5 * d12) {
			r.crs_loc = geo.normdeg(ab.course_to(frc) + 180);
		} else {
			r.crs_loc = ab.course_to(toc);
		}
	} else {
		r.crs = r.brg;
		r.crs_loc = r.brg;
		r.xtk = 0;
	}

	r.ete = nil;
	r.eta = nil;
	if (gs > 30) {
		r.ete = r.dist / gs * 60;
		r.eta = now + r.ete * 60;
	}

	# NX
	r.nx_ete = nil;
	r.nx_eta = nil;
	if (t + 1 < n) {
		var nx = wp_info(t + 1);
		if (nx != nil) {
			var nxc = wp_coord(nx);
			r.nx_id = nx.ident;
			r.nx_crs = toc.course_to(nxc);
			r.nx_dist = toc.distance_to(nxc) * M2NM;
			if (gs > 30) {
				r.nx_ete = r.nx_dist / gs * 60;
				r.nx_eta = r.eta + r.nx_ete * 60;
			}
		}
	}

	# ground track, track error, wind
	var trk = getprop("/orientation/track-deg");
	r.tke = nil;
	if (trk != nil and gs > 5) {
		r.tke = geo.normdeg180(trk - r.crs);
	}
	var wdir = getprop("/environment/wind-from-heading-deg");
	var wspd = getprop("/environment/wind-speed-kt");
	if (wdir == nil) { wdir = 0; }
	if (wspd == nil) { wspd = 0; }
	r.wdir = wdir;
	r.wspd = wspd;
	var ref = (trk != nil and gs > 5) ? trk : r.crs;
	r.headwind = wspd * math.cos((wdir - ref) * D2R);

	# flight phase: T (terminal) within 30 NM of the first or last waypoint, otherwise E
	r.phase = "E";
	var first = wp_info(0);
	var last = wp_info(n - 1);
	if (first != nil and pos.distance_to(wp_coord(first)) * M2NM < 30) { r.phase = "T"; }
	if (last != nil and pos.distance_to(wp_coord(last)) * M2NM < 30) { r.phase = "T"; }

	# stage 3: turn anticipation before sequencing and alert (WPT on the EHSI)
	r.turn_nm = 0;
	r.alert = 0;
	if (r.nx_id != "") {
		r.turn_nm = turn_dist_nm(gs, r.crs, r.nx_crs);
		var cap = 0.5 * r.nx_dist + 0.2;
		if (r.turn_nm > cap) { r.turn_nm = cap; }
	}
	if (gs > 30 and (r.dist - r.turn_nm) / gs * 3600 < ALERT_SEC and absf(geo.normdeg180(r.brg - r.crs)) < 90) {
		r.alert = 1;
	}
	return r;
};

# Turn anticipation in NM: the turn onto the next leg starts this far before the waypoint.
# Same formula as in the autopilot (Nasal/it-autoflight.nas, "Waypoint Advance Logic", Josh Davidson):
# turn radius from ground speed and bank angle (1.5 degrees per degree of course change,
# at most the bank limit), anticipation = radius x tan(half course change) x factor.
var turn_dist_nm = func(gs_kt, crs_in, crs_out) {
	var delta = absf(geo.normdeg180(crs_out - crs_in));
	if (delta > 150) { delta = 150; }
	var lim = getprop("/it-autoflight/internal/bank-limit");
	if (lim == nil or lim < 5) { lim = 25; }
	var bank = delta * 1.5;
	if (bank > lim) { bank = lim; }
	if (bank < 3) { bank = 3; }
	var v = gs_kt * 0.5144444;
	var radius = v * v / (9.81 * math.tan(bank * D2R));
	var coeff = 2 - delta / 90;
	if (coeff < 1) { coeff = 1; }
	return radius * math.tan(delta * 0.5 * D2R) * coeff / 1852;
};

var nav_export = func(r) {
	setprop(PROP ~ "nav/valid", r.valid);
	setprop(PROP ~ "nav/fr-ident", r.fr_id);
	setprop(PROP ~ "nav/to-ident", r.to_id);
	setprop(PROP ~ "nav/nx-ident", r.nx_id);
	setprop(PROP ~ "nav/groundspeed-kt", r.gs);
	wpt_alert.setBoolValue(r.valid and r.alert);
	if (!r.valid) { return; }
	setprop(PROP ~ "nav/course-mag-deg", mag(r.crs_loc));
	setprop(PROP ~ "nav/turn-distance-nm", r.turn_nm);
	setprop(PROP ~ "nav/to-index", r.to_idx);
	setprop(PROP ~ "nav/to-distance-nm", r.dist);
	setprop(PROP ~ "nav/to-bearing-true-deg", r.brg);
	setprop(PROP ~ "nav/course-true-deg", r.crs);
	setprop(PROP ~ "nav/xtk-nm", r.xtk);
	setprop(PROP ~ "nav/phase", r.phase);
	setprop(PROP ~ "nav/ete-min", r.ete == nil ? -1 : r.ete);
	setprop(PROP ~ "nav/dto-active", (st.dto_idx == r.to_idx and st.dto_pos != nil) ? 1 : 0);
};

# Sequencing (stage 3).  While the FMS is navigating, only the FMS sequences
# (steer/sequencing = 1, it-autoflight.nas then leaves it alone):
#  - with turn anticipation before the waypoint (fly-by, as the autopilot did before), or
#  - when the waypoint was passed abeam (it is behind the aircraft, within 10 NM).
# No sequencing at the last waypoint.  Only above 30 kt.
var sequence_check = func(r) {
	if (!r.valid or r.gs < 30) { return; }
	var n = plan_size();
	var t = r.to_idx;
	if (t >= n - 1) { return; }
	var behind = absf(geo.normdeg180(r.brg - r.crs)) > 90 and r.dist < 10;
	var reached = r.dist <= maxf(r.turn_nm, maxf(0.2, r.gs / 3600 * 2));
	if (behind or reached) {
		set_current(t + 1);
	}
};

# Steering for the autopilot (stage 3): desired track = leg course abeam, when off track
# plus an intercept angle back to the leg (STEER_GAIN degrees per NM, at most STEER_MAX).
# deviation + = right of the leg -> desired track left of the leg course.
var steer_export = func(r) {
	if (!r.valid) {
		steer_off();
		return;
	}
	var corr = STEER_GAIN * r.xtk;
	if (corr > STEER_MAX) { corr = STEER_MAX; }
	if (corr < -STEER_MAX) { corr = -STEER_MAX; }
	steer_track.setValue(geo.normdeg(r.crs_loc - corr));
	steer_valid.setBoolValue(1);
	steer_seq.setBoolValue(1);
};

# After a DTO the aircraft first turns towards the waypoint.  The direct leg starts where
# the turn is complete: until the ground track points at the waypoint (at most DTO_TURN_SEC),
# the start point (PPOS) moves along; meanwhile the deviation is 0 and the desired track is the bearing.
# On the ground and below 30 kt the start point stays fixed.
var dto_follow = func {
	if (st.dto_turn_until <= 0 or st.dto_pos == nil) { return; }
	var t = to_index();
	if (t != st.dto_idx) { return; }
	var gs = getprop("/velocities/groundspeed-kt") or 0;
	var trk = getprop("/orientation/track-deg");
	var to = wp_info(t);
	if (gs < 30 or trk == nil or to == nil or systime() > st.dto_turn_until) {
		st.dto_turn_until = 0;
		return;
	}
	var pos = geo.aircraft_position();
	st.dto_pos = { lat: pos.lat(), lon: pos.lon() };
	if (absf(geo.normdeg180(trk - pos.course_to(wp_coord(to)))) < DTO_TURN_DEG) {
		st.dto_turn_until = 0;
	}
};

var steer_off = func {
	if (steer_valid.getBoolValue()) { steer_valid.setBoolValue(0); }
	if (steer_seq.getBoolValue()) { steer_seq.setBoolValue(0); }
	if (wpt_alert.getBoolValue()) { wpt_alert.setBoolValue(0); }
};

# Track changes of the TO pointer (passage time, end of a DTO)
var track_current = func {
	var c = to_index();
	if (c == st.last_to) { return; }
	if (st.last_to >= 0 and c == st.last_to + 1) {
		st.fr_idx = st.last_to;
		st.fr_time = utc_sec();
	}
	if (st.dto_idx != c) {
		st.dto_idx = -1;
		st.dto_pos = nil;
		st.dto_turn_until = 0;
	}
	st.last_to = c;
};

var do_dto = func(i) {
	var n = plan_size();
	if (i < 0 or i >= n) { return; }
	ensure_active();
	set_current(i);
	var pos = geo.aircraft_position();
	st.dto_idx = i;
	st.dto_pos = { lat: pos.lat(), lon: pos.lon() };
	st.dto_turn_until = systime() + DTO_TURN_SEC;
	st.fr_time = utc_sec();
	st.fr_idx = -2;
	st.last_to = to_index();
	open_page("NAV");
};

# ---------------------------------------------------------------------------------------
# Pages
# ---------------------------------------------------------------------------------------
var open_page = func(name) {
	if (st.page != name and st.page != "WPT" and st.page != "FPLMENU" and st.page != "LIST" and st.page != "OFF") {
		st.prev = st.page;
	}
	st.page = name;
	st.pg = 1;
	st.entry = "";
	st.del_armed = 0;
	st.cursor = -1;
	st.note = "";
	mainpage.setValue(name);
};

var nearest_airport = func {
	var err = [];
	var a = call(func { return airportinfo(); }, [], nil, nil, err);
	if (size(err) > 0) { return nil; }
	return a;
};

# ---- INIT ----
var MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];

var init_draw = func {
	title("INIT", 1, 1);
	var pos = geo.aircraft_position();
	var now = utc_sec();
	put(1, 1, "INITIAL POS");
	put(2, 1, "ID " ~ st.init_id);
	put(2, 13, "<GPS>");
	put(3, 1, fmt_lat(pos.lat()));
	put(4, 1, fmt_lon(pos.lon()));
	put(3, 14, "UTC");
	putr(4, sprintf("%s:%02d", fmt_utc(now), int(now - 60 * int(now / 60))));
	put(5, 14, "DATE");
	var mo = getprop("/sim/time/utc/month");
	var da = getprop("/sim/time/utc/day");
	var ye = getprop("/sim/time/utc/year");
	if (mo != nil and da != nil and ye != nil and mo >= 1 and mo <= 12) {
		putr(6, sprintf("%02d-%s-%02d", da, MONTHS[mo - 1], ye - 100 * int(ye / 100)));
	}
	if (!st.init_done) {
		puti(10, 0, "ACCEPT");
	}
};

var init_key = func(k) {
	if ((k == "L5" or k == "ENTER") and !st.init_done) {
		st.init_done = 1;
	}
};

# ---- DATA (menu only, as before; sub-pages are not implemented) ----
var data_draw = func {
	title("DATA", 1, 4);
	put(2, 0, "<NAV DATA");
	put(4, 0, "<PILOT DATA");
	put(6, 0, "<PERF");
	put(8, 0, "<DISK");
	put(10, 0, "<HOLD POS");
	putr(2, "CABIN DISP>");
	putr(4, "MFD DISP>");
	putr(6, "UNILINK>");
	putr(8, "MSTR XFILL>");
	putr(10, "MAINT>");
};

var data_key = func(k) {
};

# ---- MESSAGE ----
var msg_draw = func {
	title("MESSAGE", 1, 1);
	var m = msgs_now();
	for (var i = 0; i < size(m) and i < 7; i += 1) {
		put(2 + i, 0, m[i], "a");
	}
	putr(10, "RETURN>");
};

var msg_key = func(k) {
	if (k == "R5") { open_page(st.prev); }
};

# ---- NAV 1/2 and 2/2 ----
var nav_draw = func {
	if (st.pg > 2) { st.pg = 1; }
	if (st.pg < 1) { st.pg = 2; }
	title("NAV", st.pg, 2);
	var r = st.nav;
	if (!r.valid) {
		put(2, 0, "FR -----");
		put(4, 0, "TO -----");
		put(6, 0, "NX -----");
		put(7, 15, sprintf("GS %4d", int(r.gs + 0.5)));
		return;
	}
	put(2, 0, "FR " ~ r.fr_id);
	if (r.fr_time != nil) { put(2, 11, fmt_utc(r.fr_time)); }
	put(3, 1, sprintf("%s%6.1fNM  %s", fmt_crs(mag(r.crs)), r.dist, fmt_ete(r.ete)));
	put(4, 0, "TO");
	put(4, 3, r.to_id, "m");
	put(4, 11, fmt_utc(r.eta));
	if (r.nx_id != "") {
		put(5, 1, sprintf("%s%6.1fNM  %s", fmt_crs(mag(r.nx_crs)), r.nx_dist, fmt_ete(r.nx_ete)));
		put(6, 0, "NX " ~ r.nx_id);
		put(6, 11, fmt_utc(r.nx_eta));
	} else {
		put(6, 0, "NX");
	}
	put(7, 0, sprintf("XTK(%s) %s%4.2f", r.phase, r.xtk < 0 ? "L" : "R", absf(r.xtk)));
	put(7, 15, sprintf("GS %4d", int(r.gs + 0.5)));
	if (st.pg == 1) {
		put(8, 0, sprintf("WND %03dT/%3d", int(geo.normdeg(r.wdir) + 0.5), int(r.wspd + 0.5)));
	} else {
		if (r.headwind >= 0) {
			put(8, 0, sprintf("HEADWIND %3d", int(r.headwind + 0.5)));
		} else {
			put(8, 0, sprintf("TAILWIND %3d", int(-r.headwind + 0.5)));
		}
		put(8, 15, "BRG " ~ fmt_crs(mag(r.brg)));
		if (r.tke != nil) {
			put(9, 0, sprintf("TKE %s%3d^", r.tke < 0 ? "L" : "R", int(absf(r.tke) + 0.5)));
		} else {
			put(9, 0, "TKE ----");
		}
	}
};

var nav_key = func(k) {
	if (k == "NEXT" or k == "NAV") { st.pg = (st.pg == 1) ? 2 : 1; }
	if (k == "PREV") { st.pg = (st.pg == 1) ? 2 : 1; }
};

# ---- FPL ----
var fpl_pages = func {
	var p = int((plan_size() + 1 + PER_PAGE - 1) / PER_PAGE);
	return p < 1 ? 1 : p;
};

var fpl_open = func {
	open_page("FPL");
	var n = plan_size();
	# empty flight plan on the ground: first waypoint = nearest airport (as in the real unit)
	if (n == 0 and (getprop("/velocities/groundspeed-kt") or 0) < 40) {
		var a = nearest_airport();
		if (a != nil) {
			var c = geo.Coord.new().set_latlon(a.lat, a.lon);
			if (geo.aircraft_position().distance_to(c) * M2NM < 5) {
				plan_insert({ ghost: a, kind: "APT", ident: a.id, name: a.name, lat: a.lat, lon: a.lon }, 0);
				n = plan_size();
			}
		}
	}
	if (n <= 1) {
		# new flight plan: cursor ready for the next waypoint
		st.cursor = n;
		st.pg = int(n / PER_PAGE) + 1;
	} else {
		var t = to_index();
		st.pg = int((t < 0 ? 0 : t) / PER_PAGE) + 1;
	}
};

var fpl_draw = func {
	var n = plan_size();
	var t = to_index();
	var total = fpl_pages();
	if (st.pg > total) { st.pg = total; }
	if (st.pg < 1) { st.pg = 1; }
	title("FPL", st.pg, total, 1);
	var r = st.nav;
	var gs = r.gs;
	var now = utc_sec();
	var note = note_now();
	var note_row = -1;

	# distances and arrival times over the whole plan
	var crs = [];
	var dist = [];
	var eta = [];
	var ident = [];
	var prev_c = nil;
	var acc = nil;          # flight time in minutes from present position to the waypoint
	for (var i = 0; i < n; i += 1) {
		var info = wp_info(i);
		if (info == nil) {
			# entry without a position (e.g. discontinuity): show as placeholder only
			append(ident, "-----");
			append(crs, nil);
			append(dist, nil);
			append(eta, nil);
			prev_c = nil;
			acc = nil;
		} else {
			var c = wp_coord(info);
			append(ident, info.ident);
			if (i == t and r.valid) {
				append(crs, r.brg);
				append(dist, r.dist);
				if (gs > 30) { acc = r.dist / gs * 60; }
			} elsif (prev_c != nil) {
				append(crs, prev_c.course_to(c));
				append(dist, prev_c.distance_to(c) * M2NM);
				if (acc != nil) { acc = acc + dist[i] / gs * 60; }
			} else {
				append(crs, nil);
				append(dist, nil);
			}
			append(eta, (acc != nil and i >= t) ? now + acc * 60 : nil);
			prev_c = c;
		}
	}

	for (var s = 0; s < PER_PAGE; s += 1) {
		var i = (st.pg - 1) * PER_PAGE + s;
		var row = 2 + 2 * s;
		if (i > n) { break; }
		put(row, 0, sprintf("%2d", i + 1));
		if (i < n) {
			if (crs[i] != nil) {
				var leg = sprintf("   %s%6.1fNM", fmt_crs(mag(crs[i])), dist[i]);
				if (i >= t and gs > 30) {
					leg = leg ~ " " ~ fmt_ete(dist[i] / gs * 60);
				}
				put(row - 1, 0, leg);
			}
			if (i == t) { put(row, 2, ">", "m"); }
			if (st.cursor == i) {
				puti(row, 3, pad(st.entry != "" ? st.entry : ident[i], 7));
			} else {
				put(row, 3, ident[i], i == t ? "m" : "w");
			}
			if (eta[i] != nil) { put(row, 11, fmt_utc(eta[i])); }
		} elsif (st.cursor == i) {
			puti(row, 3, pad(st.entry, 7));
		}
		if (st.cursor == i) { note_row = (row + 1 < ROWS) ? row + 1 : row - 1; }
	}
	if (note != "" and note_row >= 0) {
		put(note_row, 0, BLANK);
		put(note_row, 3, note, "a");
	}

	# options on the right when the cursor is on an existing waypoint
	if (st.cursor >= 0 and st.cursor < n and st.entry == "") {
		if (st.del_armed) {
			puti(2, 20, "DEL>");
		} else {
			putr(2, " DEL>");
		}
	}
};

var fpl_key = func(k) {
	var n = plan_size();
	if (k == "NEXT" or k == "FPL") {
		st.pg = (st.pg >= fpl_pages()) ? 1 : st.pg + 1;
		st.cursor = -1;
		st.entry = "";
		st.del_armed = 0;
	} elsif (k == "PREV") {
		st.pg = (st.pg <= 1) ? fpl_pages() : st.pg - 1;
		st.cursor = -1;
		st.entry = "";
		st.del_armed = 0;
	} elsif (k == "MENU") {
		open_page("FPLMENU");
	} elsif (size(k) == 2 and substr(k, 0, 1) == "L" and only_digits(substr(k, 1, 1))) {
		var i = (st.pg - 1) * PER_PAGE + num(substr(k, 1, 1)) - 1;
		if (i <= n) {
			st.cursor = i;
			st.entry = "";
			st.del_armed = 0;
		}
	} elsif (k == "R1") {
		if (st.cursor >= 0 and st.cursor < n and st.entry == "") {
			if (st.del_armed) {
				plan_delete(st.cursor);
				st.del_armed = 0;
				st.cursor = -1;
			} else {
				st.del_armed = 1;
			}
		}
	} elsif (k == "BACK") {
		st.del_armed = 0;
		if (size(st.entry) > 0) {
			st.entry = substr(st.entry, 0, size(st.entry) - 1);
		}
	} elsif (k == "ENTER") {
		st.del_armed = 0;
		if (st.cursor >= 0 and st.entry != "") {
			var found = lookup(st.entry);
			if (size(found) == 0) {
				set_note("NOT IN DATABASE");
			} else {
				st.cands = found;
				st.cand_i = 0;
				st.pend = { kind: "FPL", index: st.cursor };
				st.page = "WPT";
				mainpage.setValue("WPT");
			}
		}
	} elsif (size(k) == 1 and st.cursor >= 0) {
		st.del_armed = 0;
		if (size(st.entry) < MAX_ENTRY) {
			st.entry = st.entry ~ k;
		}
	}
};

# ---- FPL MENU (DELETE FPL only) ----
var fplmenu_draw = func {
	title("FPL MENU", 1, 1);
	if (st.del_armed) {
		puti(10, 0, "<DELETE FPL");
	} else {
		put(10, 0, "<DELETE FPL");
	}
	putr(10, "RETURN>");
};

var fplmenu_key = func(k) {
	if (k == "L5") {
		if (st.del_armed) {
			plan_clear();
			fpl_open();
		} else {
			st.del_armed = 1;
		}
	} elsif (k == "R5" or k == "FPL" or k == "MENU") {
		open_page("FPL");
		var t = to_index();
		st.pg = int((t < 0 ? 0 : t) / PER_PAGE) + 1;
	} else {
		st.del_armed = 0;
	}
};

# ---- Confirm waypoint (after entering an identifier) ----
var wpt_draw = func {
	var total = size(st.cands);
	if (total == 0) { return; }
	var cand = st.cands[st.cand_i];
	title(cand.ident, st.cand_i + 1, total);
	put(2, 1, cand.kind);
	if (cand.name != nil and cand.name != "") {
		put(3, 1, string.uc(pad(ascii_only(cand.name), 22)));
	}
	put(5, 1, fmt_lat(cand.lat));
	put(6, 1, fmt_lon(cand.lon));
	put(8, 1, sprintf("PPOS %s%6.1fNM", fmt_crs(mag(cand.brg)), cand.dist));
	puti(10, 0, "ACCEPT");
	putr(10, "RETURN>");
};

var wpt_back = func {
	# back to the page the entry came from; cursor and entry stay
	var kind = st.pend.kind;
	st.page = kind;
	mainpage.setValue(kind);
};

# take over a waypoint (after ACCEPT or selection from LIST): st.pend says where to
var accept_cand = func(cand) {
	if (st.pend.kind == "FPL") {
		var n = plan_size();
		var i = st.pend.index;
		var ok = plan_insert(cand, i);
		wpt_back();
		st.entry = "";
		if (ok) {
			# cursor follows: at the end to the new empty line, otherwise to the moved waypoint
			st.cursor = (i >= n) ? plan_size() : i + 1;
			st.pg = int(st.cursor / PER_PAGE) + 1;
		} else {
			set_note("NOT INSERTED");
		}
	} else {
		# DTO to a waypoint not in the flight plan: insert before the TO waypoint
		var t = to_index();
		if (t < 0) { t = 0; }
		var ok = plan_insert(cand, t, 1);
		wpt_back();
		st.entry = "";
		if (ok) {
			do_dto(t);
		} else {
			set_note("NOT INSERTED");
		}
	}
};

var wpt_key = func(k) {
	var total = size(st.cands);
	if (k == "NEXT") {
		st.cand_i = (st.cand_i + 1 >= total) ? 0 : st.cand_i + 1;
	} elsif (k == "PREV") {
		st.cand_i = (st.cand_i <= 0) ? total - 1 : st.cand_i - 1;
	} elsif (k == "R5") {
		wpt_back();
	} elsif (k == "ENTER" or k == "L5") {
		accept_cand(st.cands[st.cand_i]);
	}
};

# ---- DTO ----
var dto_pages = func {
	var p = int((plan_size() + DTO_PER_PAGE - 1) / DTO_PER_PAGE);
	return p < 1 ? 1 : p;
};

var dto_open = func {
	open_page("DTO");
	var t = to_index();
	st.pg = int((t < 0 ? 0 : t) / DTO_PER_PAGE) + 1;
};

var dto_draw = func {
	var n = plan_size();
	var t = to_index();
	var total = dto_pages();
	if (st.pg > total) { st.pg = total; }
	if (st.pg < 1) { st.pg = 1; }
	title("DTO", st.pg, total);
	put(2, 0, "DTO");
	# default in the cursor field is the TO waypoint
	var field = st.entry;
	if (field == "" and t >= 0) {
		var info = wp_info(t);
		if (info != nil) { field = info.ident; }
	}
	puti(2, 4, pad(field, 7));
	var note = note_now();
	if (note != "") { put(1, 4, note, "a"); }
	for (var s = 0; s < DTO_PER_PAGE; s += 1) {
		var i = (st.pg - 1) * DTO_PER_PAGE + s;
		if (i >= n) { break; }
		var info = wp_info(i);
		var row = 3 + s - 6 * int(s / 6);
		var col = (s < 6) ? 0 : 12;
		put(row, col, sprintf("%2d", i + 1));
		put(row, col + 3, pad(info != nil ? info.ident : "-----", 7), i == t ? "m" : "w");
	}
	putr(10, "RETURN>");
};

var dto_key = func(k) {
	var n = plan_size();
	if (k == "NEXT" or k == "DTO") {
		st.pg = (st.pg >= dto_pages()) ? 1 : st.pg + 1;
	} elsif (k == "PREV") {
		st.pg = (st.pg <= 1) ? dto_pages() : st.pg - 1;
	} elsif (k == "R5") {
		open_page(st.prev);
	} elsif (k == "BACK") {
		if (size(st.entry) > 0) {
			st.entry = substr(st.entry, 0, size(st.entry) - 1);
		}
	} elsif (k == "ENTER") {
		if (st.entry == "") {
			var t = to_index();
			if (t >= 0) { do_dto(t); }
		} elsif (only_digits(st.entry)) {
			var i = num(st.entry) - 1;
			if (i >= 0 and i < n) {
				do_dto(i);
			} else {
				set_note("INVALID NUMBER");
				st.entry = "";
			}
		} else {
			var i = find_in_plan(st.entry);
			if (i >= 0) {
				do_dto(i);
			} else {
				var found = lookup(st.entry);
				if (size(found) == 0) {
					set_note("NOT IN DATABASE");
				} else {
					st.cands = found;
					st.cand_i = 0;
					st.pend = { kind: "DTO" };
					st.page = "WPT";
					mainpage.setValue("WPT");
				}
			}
		}
	} elsif (size(k) == 1) {
		if (size(st.entry) < MAX_ENTRY) {
			st.entry = st.entry ~ k;
		}
	}
};

# ---------------------------------------------------------------------------------------
# Stage 4: fuel (FUEL 1/5 - 5/5), PERF 1/1, LIST
# Sources: see CHANGES.md (FMS)
# ---------------------------------------------------------------------------------------

# fuel flow of one engine from its sensor (LBS/h)
var sensor_ff = func(i) {
	var v = getprop("/engines/engine[" ~ i ~ "]/fuel-flow_pph");
	if (v == nil or v < 0) { return 0; }
	return v;
};

# fuel flow the FMS calculates with: manual entry before sensor; FAIL without manual entry gives 0
var eng_ff = func(i) {
	if (fu.man_ff[i] != nil) { return fu.man_ff[i]; }
	if (fu.fail[i]) { return 0; }
	return sensor_ff(i);
};

var sim_sec = func {
	var t = getprop("/sim/time/elapsed-sec");
	if (t == nil) { return systime(); }
	return t;
};

var is_airborne = func {
	var w1 = getprop("/gear/gear[1]/wow");
	var w2 = getprop("/gear/gear[2]/wow");
	if (w1 == nil or w2 == nil) {
		return ((getprop("/velocities/groundspeed-kt") or 0) > 60) ? 1 : 0;
	}
	return (!w1 and !w2) ? 1 : 0;
};

var rnd = func(v) {
	return v < 0 ? -int(-v + 0.5) : int(v + 0.5);
};

var num5 = func(v) {
	if (v == nil) { return "-----"; }
	return sprintf("%5d", rnd(v));
};

# duration in minutes as hh+mm (ENDURANCE, ELAPSED) or hh:mm (ETE)
var fmt_dur = func(minutes, sep = "+") {
	if (minutes == nil or minutes < 0) { return "--" ~ sep ~ "--"; }
	var h = int(minutes / 60);
	var m = int(minutes - h * 60);
	if (h > 99) { return "--" ~ sep ~ "--"; }
	return sprintf("%02d%s%02d", h, sep, m);
};

# specific range NM/LB: below 1 without leading zero (.227)
var fmt_sr = func(v) {
	if (v == nil) { return "----"; }
	if (v >= 10) { return sprintf("%4.1f", v); }
	if (v >= 1) { return sprintf("%4.2f", v); }
	return substr(sprintf("%5.3f", v), 1);
};

# preset at power-up: weights and fuel quantity from the model.
# (In the real unit the crew enters these values on FUEL 1/5; the preset is our own
# choice.  After that the FMS, like the original, only counts down with the fuel flow.)
var fuel_reset = func {
	var pm = "/fdm/jsbsim/inertia/pointmass-weight-lbs";
	fu.basic = (getprop("/fdm/jsbsim/inertia/empty-weight-lbs") or 0) + (getprop(pm ~ "[0]") or 0);
	var pw = (getprop(pm ~ "[1]") or 0) + (getprop(pm ~ "[2]") or 0);
	fu.pax_n = rnd(pw / AVG_PAX_LB);
	fu.pax_wt = pw;
	fu.cargo = getprop(pm ~ "[3]") or 0;
	fu.zfw_man = nil;
	fu.alt = nil;
	fu.hold = nil;
	fu.extra = nil;
	fu.res_man = nil;
	var tot = getprop("/consumables/fuel/total-fuel-lbs");
	if (tot == nil) {
		tot = (getprop("/consumables/fuel/tank[0]/level-lbs") or 0) + (getprop("/consumables/fuel/tank[1]/level-lbs") or 0);
	}
	fu.fob = tot;
	fu.confirmed = 0;
	fu.used = [0, 0];
	fu.man_ff = [nil, nil];
	fu.fail = [0, 0];
	fu.low_since = [nil, nil];
	fu.last_t = nil;
	fu.airborne = 0;
	fu.seen_ground = 0;
	fu.to_time = nil;
	fu.ldg_time = nil;
	fu.utc_off = 0;
	fu.field = "";
};

# destination = last waypoint of the flight plan; distance along the flight plan to it
var dest_calc = func {
	var d = { valid: 0, id: "", dist: nil, ete: nil, eta: nil };
	var r = st.nav;
	var n = plan_size();
	if (!r.valid or n < 1) { return d; }
	var last = wp_info(n - 1);
	var to = wp_info(r.to_idx);
	if (last == nil or to == nil) { return d; }
	var dist = r.dist;
	var prev = wp_coord(to);
	for (var i = r.to_idx + 1; i < n; i += 1) {
		var info = wp_info(i);
		if (info == nil) { continue; }
		var c = wp_coord(info);
		dist = dist + prev.distance_to(c) * M2NM;
		prev = c;
	}
	d.valid = 1;
	d.id = last.ident;
	d.dist = dist;
	if (r.gs > 30) {
		d.ete = dist / r.gs * 60;
		d.eta = utc_sec() + d.ete * 60;
	}
	return d;
};

# all values of the pages FUEL 2-5 and PERF
var fuel_now = func {
	var f = {};
	f.ff1 = eng_ff(0);
	f.ff2 = eng_ff(1);
	f.ff = f.ff1 + f.ff2;
	f.ff_ok = (f.ff >= FF_MIN_PPH) ? 1 : 0;
	f.gs = st.nav.gs;
	f.fob = fu.fob;
	if (fu.zfw_man != nil) {
		f.zfw = fu.zfw_man;
	} else {
		f.zfw = fu.basic + (fu.pax_wt == nil ? 0 : fu.pax_wt) + (fu.cargo == nil ? 0 : fu.cargo);
	}
	f.gross = f.zfw + f.fob;
	if (fu.res_man != nil) {
		f.res = fu.res_man;
	} elsif (fu.alt != nil and fu.hold != nil and fu.extra != nil) {
		f.res = fu.alt + fu.hold + fu.extra;
	} else {
		f.res = nil;
	}
	f.dest = dest_calc();
	f.end_now = nil;
	f.rng_now = nil;
	f.burn = nil;
	f.fob_ovhd = nil;
	f.end_ovhd = nil;
	f.rng_ovhd = nil;
	f.gross_ovhd = nil;
	f.excess = nil;
	f.gnd_sr = nil;
	f.air_sr = nil;
	f.esad = nil;
	f.tas = getprop("/fdm/jsbsim/velocities/vtrue-kts");
	if (f.tas == nil) { f.tas = getprop("/instrumentation/airspeed-indicator/true-speed-kt"); }
	f.sat = getprop("/environment/temperature-degc");
	f.headwind = (st.nav.valid) ? st.nav.headwind : nil;
	var moving = (f.gs > 30) ? 1 : 0;
	if (f.ff_ok) {
		f.end_now = f.fob / f.ff * 60;
		if (moving) {
			f.rng_now = f.end_now / 60 * f.gs;
			f.gnd_sr = f.gs / f.ff;
			if (f.tas != nil) { f.air_sr = f.tas / f.ff; }
		}
		if (f.dest.ete != nil) {
			f.burn = f.ff * f.dest.ete / 60;
			f.fob_ovhd = f.fob - f.burn;
			f.gross_ovhd = f.gross - f.burn;
			if (f.res != nil) { f.excess = f.fob_ovhd - f.res; }
			if (f.fob_ovhd > 0) {
				f.end_ovhd = f.fob_ovhd / f.ff * 60;
				f.rng_ovhd = f.end_ovhd / 60 * f.gs;
			} else {
				f.end_ovhd = 0;
				f.rng_ovhd = 0;
			}
		}
	}
	if (moving and f.tas != nil and f.dest.dist != nil) {
		f.esad = f.dest.dist * f.tas / f.gs;
	}
	f.elapsed = nil;
	if (fu.to_time != nil) {
		var bis = (fu.ldg_time != nil) ? fu.ldg_time : utc_sec();
		var e = bis - fu.to_time;
		if (e < 0) { e = e + 86400; }
		f.elapsed = e / 60;
	}
	return f;
};

var fuel_export = func(f) {
	var p = PROP ~ "fuel/";
	setprop(p ~ "onboard-lbs", f.fob);
	setprop(p ~ "flow-pph", f.ff);
	setprop(p ~ "used-lbs[0]", fu.used[0]);
	setprop(p ~ "used-lbs[1]", fu.used[1]);
	setprop(p ~ "gross-weight-lbs", f.gross);
	setprop(p ~ "flow-fail[0]", fu.fail[0]);
	setprop(p ~ "flow-fail[1]", fu.fail[1]);
	setprop(p ~ "overhead-lbs", f.fob_ovhd == nil ? -1 : f.fob_ovhd);
	setprop(p ~ "endurance-min", f.end_now == nil ? -1 : f.end_now);
	setprop(p ~ "range-nm", f.rng_now == nil ? -1 : f.rng_now);
	setprop(p ~ "reserves-lbs", f.res == nil ? -1 : f.res);
	setprop(p ~ "destination-distance-nm", f.dest.dist == nil ? -1 : f.dest.dist);
	setprop(PROP ~ "msg/count", size(msgs_now()));
};

# fuel calculation: fuel on board = initial value minus summed-up fuel flow (like the original:
# no link to the tank gauges).  Runs twice per second in simulation time.
var fuel_tick = func {
	if (st.power != 2 or !has_power()) {
		fu.last_t = nil;
		return;
	}
	var now = sim_sec();
	var dt = (fu.last_t == nil) ? 0 : now - fu.last_t;
	fu.last_t = now;
	if (dt < 0) { dt = 0; }
	if (dt > 10) { dt = 10; }
	var air = is_airborne();
	if (air and !fu.airborne) {
		# lift-off happened during this step: take its start, as the fuel burn does (otherwise ELAPSED lags 1 s)
		fu.to_time = fu.seen_ground ? utc_sec() - dt : nil;
		if (fu.to_time != nil and fu.to_time < 0) { fu.to_time = fu.to_time + 86400; }    # lift-off just before 00:00 UTC
		fu.ldg_time = nil;
	}
	if (!air and fu.airborne) { fu.ldg_time = utc_sec(); }
	if (!air) { fu.seen_ground = 1; }
	fu.airborne = air;
	for (var i = 0; i < 2; i += 1) {
		# sensor gives nothing in flight: after FF_FAIL_SEC show FAIL and message FUEL FLOW FAIL
		if (air and sensor_ff(i) < FF_MIN_PPH) {
			if (fu.low_since[i] == nil) {
				fu.low_since[i] = now;
			} elsif (now - fu.low_since[i] >= FF_FAIL_SEC and fu.man_ff[i] == nil) {
				fu.fail[i] = 1;
			}
		} else {
			fu.low_since[i] = nil;
		}
		var burn = eng_ff(i) * dt / 3600;
		fu.used[i] = fu.used[i] + burn;
		fu.fob = fu.fob - burn;
	}
	if (fu.fob < 0) { fu.fob = 0; }
	fuel_export(fuel_now());
};

var fuel_warned = 0;
var fuel_safe_tick = func {
	var err = [];
	call(fuel_tick, [], nil, nil, err);
	if (size(err) > 0 and !fuel_warned) {
		warn("Fuel calculation", err);
		fuel_warned = 1;
	}
};

var msgs_now = func {
	var m = [];
	if (fu.fail[0] or fu.fail[1]) { append(m, "FUEL FLOW FAIL"); }
	return m;
};

# ---- FUEL 1/5 - 5/5 ----
var fuel_open = func {
	open_page("FUEL");
	fu.field = "";
	# on the ground before the first take-off and before the quantity is confirmed page 1, otherwise
	# (in flight and after landing, to see ELAPSED) page 2
	st.pg = (!fu.confirmed and !is_airborne() and fu.to_time == nil) ? 1 : 2;
};

var fuel_field = func(row, col, name, v, layer = "g") {
	if (fu.field == name) {
		puti(row, col, sprintf("%5s", st.entry));
	} else {
		put(row, col, num5(v), layer);
	}
};

var fuel_head = func(f) {
	put(1, 0, "FUELFLOW");
	put(1, 9, "LBS", "c");
	putr(1, "GS");
	put(2, 0, num5(f.ff), "g");
	put(2, 19, num5(f.gs), "g");
};

var fuel_now_ovhd = func(row, f) {
	put(row, 2, "NOW");
	put(row, 12, "OVHD");
	if (f.dest.valid) { putr(row, f.dest.id, "g"); }
};

var fuel_draw = func {
	if (st.pg > 5) { st.pg = 1; }
	if (st.pg < 1) { st.pg = 5; }
	title("FUEL", st.pg, 5);
	var f = fuel_now();
	if (st.pg == 1) {
		put(1, 0, "BASIC WT");
		put(1, 9, "LBS", "c");
		putr(1, "ALTERNATE");
		put(2, 0, num5(fu.basic), "g");
		fuel_field(2, 19, "ALT", fu.alt);
		if (fu.field == "PAX") {
			put(3, 0, "PAX(");
			puti(3, 4, sprintf("%3s", st.entry));
			put(3, 7, sprintf(")@%d", AVG_PAX_LB));
		} elsif (fu.pax_n != nil) {
			put(3, 0, sprintf("PAX(%d)@%d", fu.pax_n, AVG_PAX_LB));
		} else {
			put(3, 0, "PAX");
		}
		putr(3, "HOLD");
		put(4, 0, num5(fu.pax_wt), "g");
		fuel_field(4, 19, "HOLD", fu.hold);
		put(5, 0, "CARGO");
		putr(5, "EXTRA");
		fuel_field(6, 0, "CARGO", fu.cargo);
		fuel_field(6, 19, "EXTRA", fu.extra);
		put(7, 0, "ZFW");
		putr(7, "TOTAL RESRVS");
		fuel_field(8, 0, "ZFW", f.zfw);
		fuel_field(8, 19, "RES", f.res);
		put(9, 0, "GROSS WT");
		putr(9, "FUEL ONBOARD");
		put(10, 0, num5(f.gross), "g");
		fuel_field(10, 19, "FOB", f.fob, fu.confirmed ? "g" : "a");
	} elsif (st.pg == 2) {
		fuel_head(f);
		put(3, 0, "T/O");
		put(3, 4, fmt_utc(fu.to_time), "g");
		put(3, 10, "ELAPSED");
		put(3, 19, fmt_dur(f.elapsed), "g");
		put(4, 0, "TO");
		if (f.dest.valid) {
			put(4, 3, pad(f.dest.id, 5), "g");
			put(4, 10, fmt_dur(f.dest.ete, ":"), "g");
			put(4, 18, sprintf("%4dNM", rnd(f.dest.dist)), "g");
		} else {
			put(4, 3, "-----", "g");
		}
		put(5, 0, "ETA UTC");
		put(5, 10, fmt_utc(f.dest.eta), "g");
		if (fu.field == "UTC") {
			puti(6, 0, sprintf("%3s", st.entry));
		} else {
			put(6, 0, sprintf("%3d", fu.utc_off), "g");
		}
		put(6, 4, "LCL");
		put(6, 10, fmt_utc(f.dest.eta == nil ? nil : f.dest.eta + fu.utc_off * 3600 + 86400), "g");
		fuel_now_ovhd(7, f);
		put(8, 0, num5(f.fob), "g");
		put(8, 7, "FUEL ONBRD");
		put(8, 19, num5(f.fob_ovhd), "g");
		put(9, 0, fmt_dur(f.end_now), "g");
		put(9, 7, "ENDURANCE");
		put(9, 19, fmt_dur(f.end_ovhd), "g");
		put(10, 0, num5(f.rng_now), "g");
		put(10, 7, "RANGE");
		put(10, 19, num5(f.rng_ovhd), "g");
	} elsif (st.pg == 3) {
		# line layout of this page: own choice (documented is only "current fuel summary")
		fuel_head(f);
		put(4, 0, "FUEL ONBRD");
		put(4, 19, num5(f.fob), "g");
		put(5, 0, "REQUIRED");
		put(5, 19, num5(f.burn), "g");
		put(6, 0, "OVHD");
		if (f.dest.valid) { put(6, 5, f.dest.id, "g"); }
		put(6, 19, num5(f.fob_ovhd), "g");
		put(7, 0, "RESERVES");
		put(7, 19, num5(f.res), "g");
		put(8, 0, "EXCESS");
		put(8, 19, num5(f.excess), (f.excess != nil and f.excess < 0) ? "a" : "g");
	} elsif (st.pg == 4) {
		# line layout: own choice (documented: weights, specific range)
		fuel_now_ovhd(1, f);
		put(2, 0, num5(f.gross), "g");
		put(2, 7, "GROSS WT");
		put(2, 19, num5(f.gross_ovhd), "g");
		put(4, 0, "GND NM/LB");
		put(4, 20, fmt_sr(f.gnd_sr), "g");
		put(5, 0, "AIR NM/LB");
		put(5, 20, fmt_sr(f.air_sr), "g");
		put(7, 0, "TAS");
		put(7, 4, f.tas == nil ? " ---" : sprintf("%4d", rnd(f.tas)), "g");
		if (f.headwind != nil) {
			put(7, 10, f.headwind >= 0 ? "HEADWIND" : "TAILWIND");
			put(7, 20, sprintf("%4d", rnd(absf(f.headwind))), "g");
		}
	} else {
		# line layout: own choice (documented: fuel flow per engine, manual entry, FAIL, USED)
		put(1, 0, "FUEL FLOW");
		put(1, 10, "LBS", "c");
		putr(1, "USED");
		for (var i = 0; i < 2; i += 1) {
			var row = 2 + 2 * i;
			put(row, 0, "ENG " ~ (i + 1));
			if (fu.field == "FF" ~ (i + 1)) {
				puti(row, 6, sprintf("%5s", st.entry));
			} elsif (fu.man_ff[i] != nil) {
				put(row, 6, num5(fu.man_ff[i]), "c");
			} elsif (fu.fail[i]) {
				put(row, 6, " FAIL", "a");
			} else {
				put(row, 6, num5(sensor_ff(i)), "g");
			}
			fuel_field(row, 19, "USED" ~ (i + 1), fu.used[i]);
		}
		put(6, 0, "TOTAL");
		put(6, 6, num5(f.ff), "g");
		put(6, 19, num5(fu.used[0] + fu.used[1]), "g");
	}
};

# ENTER on a field of the FUEL pages: take the value, cursor moves on
var fuel_enter = func {
	var v = (st.entry != "") ? num(st.entry) : nil;
	var f = fu.field;
	var next = "";
	if (f == "PAX") {
		if (v != nil) {
			fu.pax_n = v;
			fu.pax_wt = v * AVG_PAX_LB;
			fu.zfw_man = nil;
			if (fu.cargo == nil) { fu.cargo = 0; }
		}
		next = "CARGO";
	} elsif (f == "CARGO") {
		if (v != nil) {
			fu.cargo = v;
			fu.zfw_man = nil;
			if (fu.pax_wt == nil) { fu.pax_wt = 0; fu.pax_n = 0; }
		}
		next = "FOB";
	} elsif (f == "ZFW") {
		if (v != nil) {
			# direct entry: PAX and CARGO not used
			fu.zfw_man = v;
			fu.pax_n = nil;
			fu.pax_wt = nil;
			fu.cargo = nil;
		}
		next = "FOB";
	} elsif (f == "FOB") {
		if (v != nil) { fu.fob = v; }
		fu.confirmed = 1;
	} elsif (f == "ALT") {
		if (v != nil) { fu.alt = v; fu.res_man = nil; }
		next = "HOLD";
	} elsif (f == "HOLD") {
		if (v != nil) { fu.hold = v; fu.res_man = nil; }
		next = "EXTRA";
	} elsif (f == "EXTRA") {
		if (v != nil) { fu.extra = v; fu.res_man = nil; }
	} elsif (f == "RES") {
		if (v != nil) {
			fu.res_man = v;
			fu.alt = nil;
			fu.hold = nil;
			fu.extra = nil;
		}
	} elsif (f == "UTC") {
		if (v != nil and v >= -12 and v <= 14) { fu.utc_off = v; }
	} elsif (f == "FF1" or f == "FF2") {
		var i = (f == "FF1") ? 0 : 1;
		if (v != nil) {
			fu.man_ff[i] = v;              # manual entry (e.g. 0 for the failed engine)
		} else {
			fu.man_ff[i] = nil;            # no entry: back to the sensor
			fu.low_since[i] = nil;
		}
		fu.fail[i] = 0;
	} elsif (f == "USED1" or f == "USED2") {
		if (v != nil) { fu.used[(f == "USED1") ? 0 : 1] = v; }
	}
	fu.field = next;
	st.entry = "";
};

var fuel_key = func(k) {
	if (k == "NEXT" or k == "FUEL") {
		st.pg = (st.pg >= 5) ? 1 : st.pg + 1;
		fu.field = "";
		st.entry = "";
	} elsif (k == "PREV") {
		st.pg = (st.pg <= 1) ? 5 : st.pg - 1;
		fu.field = "";
		st.entry = "";
	} elsif (k == "BACK") {
		if (size(st.entry) > 0) {
			st.entry = substr(st.entry, 0, size(st.entry) - 1);
		}
	} elsif (k == "ENTER") {
		if (fu.field != "") { fuel_enter(); }
	} elsif (k == "PM") {
		if (fu.field == "UTC") {
			if (size(st.entry) > 0 and substr(st.entry, 0, 1) == "-") {
				st.entry = substr(st.entry, 1);
			} else {
				st.entry = "-" ~ st.entry;
			}
		}
	} elsif (size(k) == 1) {
		var lim = (fu.field == "PAX" or fu.field == "UTC") ? 3 : 5;
		if (fu.field != "" and only_digits(k) and size(st.entry) < lim) {
			st.entry = st.entry ~ k;
		}
	} else {
		var name = "";
		if (st.pg == 1) {
			if (k == "L2") { name = "PAX"; }
			elsif (k == "L3") { name = "CARGO"; }
			elsif (k == "L4") { name = "ZFW"; }
			elsif (k == "R1") { name = "ALT"; }
			elsif (k == "R2") { name = "HOLD"; }
			elsif (k == "R3") { name = "EXTRA"; }
			elsif (k == "R4") { name = "RES"; }
			elsif (k == "R5") { name = "FOB"; }
		} elsif (st.pg == 2) {
			if (k == "L3") { name = "UTC"; }
		} elsif (st.pg == 5) {
			if (k == "L1") { name = "FF1"; }
			elsif (k == "L2") { name = "FF2"; }
			elsif (k == "R1") { name = "USED1"; }
			elsif (k == "R2") { name = "USED2"; }
		}
		if (name != "") {
			# same line key again: cursor away, nothing changed
			fu.field = (fu.field == name) ? "" : name;
			st.entry = "";
		}
	}
};

# ---- PERF 1/1 (summary, no entries) ----
var perf_draw = func {
	title("PERF", 1, 1);
	var f = fuel_now();
	put(1, 0, "GS");
	put(1, 5, sprintf("%4d", rnd(f.gs)), "g");
	if (f.headwind != nil) {
		put(1, 11, f.headwind >= 0 ? "HEADWIND" : "TAILWIND");      # two blanks after the value, as on FUEL 4/5
		put(1, 20, sprintf("%4d", rnd(absf(f.headwind))), "g");
	}
	put(2, 0, "ESAD");
	put(2, 5, f.esad == nil ? " ---" : sprintf("%4d", rnd(f.esad)), "g");
	put(2, 10, "TEMP");
	if (f.sat != nil) { put(2, 20, sprintf("%4d", rnd(f.sat)), "g"); }
	put(3, 0, "DIST");
	put(3, 5, f.dest.dist == nil ? " ---" : sprintf("%4d", rnd(f.dest.dist)), "g");
	put(3, 10, "GND NM/LB");
	put(3, 20, fmt_sr(f.gnd_sr), "g");
	put(4, 0, "ETE");
	put(4, 4, fmt_dur(f.dest.ete, ":"), "g");
	put(4, 10, "AIR NM/LB");
	put(4, 20, fmt_sr(f.air_sr), "g");
	put(5, 4, "ETA");
	put(5, 8, fmt_utc(f.dest.eta == nil ? nil : f.dest.eta + fu.utc_off * 3600 + 86400), "g");
	put(5, 15, "LCL");
	fuel_now_ovhd(6, f);
	put(7, 0, num5(f.gross), "g");
	put(7, 7, "WT");
	put(7, 15, "WT");
	put(7, 19, num5(f.gross_ovhd), "g");
	put(8, 0, num5(f.fob), "g");
	put(8, 7, "FUEL ONBRD");
	put(8, 19, num5(f.fob_ovhd), "g");
	put(9, 0, fmt_dur(f.end_now), "g");
	put(9, 7, "ENDURANCE");
	put(9, 19, fmt_dur(f.end_ovhd), "g");
	put(10, 0, num5(f.rng_now), "g");
	put(10, 7, "RANGE");
	put(10, 19, num5(f.rng_ovhd), "g");
};

var perf_key = func(k) {
};

# ---- LIST: select a waypoint from a list around the present position (from FPL or DTO) ----
var LIST_TITLES = { APT: "APTS", VOR: "VORS", NDB: "NDBS", INT: "INTS", FPLAN: "FPLAN" };

var list_build = func(kind) {
	var res = [];
	var pos = geo.aircraft_position();
	var add = func(g, k, ident, name, lat, lon, idx) {
		var c = geo.Coord.new().set_latlon(lat, lon);
		append(res, {
			ghost: g, kind: k, ident: ident, name: name, lat: lat, lon: lon,
			dist: pos.distance_to(c) * M2NM, brg: pos.course_to(c), plan_idx: idx
		});
	};
	if (kind == "FPLAN") {
		var n = plan_size();
		for (var i = 0; i < n and size(res) < LIST_MAX; i += 1) {
			var info = wp_info(i);
			if (info != nil) { add(nil, "WPT", info.ident, "", info.lat, info.lon, i); }
		}
		return res;
	}
	var err = [];
	var found = nil;
	var k = "WPT";
	if (kind == "APT") {
		k = "APT";
		found = call(func { return findAirportsWithinRange(LIST_RANGE_APT); }, [], nil, nil, err);
	} elsif (kind == "VOR") {
		k = "VOR";
		found = call(func { return findNavaidsWithinRange(LIST_RANGE_NAV, "vor"); }, [], nil, nil, err);
	} elsif (kind == "NDB") {
		k = "NDB";
		found = call(func { return findNavaidsWithinRange(LIST_RANGE_NAV, "ndb"); }, [], nil, nil, err);
	} else {
		found = call(func { return findNavaidsWithinRange(LIST_RANGE_INT, "fix"); }, [], nil, nil, err);
	}
	if (size(err) > 0 or found == nil) { return res; }
	foreach (var g; found) {
		var ident = g.id;
		if (ident == nil or ident == "" or size(ident) > MAX_ENTRY) { continue; }
		var nm = "";
		if (kind != "INT" and g.name != nil) { nm = g.name; }
		add(g, k, ident, nm, g.lat, g.lon, -1);
	}
	var sorted = sort(res, func(a, b) { return a.dist < b.dist ? -1 : (a.dist > b.dist ? 1 : 0); });
	var out = [];
	for (var i = 0; i < size(sorted) and i < LIST_MAX; i += 1) {
		append(out, sorted[i]);
	}
	return out;
};

var list_set = func(kind) {
	ls.kind = kind;
	ls.items = list_build(kind);
	ls.pg = 1;
	ls.entry = "";
};

var list_pages = func {
	var p = int((size(ls.items) + LIST_PER_PAGE - 1) / LIST_PER_PAGE);
	return p < 1 ? 1 : p;
};

# LIST only works when a waypoint is to be entered: FPL with cursor or DTO
var list_open = func {
	if (st.page == "FPL" and st.cursor >= 0) {
		st.pend = { kind: "FPL", index: st.cursor };
	} elsif (st.page == "DTO") {
		st.pend = { kind: "DTO" };
	} else {
		return;
	}
	list_set("VOR");
	st.note = "";
	st.page = "LIST";
	mainpage.setValue("LIST");
};

var list_draw = func {
	var total = list_pages();
	if (ls.pg > total) { ls.pg = total; }
	if (ls.pg < 1) { ls.pg = 1; }
	title("LIST", ls.pg, total);
	put(1, 7, LIST_TITLES[ls.kind]);
	put(1, 16, "#", "a");
	puti(1, 17, sprintf("%2s", ls.entry));
	put(2, 0, "<APT");
	put(4, 0, "<NDB");
	put(6, 0, "<INT");
	put(8, 0, "<FPLAN");
	putr(2, "VOR>");
	putr(10, "RTN>");
	for (var s = 0; s < LIST_PER_PAGE; s += 1) {
		var i = (ls.pg - 1) * LIST_PER_PAGE + s;
		if (i >= size(ls.items)) { break; }
		var it = ls.items[i];
		put(2 + s, 7, sprintf("%2d", i + 1));
		put(2 + s, 10, pad(it.ident, 5), "g");
		put(2 + s, 15, sprintf("%4d", rnd(it.dist)), "g");
	}
	var note = note_now();
	if (note != "") { put(9, 7, note, "a"); }
};

# take the selected entry: FPL = insert at the cursor, DTO = direct to it
var list_accept = func(it) {
	if (st.pend.kind == "DTO") {
		var i = it.plan_idx;
		if (i >= 0) {
			var info = wp_info(i);
			if (info == nil or info.ident != it.ident) { i = -1; }
		}
		if (i < 0) { i = find_in_plan(it.ident); }
		if (i >= 0) {
			wpt_back();
			st.entry = "";
			do_dto(i);
			return;
		}
	}
	accept_cand(it);
};

var list_key = func(k) {
	if (k == "NEXT" or k == "LIST") {
		ls.pg = (ls.pg >= list_pages()) ? 1 : ls.pg + 1;
	} elsif (k == "PREV") {
		ls.pg = (ls.pg <= 1) ? list_pages() : ls.pg - 1;
	} elsif (k == "L1") {
		list_set("APT");
	} elsif (k == "L2") {
		list_set("NDB");
	} elsif (k == "L3") {
		list_set("INT");
	} elsif (k == "L4") {
		list_set("FPLAN");
	} elsif (k == "R1") {
		list_set("VOR");
	} elsif (k == "R5") {
		wpt_back();
	} elsif (k == "BACK") {
		if (size(ls.entry) > 0) {
			ls.entry = substr(ls.entry, 0, size(ls.entry) - 1);
		}
	} elsif (k == "ENTER") {
		if (ls.entry != "") {
			var i = num(ls.entry) - 1;
			ls.entry = "";
			if (i >= 0 and i < size(ls.items)) {
				list_accept(ls.items[i]);
			} else {
				set_note("INVALID NUMBER");
			}
		}
	} elsif (size(k) == 1) {
		if (only_digits(k) and size(ls.entry) < 2) {
			ls.entry = ls.entry ~ k;
		}
	}
};

# ---- Menu of the ON/OFF DIM key (over the right half of the screen) ----
var dim_draw = func {
	putr(2, "    BRIGHT>");
	putr(4, "       DIM>");
	putr(6, "    CANCEL>");
	putr(8, "   DISPLAY>");
	putr(10, "  OFF/STBY>");
};

var dim_key = func(k) {
	if (k == "R1") {
		st.bright = (st.bright >= 0.95) ? 1.0 : st.bright + 0.15;
		apply_brightness();
	} elsif (k == "R2") {
		st.bright = (st.bright <= 0.45) ? 0.4 : st.bright - 0.15;
		apply_brightness();
	} elsif (k == "R5") {
		st.dim_menu = 0;
		onoff.setBoolValue(0);
	} elsif (k != "R4") {
		st.dim_menu = 0;
	}
};

var PAGES = {
	INIT: { draw: init_draw, key: init_key },
	DATA: { draw: data_draw, key: data_key },
	MSG: { draw: msg_draw, key: msg_key },
	NAV: { draw: nav_draw, key: nav_key },
	FPL: { draw: fpl_draw, key: fpl_key },
	FPLMENU: { draw: fplmenu_draw, key: fplmenu_key },
	WPT: { draw: wpt_draw, key: wpt_key },
	DTO: { draw: dto_draw, key: dto_key },
	FUEL: { draw: fuel_draw, key: fuel_key },
	PERF: { draw: perf_draw, key: perf_key },
	LIST: { draw: list_draw, key: list_key }
};

# ---------------------------------------------------------------------------------------
# On/off, drawing, keys
# ---------------------------------------------------------------------------------------
var has_power = func {
	return (getprop("/systems/electrical/DC/lmain-bus/volts") or 0) >= 10;
};

var selftest_timer = maketimer(3, func {
	if (st.power != 1) { return; }
	st.power = 2;
	st.init_done = 0;
	fuel_reset();
	var a = nearest_airport();
	st.init_id = (a != nil) ? a.id : "";
	open_page("INIT");
	st.prev = "NAV";
	redraw();
});
selftest_timer.singleShot = 1;

var power_on = func {
	if (st.power != 0) { return; }
	st.power = 1;
	st.page = "OFF";
	st.dim_menu = 0;
	mainpage.setValue("STARTUP");
	selftest_timer.restart(3);
	redraw();
};

var power_off = func {
	st.power = 0;
	st.page = "OFF";
	st.dim_menu = 0;
	st.entry = "";
	st.cursor = -1;
	selftest_timer.stop();
	mainpage.setValue("STARTUP");
	steer_off();
	redraw();
};

var redraw = func {
	if (grp_main == nil) { return; }
	var powered = has_power();
	if (st.power == 1 and powered) {
		grp_startup.show();
		grp_main.hide();
		return;
	}
	grp_startup.hide();
	if (st.power != 2 or !powered or PAGES[st.page] == nil) {
		grp_main.hide();
		return;
	}
	grp_main.show();
	clear_screen();
	PAGES[st.page].draw();
	if (st.dim_menu) { dim_draw(); }
	setprop(PROP ~ "entry", st.entry);
	setprop(PROP ~ "cursor-line", st.cursor);
	flush();
};

# Compute navigation, sequence, output values and steering
var nav_tick = func {
	if (st.power == 2 and has_power()) {
		track_current();
		dto_follow();
		st.nav = nav_calc();
		var vorher = to_index();
		sequence_check(st.nav);
		if (to_index() != vorher) {
			# continue at once with the new leg, otherwise the autopilot keeps steering along the old one
			# until the next cycle
			track_current();
			st.nav = nav_calc();
		}
		nav_export(st.nav);
		steer_export(st.nav);
	} else {
		steer_off();
	}
};

# An error in the computation must not leave the autopilot on an old desired track:
# withdraw the steering then (the autopilot falls back to its previous behaviour).
var steer_tick = func {
	var err = [];
	call(nav_tick, [], nil, nil, err);
	if (size(err) > 0) {
		steer_off();
		if (!st.steer_warned) {
			warn("Steering", err);
			st.steer_warned = 1;
		}
	}
};

var update = func {
	steer_tick();
	fuel_safe_tick();       # stage 4: own error catching, does not touch the steering
	redraw();
};

var update_timer = maketimer(0.5, update);
var steer_timer = maketimer(0.2, steer_tick);    # steering five times per second

# Key press.  Names: L1-L5, R1-R5, DATA NAV VNAV DTO LIST FUEL FPL PERF TUNE MENU,
# PREV NEXT BACK ENTER MSG ONOFF PM (= sign key), letters A-Z, digits 0-9
var key = func(k) {
	if (k == nil) { return; }
	k = "" ~ k;
	if (k == "") { return; }
	if (k == "ONOFF") {
		if (st.power == 0) {
			onoff.setBoolValue(1);
		} elsif (st.power == 2) {
			st.dim_menu = !st.dim_menu;
			redraw();
		}
		return;
	}
	if (st.power != 2 or !has_power()) { return; }
	if (st.dim_menu) {
		dim_key(k);
		redraw();
		return;
	}
	if (k == "NAV" and st.page != "NAV") {
		open_page("NAV");
	} elsif (k == "FPL" and st.page != "FPL" and st.page != "FPLMENU") {
		fpl_open();
	} elsif (k == "DTO" and st.page != "DTO") {
		dto_open();
	} elsif (k == "DATA") {
		if (st.page != "DATA") { open_page("DATA"); }
	} elsif (k == "MSG") {
		if (st.page != "MSG") { open_page("MSG"); }
	} elsif (k == "FUEL" and st.page != "FUEL") {
		fuel_open();
	} elsif (k == "PERF") {
		if (st.page != "PERF") { open_page("PERF"); }
	} elsif (k == "LIST" and st.page != "LIST") {
		list_open();
	} elsif (k == "VNAV" or k == "TUNE") {
		# not built (see head of the file): key has no effect
	} elsif (PAGES[st.page] != nil) {
		PAGES[st.page].key(k);
	}
	update();
};

# previous names (old bindings)
var nextPage = func {
	key("NEXT");
};

var previousPage = func {
	key("PREV");
};

# ---------------------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------------------
var build = func {
	if (FMS_display != nil) { return; }
	FMS_display = canvas.new({
		"name": "FMS",
		"size": [1024, 638],
		"view": [1024, 638],
		"mipmapping": 1
	});
	FMS_display.addPlacement({ "node": "FMS.screen" });
	FMS_display.addPlacement({ "node": "FMS.screen", "texture": "emissive" });   # next: glows (2024.1: no texture of this name)
	FMS_display.setColorBackground(0, 0, 0, 1);

	grp_startup = FMS_display.createGroup();
	grp_main = FMS_display.createGroup();

	var font_mapper = func(family, weight) {
		return "BoeingCDU-Large.ttf";
	};
	canvas.parsesvg(grp_startup, "Aircraft/DHC-8/Models/Cockpit/Instruments/FMS/FMS_startup.svg", { "font-mapper": font_mapper });

	cur_el = grp_main.createChild("path", "cursor");
	cur_el.setColorFill(1, 1, 1);
	cur_el.setStrokeLineWidth(0);
	cur_el.setVisible(0);

	foreach (var l; LAYERS) {
		txt[l] = [];
		buf[l] = [];
		shown[l] = [];
		for (var r = 0; r < ROWS; r += 1) {
			var t = grp_main.createChild("text", "row" ~ r ~ l);
			t.setFont(FONT);
			t.setFontSize(FONT_SIZE);
			t.setAlignment("left-baseline");
			t.setTranslation(X0, Y0 + r * ROW_H);
			t.setText("");
			append(txt[l], t);
			append(buf[l], BLANK);
			append(shown[l], BLANK);
		}
	}
	for (var r = 0; r < ROWS; r += 1) {
		append(plain, BLANK);
		append(line_nodes, props.globals.initNode(PROP ~ "screen/line[" ~ r ~ "]", "", "STRING"));
	}
	apply_brightness();
	grp_startup.hide();
	grp_main.hide();

	if (onoff.getBoolValue()) { power_on(); }
	update_timer.start();
	steer_timer.start();
};

setlistener("sim/signals/fdm-initialized", func {
	build();
});

var showFMS = func {
	var dlg = canvas.Window.new([512, 319], "dialog").set("resize", 1);
	dlg.setCanvas(FMS_display);
};

setlistener(onoff, func(n) {
	if (n.getBoolValue()) {
		power_on();
	} else {
		power_off();
	}
}, 0, 0);

# Control via properties (telnet, tests):
#   inputs/key  = one key name              (e.g. FPL, L2, ENTER)
#   inputs/text = character string, one key per character (e.g. EDDP)
setlistener(key_node, func(n) {
	var k = n.getValue();
	if (k == nil or k == "") { return; }
	n.setValue("");
	key(k);
}, 0, 0);

setlistener(text_node, func(n) {
	var s = n.getValue();
	if (s == nil or s == "") { return; }
	n.setValue("");
	for (var i = 0; i < size(s); i += 1) {
		key(substr(s, i, 1));
	}
}, 0, 0);
