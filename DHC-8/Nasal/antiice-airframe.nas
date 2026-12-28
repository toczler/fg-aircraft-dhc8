# Airframe de-ice boots (all variants) and Q400 propeller de-ice
#
# After the Q400 manual (smartcockpit.com, Ice & Rain Protection, table 12.11-1):
#  - AIRFRAME MODE SELECT  controls/anti-ice/airframe-auto  0 OFF, 1 SLOW, 2 FAST
#    six boot groups inflate one after the other for 6 s each, then a dwell of
#    24 s (FAST, 1 minute cycle) or 144 s (SLOW, 3 minute cycle)
#  - AIRFRAME MANUAL SELECT controls/anti-ice/airframe-manual  0/1 OFF, 2..7 = boot group 1..6,
#    the group stays inflated while the knob is in that detent (mode select OFF)
#  - boots are inflated with engine bleed air; a green boot light comes on with pressure,
#    DEICE PRESS caution if a group is selected but there is no pressure
#  - Q400 PROPS selector controls/anti-ice/prop-threshold  < 0 TEST, 0 OFF, > 0 ON:
#    ON heats one propeller after the other below +5 degC, TEST heats each one for 5 s
# Simplified: no ice accretion model; the boots and heaters only drive lights and the caution.
#
# Output: systems/anti-ice/boot[1..6]/inflated, systems/anti-ice/deice-press-caution,
#         Q400: systems/anti-ice/prop-left/state, systems/anti-ice/prop-right/state

var ai = props.globals.getNode("systems/anti-ice", 1);
var mode   = props.globals.initNode("controls/anti-ice/airframe-auto", 0, "INT");
var manual = props.globals.initNode("controls/anti-ice/airframe-manual", 0, "INT");
var boot = [nil];
for (var k = 1; k <= 6; k += 1) append(boot, ai.initNode("boot[" ~ k ~ "]/inflated", 0, "BOOL"));
var press_caut = ai.initNode("deice-press-caution", 0, "BOOL");
var is_q400 = func { return getprop("sim/aero") == "dhc-8-400-jsb"; }

var STEP = 6;
var cycle_t = 0;          # time inside the automatic cycle
var no_press_t = 0;
var DT = 0.5;

var pressure = func {
	return getprop("engines/engine[0]/running") or getprop("engines/engine[1]/running");
}

var prop_t = 0;
var prop_test_t = -1;
var update = func {
	var m = mode.getValue();
	var man = manual.getValue();
	var cmd = 0;                       # selected boot group 1..6, 0 = none
	if (man >= 2 and man <= 7) {
		cmd = man - 1;
		cycle_t = 0;
	} elsif (m == 1 or m == 2) {
		var dwell = (m == 2) ? 24 : 144;
		cycle_t += DT;
		if (cycle_t >= 6 * STEP + dwell) cycle_t = 0;
		if (cycle_t < 6 * STEP) cmd = int(cycle_t / STEP) + 1;
	} else {
		cycle_t = 0;
	}
	var p = pressure();
	for (var k = 1; k <= 6; k += 1) boot[k].setBoolValue(p and cmd == k);
	no_press_t = (cmd > 0 and !p) ? no_press_t + DT : 0;
	press_caut.setBoolValue(no_press_t >= 2);

	if (is_q400()) {
		var sel = getprop("controls/anti-ice/prop-threshold") or 0;
		var ac = (getprop("systems/electrical/AC/lvarfreq-bus/volts") or 0) > 20
		      or (getprop("systems/electrical/AC/rvarfreq-bus/volts") or 0) > 20;
		var np = getprop("engines/engine[0]/running") or getprop("engines/engine[1]/running");
		var left = 0; var right = 0;
		if (sel < 0) {
			if (prop_test_t < 0) prop_test_t = 0;
			prop_test_t += DT;
			left  = ac and np and prop_test_t <= 5;
			right = ac and np and prop_test_t > 5 and prop_test_t <= 10;
		} else {
			prop_test_t = -1;
			var sat = getprop("environment/temperature-degc");
			if (sel > 0 and ac and np and sat != nil and sat < 5) {
				prop_t += DT;
				if (prop_t >= 40) prop_t = 0;
				left = prop_t < 20;
				right = !left;
			} else {
				prop_t = 0;
			}
		}
		setprop("systems/anti-ice/prop-left/state", left);
		setprop("systems/anti-ice/prop-right/state", right);
	}
}

var ai_timer = maketimer(DT, update);
ai_timer.simulatedTime = 1;
setlistener("sim/signals/fdm-initialized", func { ai_timer.start(); }, 1, 0);
