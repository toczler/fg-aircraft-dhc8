#This connects the aircraft to it-autoflight so that hasn't to be changed and the ability to update persists
setlistener("/it-autoflight/settings/nav-source", func{
	var nav_source=getprop("/it-autoflight/settings/nav-source") or "";
	if(nav_source=="NAV2"){
		setprop("/it-autoflight/settings/use-nav2-radio", 1);
	}else{
		setprop("/it-autoflight/settings/use-nav2-radio", 0);
	}
	# As in the real -200/-300: if the navigation source (V/L <-> AUX) is changed
	# while the lateral mode depends on it, the mode drops out ("FD NAV DATA INVLD",
	# Dash8-200-300-Automatic_Flight.pdf p. 5 and 23).  The autopilot then holds the heading (HDG hold).
	# LNAV (1) belongs to the FMS source, VOR/LOC (2) to NAV1/NAV2.
	# Only -100/-200/-300 (FMS.nas creates the property steer/valid there); the Q400 is unchanged.
	if (getprop("/instrumentation/FMS/steer/valid") == nil) {
		return;
	}
	var lat = getprop("/it-autoflight/output/lat");
	if (lat != nil and ((lat == 1 and nav_source != "FMS") or (lat == 2 and nav_source == "FMS"))) {
		setprop("/it-autoflight/input/lat", 3);
	}
	if (nav_source != "FMS" and getprop("/it-autoflight/output/lnav-arm")) {
		setprop("/it-autoflight/output/lnav-arm", 0);
	}
	if (nav_source == "FMS" and getprop("/it-autoflight/output/loc-arm")) {
		setprop("/it-autoflight/output/loc-arm", 0);
	}
});