# AUTOPUSH
# Basic pushback logic class.
#
# Copyright (c) 2018 Autopush authors:
#  Michael Danilov <mike.d.ft402 -eh- gmail.com>
#  Joshua Davidson http://github.com/Octal450
#  Merspieler http://gitlab.com/merspieler
# Distribute under the terms of GPLv2.


var _K_p = nil;
var _F_p = nil;
var _K_i = nil;
var _F_i = nil;
var _K_d = nil;
var _F_d = nil;
var _F = nil;
var _int = nil;
var _V = nil;
var _T_f = nil;
var _K_yaw = nil;
var _yasim = 0;
var _time = nil;
# (ft / s^2) / ((km / h) / s)
var _unitconv = M2FT / 3.6;
var _debug = nil;
# Target speed after the acceleration limit, km/h.
var _V_target = 0.0;
var _V_rate = nil;

# Truck animation (Toczler): dimensions of the Kalmar FB250 in m, distances from the hinge at the towbar.
var _TOWBAR = 5.13;
var _AXLE_NEAR = 3.39;
var _AXLE_FAR = 6.65;
var _R_WHEEL = 0.69;
# Distance after which the truck has swung into the turn.
var _SWING = 5.0;
var _wheelbase = nil;
var _truck_yaw = 0.0;
var _truck_wheel = 0.0;

# The truck drives on the same circle as the nose wheel, so it is bent further into the turn than the towbar.
# It only swings while rolling. V in m/s.
var _animate = func(V, dt) {
	var ds = V * dt;
	var delta = getprop("/sim/model/autopush/yaw") * _K_yaw;
	var bend = 0.0;
	var steady = 0.0;
	if (abs(delta) > 0.002) {
		var R = _wheelbase / math.abs(math.sin(delta));
		var R_hinge = math.sqrt(R * R + _TOWBAR * _TOWBAR);
		var R_far = math.sqrt(math.max(R_hinge * R_hinge - _AXLE_FAR * _AXLE_FAR, 1.0));
		var side = (delta > 0.0) ? 1.0 : -1.0;
		bend = side * math.min(R2D * (math.atan2(_TOWBAR, R) + math.atan2(_AXLE_FAR, R_far)), 60.0);
		steady = side * R2D * math.atan2(_AXLE_FAR - _AXLE_NEAR, R_far);
	}
	var diff = bend - _truck_yaw;
	_truck_yaw += diff * (1.0 - math.exp(-abs(ds) / _SWING));
	var dir = math.min(math.max(-V, -1.0), 1.0);
	setprop("/sim/model/autopush/truck-yaw-deg", _truck_yaw);
	setprop("/sim/model/autopush/truck-steer-deg", math.min(math.max(dir * diff - steady, -35.0), 35.0));
	_truck_wheel = math.fmod(_truck_wheel + R2D * ds / _R_WHEEL, 360.0);
	setprop("/sim/model/autopush/truck-wheel-deg", _truck_wheel);
}

var _loop = func() {
	if (!getprop("/sim/model/autopush/available")) {
		_stop();
		return;
	}
	var force = 0.0;
	var x = 0.0;
	var y = 0.0;
	var z = 0.0;
	# Rollspeed is only adequate if the wheel is touching the ground.
	if (getprop("/gear/gear[0]/wow")) {
		var V = getprop("/gear/gear[0]/rollspeed-ms") * 3.6;
		var minus_dV = _V - V;
		var time = getprop("/sim/time/elapsed-sec");
		# Start and stop smoothly instead of with full force.
		var dV_max = _V_rate * math.min(math.max(time - _time, 0.0), 0.1);
		var dV_target = getprop("/sim/model/autopush/target-speed-km_h") - _V_target;
		_V_target += math.min(math.max(dV_target, -dV_max), dV_max);
		var deltaV = _V_target - V;
		var prop = math.min(math.max(_K_p * deltaV, -_F_p), _F_p);
		var dt = time - _time;
		var deriv = 0.0;
		# XXX Sanitising dt. Smaller chance of freakout on lag spike.
		if(dt > 0.0) {
			if(dt < 0.05) {
				_int = math.min(math.max(_int + _K_i * deltaV * dt, -_F_i), _F_i);
			}
			if(dt > 0.002) {
				deriv = math.min(math.max(_K_d * minus_dV / dt, -_F_d), _F_d);
			}
		}
		var accel = prop + _int + deriv;
		if (_debug > 2) {
			print("pushback prop " ~ prop ~ ", _int " ~ _int ~ ", deriv " ~ deriv);
		}
		_V = V;
		_time = time;
		_animate(V / 3.6, math.min(math.max(dt, 0.0), 0.1));
		if (!_yasim) {
			force = accel * getprop("/fdm/jsbsim/inertia/weight-lbs") * _unitconv;
		} else {
			force = accel * getprop("/fdm/yasim/gross-weight-lbs") * _unitconv;
		}
		var pitch = getprop("/sim/model/autopush/pitch-deg") * D2R;
		z = math.sin(pitch);
		var pz = math.cos(pitch);
		var yaw = getprop("/sim/model/autopush/yaw") * _K_yaw;
		x = math.cos(yaw) * pz;
		y = math.sin(yaw) * pz;
		setprop("/sim/model/autopush/force-x", x);
		setprop("/sim/model/autopush/force-y", y);
		# JSBSim force's z is down.
		setprop("/sim/model/autopush/force-z", -z);
	}
	setprop("/sim/model/autopush/force-lbf", force);
	if (_yasim) {
		# The force is divided by YASim thrust="100000.0" setting.
		setprop("/sim/model/autopush/force-x-yasim", x * force * 0.00001);
		# YASim force's y is to the left.
		setprop("/sim/model/autopush/force-y-yasim", -y * force * 0.00001);
		setprop("/sim/model/autopush/force-z-yasim", z * force * 0.00001);
	}
}

