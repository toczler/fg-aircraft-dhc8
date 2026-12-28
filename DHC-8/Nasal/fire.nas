# Engine fire protection (all variants)
#
# Fire protection panel on the overhead: two PULL FUEL OFF (Q400: PULL FUEL/HYD OFF) handles,
# EXTG switches (AFT BTL / FWD BTL), LOOP SELECTION (A / BOTH / B) and TEST DETECTION.
# Behaviour after the Q400 and Dash 8-200/300 manuals (smartcockpit.com, Fire Protection):
#  - fire or test: handle light, MASTER WARNING, CHECK FIRE DET, on the -100/-200/-300 also the
#    ENGINE FIRE lights on the glareshield (flashing until pushed) and the fire bell
#  - pulling a handle closes the fuel and hydraulic shut-off valves of that engine and arms the
#    extinguisher bottles (ARM lights, if the bottle is charged)
#  - EXTG to AFT BTL or FWD BTL discharges that bottle into the nacelle; each bottle can serve
#    either engine, so there are two shots in total
# Visible: flames and smoke at the nacelle (Models/Effects/fire, systems/fire/engine[n]/smoke).
# Simplified: both detection loops are always serviceable (no FAULT A/B), a fire goes out a few
# seconds after a bottle was discharged into a nacelle with the fuel valve closed.
#
# Properties
#   systems/fire/engine[n]/fire          true = fire in the nacelle (set by the damage dialog)
#   controls/fire/engine[n]/handle-pulled
#   controls/fire/engine[n]/extg         -1 AFT BTL, 0 centre, 1 FWD BTL (spring loaded)
#   controls/fire/engine[n]/loop         -1 A, 0 BOTH, 1 B
#   controls/fire/test                   -1 ENGINE 1, 0, 1 ENGINE 2 (spring loaded)
#   systems/fire/bottle[0]/charged       forward bottle; bottle[1] = aft bottle

var fire_root = props.globals.getNode("systems/fire", 1);
var ctl_root  = props.globals.getNode("controls/fire", 1);
var test_sw   = ctl_root.initNode("test", 0, "INT");
var ack       = fire_root.initNode("acknowledged", 0, "BOOL");
var check_det = fire_root.initNode("check-fire-det", 0, "BOOL");
var bell      = fire_root.initNode("bell", 0, "BOOL");
var any_alarm = fire_root.initNode("alarm", 0, "BOOL");
var glare_light = props.globals.initNode("instrumentation/advisory/engine-fire", 0, "BOOL");
var bottle = [
	fire_root.initNode("bottle[0]/charged", 1, "BOOL"),	# forward
	fire_root.initNode("bottle[1]/charged", 1, "BOOL"),	# aft
];
var eng = [];
for (var i = 0; i < 2; i += 1) {
	append(eng, {
		fire:       fire_root.initNode("engine[" ~ i ~ "]/fire", 0, "BOOL"),
		alarm:      fire_root.initNode("engine[" ~ i ~ "]/alarm", 0, "BOOL"),
		light:      fire_root.initNode("engine[" ~ i ~ "]/handle-light", 0.0, "DOUBLE"),
		norm:       fire_root.initNode("engine[" ~ i ~ "]/handle-pulled-norm", 0.0, "DOUBLE"),
		fuel_open:  fire_root.initNode("engine[" ~ i ~ "]/fuel-valve-open", 1, "BOOL"),
		hyd_open:   fire_root.initNode("engine[" ~ i ~ "]/hyd-valve-open", 1, "BOOL"),
		arm_fwd:    fire_root.initNode("engine[" ~ i ~ "]/arm-fwd", 0, "BOOL"),
		arm_aft:    fire_root.initNode("engine[" ~ i ~ "]/arm-aft", 0, "BOOL"),
		out_time:   -1,
		smoke:      fire_root.initNode("engine[" ~ i ~ "]/smoke", 0, "BOOL"),
		smoke_until: -1,
		pulled:     ctl_root.initNode("engine[" ~ i ~ "]/handle-pulled", 0, "BOOL"),
		extg:       ctl_root.initNode("engine[" ~ i ~ "]/extg", 0, "INT"),
		loop:       ctl_root.initNode("engine[" ~ i ~ "]/loop", 0, "INT"),
	});
}

