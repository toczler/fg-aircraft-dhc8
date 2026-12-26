# DHC-8-400 takeoff and landing speeds
# Source: "DASH 8 - Q400 Takeoff & Landing Data Cards", 12 Dec 2012 (https://studfile.net/preview/14187880/),
# values taken from the Airplane Flight Manual, rounded up, no icing. For simulation only.
# The card of 26 000 kg is left out (V2 for flaps 5 is damaged in the copy); values between cards are interpolated.
#
# Interface: dialog "vspeeds-400" (menu V-Speeds) and properties
#   /instrumentation/vspeeds/request = takeoff | landing-15 | landing-35 | clear   (for scripts)
#   /instrumentation/vspeeds/callouts (bool)

var V = "/instrumentation/vspeeds/";
var BUG = "/instrumentation/PFD/ias-bugs/";

# kg, then V1=VR, V2, VFRI for flaps 15/10/5, VCLIMB, VREF for flaps 35/15
var CARDS = [
	[18000, [100, 104, 108], [105, 110, 115], [107, 110, 116], 130, [101, 105]],
	[18500, [100, 104, 108], [105, 110, 115], [107, 110, 117], 130, [101, 105]],
	[19000, [100, 104, 108], [105, 110, 114], [107, 110, 118], 130, [101, 105]],
	[20000, [100, 104, 108], [104, 109, 114], [109, 112, 120], 131, [102, 107]],
	[20500, [100, 104, 108], [104, 109, 113], [110, 114, 122], 133, [103, 108]],
	[21500, [100, 104, 111], [103, 108, 116], [113, 117, 125], 135, [106, 110]],
	[22000, [101, 104, 113], [104, 109, 117], [115, 118, 126], 137, [107, 112]],
	[23000, [104, 107, 116], [107, 111, 120], [117, 121, 129], 140, [109, 114]],
	[23500, [105, 109, 117], [108, 112, 121], [119, 122, 130], 142, [110, 115]],
	[24500, [108, 112, 120], [110, 114, 124], [121, 125, 133], 145, [113, 118]],
	[25000, [109, 113, 122], [111, 116, 125], [123, 126, 134], 146, [114, 119]],
	[26500, [113, 117, 126], [115, 119, 129], [125, 130, 138], 150, [117, 123]],
	[27500, [116, 120, 129], [117, 121, 131], [129, 133, 141], 153, [119, 125]],
	[28000, [117, 121, 131], [118, 122, 132], [130, 134, 142], 155, [120, 126]],
	[28998, [119, 124, 134], [120, 125, 135], [132, 136, 145], 157, [122, 130]],
];

# value for the weight; below the lightest card its values, always rounded up (as on the cards)
var lookup = func(kg, get) {
	if (kg <= CARDS[0][0]) return get(CARDS[0]);
	for (var i = 1; i < size(CARDS); i += 1) {
		if (kg <= CARDS[i][0]) {
			var a = CARDS[i-1]; var b = CARDS[i];
			var x = get(a) + (get(b) - get(a)) * (kg - a[0]) / (b[0] - a[0]);
			return math.ceil(x - 0.001);
		}
	}
	return get(CARDS[size(CARDS) - 1]);
};

# selected flaps -> column 0/1/2 (15/10/5), nil = no takeoff setting
var flap_column = func {
	var f = getprop("/controls/flight/flaps") or 0;
	if (math.abs(f - 0.429) < 0.03) return 0;
	if (math.abs(f - 0.286) < 0.03) return 1;
	if (math.abs(f - 0.143) < 0.03) return 2;
	return nil;
};

var weight_kg = func { return (getprop("/fdm/jsbsim/inertia/weight-lbs") or 0) * 0.45359237; };