var _timer = maketimer(0.0167, func{_loop()});

var _start = func() {
	# Else overwritten by dialog.
	settimer(func() {
		setprop("/sim/model/autopush/target-speed-km_h", 0.0)
	}, 0.1);
	_K_p = getprop("/sim/model/autopush/K_p");
	_F_p = getprop("/sim/model/autopush/F_p");
	_K_i = getprop("/sim/model/autopush/K_i");
	_F_i = getprop("/sim/model/autopush/F_i");
	_K_d = getprop("/sim/model/autopush/K_d");
	_F_d = getprop("/sim/model/autopush/F_d");
	_F = getprop("/sim/model/autopush/F");
	_T_f = getprop("/sim/model/autopush/T_f");
	_K_yaw = getprop("/sim/model/autopush/yaw-mult") * D2R;
	_yasim = (getprop("/sim/flight-model") == "yasim");
	_debug = getprop("/sim/model/autopush/debug") or 0;
	_V_rate = getprop("/sim/model/autopush/speed-rate") or 2.0;
	_wheelbase = 10.0;
	var nose = getprop("/fdm/jsbsim/gear/unit[0]/x-position");
	var main = getprop("/fdm/jsbsim/gear/unit[1]/x-position");
	if ((nose != nil) and (main != nil) and (main - nose > 100.0)) {
		_wheelbase = (main - nose) * 0.0254;
	}
	setprop("/sim/model/autopush/steer-cmd-norm", 0.0);
	_truck_yaw = 0.0;
	_V_target = 0.0;
	_int = 0.0;
	_V = 0.0;
	_time = getprop("/sim/time/elapsed-sec");
	setprop("/sim/model/autopush/connected", 1);
	if (!_timer.isRunning) {
		if (getprop("/sim/model/autopush/chocks")) {
			setprop("/sim/model/autopush/chocks", 0);
			screen.log.write("(pushback): Pushback connected, chocks removed. Please release brakes.");
		} else {
			screen.log.write("(pushback): Pushback connected, please release brakes.");
		}
	}
	_timer.start();
}

var _stop = func() {
	if (_timer.isRunning) {
		screen.log.write("(pushback): Pushback and bypass pin removed.");
	}
	_timer.stop();
	setprop("/sim/model/autopush/force-lbf", 0.0);
	if (_yasim) {
		setprop("/sim/model/autopush/force-x-yasim", 0.0);
		setprop("/sim/model/autopush/force-y-yasim", 0.0);
	}
	# Else the nose wheel would stay turned after take-off (castor mode without weight on the wheel).
	setprop("/sim/model/autopush/steer-cmd-norm", 0.0);
	setprop("/sim/model/autopush/target-speed-km_h", 0.0);
	setprop("/sim/model/autopush/connected", 0);
	setprop("/sim/model/autopush/enabled", 0);
}

setlistener("/sim/model/autopush/enabled", func(p) {
	var enabled = p.getValue();
	if ((enabled) and getprop("/sim/model/autopush/available")) {
		_start();
	} else {
		_stop();
	}
}, 1, 0);