var powered = func {
	# detection: essential DC (caution/warning power); discharge circuits: battery bus
	return (getprop("systems/electrical/outputs/advsy[0]") or 0) > 10;
}
var squib_power = func {
	return powered() or getprop("controls/electric/battery-master-switch") or getprop("controls/electric/battery-switch");
}

var discharge = func(n, b) {
	if (!bottle[b].getBoolValue() or !squib_power()) return;
	bottle[b].setBoolValue(0);
	logprint(3, "DHC-8 fire: ", (b ? "aft" : "forward"), " bottle discharged into engine ", n + 1);
	if (eng[n].fire.getBoolValue() and !eng[n].fuel_open.getBoolValue())
		eng[n].out_time = getprop("sim/time/elapsed-sec") + 4;
}

var was_alarm = 0;
var flash = 0;
var update = func {
	var p = powered();
	var t = test_sw.getValue();
	var now = getprop("sim/time/elapsed-sec");
	var alarm_any = 0;
	for (var n = 0; n < 2; n += 1) {
		var e = eng[n];
		var pulled = e.pulled.getBoolValue();
		e.fuel_open.setBoolValue(!pulled);
		e.hyd_open.setBoolValue(!pulled);
		# handle travel for the animation
		var x = e.norm.getValue();
		e.norm.setDoubleValue(pulled ? math.min(1, x + 0.35) : math.max(0, x - 0.35));
		# fire goes out after a successful discharge
		if (e.out_time > 0 and now >= e.out_time) {
			e.fire.setBoolValue(0);
			e.out_time = -1;
			e.smoke_until = now + 25;      # smoke trails on for a while
			logprint(3, "DHC-8 fire: engine ", n + 1, " fire extinguished");
		}
		e.smoke.setBoolValue(e.fire.getBoolValue() or now < e.smoke_until);
		var testing = (t == -1 and n == 0) or (t == 1 and n == 1);
		var alarm = p and (e.fire.getBoolValue() or testing);
		e.alarm.setBoolValue(alarm);
		e.light.setDoubleValue(alarm ? 1 : 0);
		e.arm_fwd.setBoolValue(p and pulled and bottle[0].getBoolValue());
		e.arm_aft.setBoolValue(p and pulled and bottle[1].getBoolValue());
		if (pulled) {
			var s = e.extg.getValue();
			if (s == 1) discharge(n, 0);
			elsif (s == -1) discharge(n, 1);
		}
		if (alarm) alarm_any = 1;
	}
	if (alarm_any and !was_alarm) {
		ack.setBoolValue(0);
		setprop("instrumentation/crew-alerting/master-warning", 1);
	}
	if (!alarm_any) ack.setBoolValue(0);
	was_alarm = alarm_any;
	any_alarm.setBoolValue(alarm_any);
	check_det.setBoolValue(alarm_any);
	# ENGINE FIRE lights (glareshield -100/-200/-300) flash until pushed, then stay on
	flash = !flash;
	glare_light.setBoolValue(alarm_any and (ack.getBoolValue() or flash));
	bell.setBoolValue(alarm_any and !ack.getBoolValue());
}

# Pushing MASTER WARNING (Q400) or an ENGINE FIRE light (-100/-200/-300) silences the alarm.
setlistener("instrumentation/crew-alerting/master-warning", func(n) {
	if (!n.getBoolValue() and any_alarm.getBoolValue()) ack.setBoolValue(1);
}, 0, 0);

var fire_reset = func {
	for (var n = 0; n < 2; n += 1) {
		eng[n].fire.setBoolValue(0);
		eng[n].out_time = -1;
		eng[n].smoke_until = -1;
		eng[n].pulled.setBoolValue(0);
	}
	bottle[0].setBoolValue(1);
	bottle[1].setBoolValue(1);
}

var fire_timer = maketimer(0.25, update);
fire_timer.simulatedTime = 1;
setlistener("sim/signals/fdm-initialized", func { fire_timer.start(); }, 1, 0);