var update = func {
	var kg = weight_kg();
	var c = flap_column();
	setprop(V ~ "text/weight", sprintf("%d kg", math.round(kg, 10)));
	setprop(V ~ "text/flaps", c == nil ? "select 5, 10 or 15" : ["15", "10", "5"][c]);
	if (c == nil) {
		foreach (var k; ["v1", "v2", "vfri"]) setprop(V ~ "text/" ~ k, "---");
	} else {
		var vr = lookup(kg, func(t) t[1][c]);
		setprop(V ~ "text/v1", sprintf("%d", vr));
		setprop(V ~ "text/v2", sprintf("%d", lookup(kg, func(t) t[2][c])));
		setprop(V ~ "text/vfri", sprintf("%d", lookup(kg, func(t) t[3][c])));
	}
	setprop(V ~ "text/vclimb", sprintf("%d", lookup(kg, func(t) t[4])));
	setprop(V ~ "text/vref35", sprintf("%d", lookup(kg, func(t) t[5][0])));
	setprop(V ~ "text/vref15", sprintf("%d", lookup(kg, func(t) t[5][1])));
	setprop(V ~ "text/note", kg > 29000 ? "Above maximum takeoff mass (28 998 kg)!" : "AFM data card 2012, no icing");
};

var clear_marks = func {
	foreach (var k; ["v1", "vr", "v2"]) setprop(BUG ~ k, 0);
	callout.stop();
};

var takeoff = func {
	var c = flap_column();
	if (c == nil) { gui.popupTip("V-Speeds: select flaps 5, 10 or 15 first", 4); return; }
	var kg = weight_kg();
	var vr = lookup(kg, func(t) t[1][c]);
	setprop(BUG ~ "v1", vr);
	setprop(BUG ~ "vr", vr);
	setprop(BUG ~ "v2", lookup(kg, func(t) t[2][c]));
	setprop(BUG ~ "bug1", lookup(kg, func(t) t[3][c]));      # solid: flap retraction
	setprop(BUG ~ "bug2", lookup(kg, func(t) t[4]));         # open: climb
	stage = 0;
	callout.start();
};

var landing = func(flaps) {
	var kg = weight_kg();
	clear_marks();
	setprop(BUG ~ "bug1", lookup(kg, func(t) t[5][flaps == 35 ? 0 : 1]));   # solid: VREF
	setprop(BUG ~ "bug2", lookup(kg, func(t) t[3][0]));                     # open: flap retraction after a go-around
};

var clear = func {
	clear_marks();
	setprop(BUG ~ "bug1", 0);
	setprop(BUG ~ "bug2", 0);
};

# Callouts of the pilot monitoring, once per takeoff: text, and speech if FlightGear's voices are switched on
var stage = 0;
var say = func(t) {
	if (getprop(V ~ "callouts")) setprop("/sim/messages/copilot", t);
};
var callout = maketimer(0.1, func {
	var ias = getprop("/instrumentation/airspeed-indicator/indicated-speed-kt") or 0;
	var ground = getprop("/gear/gear[1]/wow") or getprop("/gear/gear[2]/wow");
	var v1 = getprop(BUG ~ "v1") or 0;
	if (v1 == 0) { callout.stop(); return; }
	if (stage == 0 and ground and ias >= v1) {
		say(getprop(BUG ~ "vr") > v1 ? "V1" : "V1, rotate");
		stage = getprop(BUG ~ "vr") > v1 ? 1 : 2;
	} elsif (stage == 1 and ias >= getprop(BUG ~ "vr")) {
		say("Rotate");
		stage = 2;
	} elsif (stage == 2 and ias >= getprop(BUG ~ "v2")) {
		say("V2");
		callout.stop();
	} elsif (stage > 0 and ground and ias < 40) {
		stage = 0;                                       # rejected takeoff: ready again
	}
});

foreach (var k; ["v1", "vr", "v2"]) props.globals.initNode(BUG ~ k, 0, "DOUBLE");
props.globals.initNode(V ~ "callouts", 1, "BOOL");
props.globals.initNode(V ~ "request", "", "STRING");
var dialog_timer = maketimer(1, update);
update();

setlistener(V ~ "request", func(n) {
	var r = n.getValue();
	if (r == "takeoff") takeoff();
	elsif (r == "landing-15") landing(15);
	elsif (r == "landing-35") landing(35);
	elsif (r == "clear") clear();
}, 0, 1);
