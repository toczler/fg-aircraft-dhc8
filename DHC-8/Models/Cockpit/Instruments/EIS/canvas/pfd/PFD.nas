# Q400 PFD by D-ECHO based on
# A3XX Lower ECAM Canvas
# Joshua Davidson (it0uchpods)

#	References:	http://www.smartcockpit.com/docs/Q400-Autoflight.pdf
#			http://www.smartcockpit.com/docs/Q400-Navigation_1.pdf
#			http://www.smartcockpit.com/docs/Q400-Indicating_and_Recording_Systems.pdf

var roundToNearest = func(n, m) {
	var x = int(n/m)*m;
	if((math.mod(n,m)) > (m/2) and n > 0)
			x = x + m;
	if((m - (math.mod(n,m))) > (m/2) and n < 0)
			x = x - m;
	return x;
}

var PFD_main = nil;
var PFD_display = nil;
var page = "only";

#All properties used...
#...in fast update:
var IAS_bug1 = props.globals.getNode("/instrumentation/PFD/ias-bugs/bug1",1);
var IAS_bug1diff = props.globals.getNode("/instrumentation/PFD/ias-bugs/bug1-diff", 1);
var IAS_bug2 = props.globals.getNode("/instrumentation/PFD/ias-bugs/bug2",1);
var IAS_bug2diff = props.globals.getNode("/instrumentation/PFD/ias-bugs/bug2-diff", 1);
var IAS = props.globals.getNode("/instrumentation/airspeed-indicator/indicated-speed-kt", 1);
var IAS_ok = props.globals.initNode("/instrumentation/airspeed-indicator/serviceable", 1, "BOOL");
var IAS_pred = props.globals.initNode("/instrumentation/pfd/speed-lookahead", 0.0, "DOUBLE");
# Scale of the airspeed tape: labels every 20 kt are 126.7 units apart, group scale 0.4576 -> 2.90 px per kt.
# Was 6.33 (without the group scale): the tape showed about twice the airspeed of the digital readout.
var IAS_PX = 2.899;
var V_marks = [ ["v1", "1"], ["vr", "R"], ["v2", "2"] ];
foreach( var v; V_marks ){
	props.globals.initNode("/instrumentation/PFD/ias-bugs/" ~ v[0], 0.0, "DOUBLE");
}
var IAS_10 = props.globals.getNode("/instrumentation/pfd/asi-10", 1);
var IAS_100 = props.globals.getNode("/instrumentation/pfd/asi-100", 1);
var Heading_magnetic = props.globals.getNode("/orientation/heading-magnetic-deg", 1);
var ALT_bugdiff = props.globals.getNode("/instrumentation/pfd/alt-bug-diff", 1);
var ALT = props.globals.getNode("/instrumentation/altimeter/indicated-altitude-ft", 1);
var ALT_AGL = props.globals.getNode("/position/altitude-agl-ft", 1);
var VS = props.globals.getNode("/instrumentation/vertical-speed-indicator/indicated-speed-fpm", 1);
var VS_needle = props.globals.getNode("/instrumentation/pfd/vs-needle", 1);
var AI_pitch = props.globals.getNode("/orientation/pitch-deg", 1);
var AI_roll = props.globals.getNode("/orientation/roll-deg", 1);
var Slip_Skid = props.globals.getNode("/instrumentation/slip-skid-ball/indicated-slip-skid", 1);
var NAV0_isloc = props.globals.getNode("/instrumentation/nav[0]/frequencies/is-localizer-frequency", 1);
var NAV0_hasgs = props.globals.getNode("/instrumentation/nav[0]/has-gs", 1);
var NAV0_gsdefl = props.globals.getNode("/instrumentation/nav[0]/gs-needle-deflection-norm", 1);
var NAV1_isloc = props.globals.getNode("/instrumentation/nav[1]/frequencies/is-localizer-frequency", 1);
var NAV1_hasgs = props.globals.getNode("/instrumentation/nav[1]/has-gs", 1);
var NAV1_gsdefl = props.globals.getNode("/instrumentation/nav[1]/gs-needle-deflection-norm", 1);

#in slow update:
var AP_ap1 = props.globals.getNode("/it-autoflight/input/ap1", 1);
var AP_modelat = props.globals.getNode("/it-autoflight/mode/lat", 1);
var AP_locarm = props.globals.getNode("/it-autoflight/output/loc-arm", 1);
var AP_lnavarm = props.globals.getNode("/it-autoflight/output/lnav-arm", 1);
var AP_gsarm = props.globals.getNode("/it-autoflight/output/gs-arm", 1);
var AP_modevert = props.globals.getNode("/it-autoflight/mode/vert", 1);
var AP_vs = props.globals.getNode("/it-autoflight/input/vs", 1);
var AP_ias = props.globals.getNode("/it-autoflight/input/kts", 1);
var AP_alt = props.globals.getNode("/it-autoflight/input/alt", 1);
var AP_hdg = props.globals.getNode("/it-autoflight/input/hdg", 1);
var AP_navsource = props.globals.getNode("/it-autoflight/settings/nav-source", 1);
var Heading_bugdiff = props.globals.getNode("/instrumentation/pfd/hdg-bug-diff", 1);
var NAV0_inrange = props.globals.getNode("/instrumentation/nav[0]/in-range", 1);
var NAV0_defl = props.globals.getNode("/instrumentation/nav[0]/heading-needle-deflection-norm", 1);
var NAV0_freq = props.globals.getNode("/instrumentation/nav[0]/frequencies/selected-mhz", 1);
var NAV0_rad = props.globals.getNode("/instrumentation/nav[0]/radials/selected-deg", 1);
var NAV0_dme_inrange = props.globals.getNode("/instrumentation/nav[0]/dme-in-range", 1);
var NAV0_dme = props.globals.getNode("/instrumentation/nav[0]/nav-distance", 1);
var NAV0_tofrom = props.globals.getNode("/instrumentation/nav[0]/from-flag", 1);
var NAV1_inrange = props.globals.getNode("/instrumentation/nav[1]/in-range", 1);
var NAV1_defl = props.globals.getNode("/instrumentation/nav[1]/heading-needle-deflection-norm", 1);
var NAV1_freq = props.globals.getNode("/instrumentation/nav[1]/frequencies/selected-mhz", 1);
var NAV1_rad = props.globals.getNode("/instrumentation/nav[1]/radials/selected-deg", 1);
var NAV1_dme_inrange = props.globals.getNode("/instrumentation/nav[1]/dme-in-range", 1);
var NAV1_dme = props.globals.getNode("/instrumentation/nav[1]/nav-distance", 1);
var NAV1_tofrom = props.globals.getNode("/instrumentation/nav[1]/from-flag", 1);
var ADF0_inrange = props.globals.getNode("/instrumentation/adf[0]/in-range", 1);
var ADF0_brg = props.globals.getNode("/instrumentation/adf[0]/indicated-bearing-deg", 1);
var ADF1_inrange = props.globals.getNode("/instrumentation/adf[1]/in-range", 1);
var ADF1_brg = props.globals.getNode("/instrumentation/adf[1]/indicated-bearing-deg", 1);
var DME_dist = props.globals.getNode("/instrumentation/dme[0]/indicated-distance-nm", 1);
var ALT_qnh = props.globals.getNode("/instrumentation/altimeter/setting-hpa", 1);
var DecHei = props.globals.getNode("/instrumentation/PFD/DH", 1);
# FMS UNS-1 (Models/Cockpit/Instruments/FMS/FMS.nas)
var FMS_valid = props.globals.getNode("/instrumentation/FMS/steer/valid", 1);
var FMS_to = props.globals.getNode("/instrumentation/FMS/nav/to-ident", 1);
var FMS_crs = props.globals.getNode("/instrumentation/FMS/nav/course-mag-deg", 1);
var FMS_dist = props.globals.getNode("/instrumentation/FMS/nav/to-distance-nm", 1);
var FMS_xtk = props.globals.getNode("/instrumentation/FMS/nav/xtk-nm", 1);
var FMS_phase = props.globals.getNode("/instrumentation/FMS/nav/phase", 1);
var RM_cur_wp = props.globals.getNode("/autopilot/route-manager/current-wp", 1);

#init
var IAS_bug1 = props.globals.initNode("/instrumentation/PFD/ias-bugs/bug1", 0.0, "DOUBLE");
var IAS_bug2 = props.globals.initNode("/instrumentation/PFD/ias-bugs/bug2", 0.0, "DOUBLE");
var IAS_10 = props.globals.initNode("/instrumentation/pfd/asi-10", 0.0, "DOUBLE");
var IAS_100 = props.globals.initNode("/instrumentation/pfd/asi-100", 0.0, "DOUBLE");
var ALT_bugdiff = props.globals.initNode("/instrumentation/pfd/alt-bug-diff", 0.0, "DOUBLE");
var VS_needle = props.globals.initNode("/instrumentation/pfd/vs-needle", 0.0, "DOUBLE");
var Heading_bugdiff = props.globals.initNode("/instrumentation/pfd/hdg-bug-diff", 0.0, "DOUBLE");
var DecHei = props.globals.initNode("/instrumentation/PFD/DH", 0.0, "DOUBLE");

var alt_gnd_coord = [ 0, 0 ]; # [ top, bottom ];


#	Setup
var instrument_path = "Aircraft/DHC-8/Models/Cockpit/Instruments/EIS/";



var canvas_PFD_base = {
	init: func(canvas_group, file, screen) {

		canvas.parsesvg(canvas_group, file, {'font-mapper': font_mapper});

		var svg_keys = me.getKeys();
		 
		foreach(var key; svg_keys) {
			me[key] = canvas_group.getElementById(key);
			var clip_el = canvas_group.getElementById(key ~ "_clip");
			if (clip_el != nil) {
				clip_el.setVisible(0);
				var tran_rect = clip_el.getTransformedBounds();
				var clip_rect = sprintf("rect(%d,%d, %d,%d)", 
				tran_rect[1], # 0 ys
				tran_rect[2], # 1 xe
				tran_rect[3], # 2 ye
				tran_rect[0]); #3 xs
				#   coordinates are top,right,bottom,left (ys, xe, ye, xs) ref: l621 of simgear/canvas/CanvasElement.cxx
				me[key].set("clip", clip_rect);
				me[key].set("clip-frame", canvas.Element.PARENT);
			}
			if( key == "alt.ground" ){
				alt_gnd_coord = [ me[key].get("coord[1]"), me[key].get("coord[3]") ];
			}
		}
		
		if(screen=="main"){
			me.h_trans = me["horizon"].createTransform();
			me.h_rot = me["horizon"].createTransform();
		}
			
		me.page = canvas_group;

		return me;
	},
	getKeys: func() {
		return [];
	},
};

var canvas_PFD_main = {
	new: func(canvas_group, file) {
		var m = { parents: [canvas_PFD_main,canvas_PFD_base] };
		m.init(canvas_group, file, "main");
		m.init_airspeed();

		return m;
	},
	getKeys: func() {
		return ["ap-alt","ap-alt-capture","IASbug1","IASbug1symbol","IASbug1digit","IASbug2","IASbug2symbol","IASbug2digit","compass","IAS.10","ap-hdg","ap-hdg-bug","FMSNAVpointer","FMSNAVdeviation","FMSNAVId","FMSNAVRadial","FMSNAVdeflectionscale","FMSNAVtext","FMSNAVDist","FMSNAVtofrom","dh","radaralt","QNH","alt.1000","alt.100","VS","horizon","ladder","rollpointer","rollpointer2","asitape","asitapevmo","asi.trend.up","asi.trend.down","alt.tape","VS.needle","AP","ap.lat.engaged","ap.lat.armed","ap.vert.eng","ap.vert.value","ap.vert.arm","altTextLow1","altTextHigh1","altTextHigh2","alt.low.digits","alt.bug","asi.rollingdigits","ADF1symbol","ADF1text","ADF1ind","ADF2text","ADF2symbol","ADF2ind","DMEdist","alt.ground","LOCGroup","GSGroup","loc.pointer","gs.pointer"];
	},
	# Elements that are not in PFD.svg: marks for V1, VR and V2 beside the airspeed tape, and the failure indication
	# (tape replaced by an open white rectangle with a red IAS FAIL). Tape: x 32...94, y 375...622, centre 498.3.
	init_airspeed: func() {
		var parent = me["IASbug1"].getParent();
		me.vmark = {};
		foreach( var v; V_marks ){
			var g = parent.createChild("group");
			g.createChild("path").moveTo(94,498.3).lineTo(107,498.3).setColor(0,1,1).setStrokeLineWidth(2);
			g.text = g.createChild("text").setTranslation(109,504).setAlignment("left-baseline")
				.setFont("LiberationFonts/LiberationSans-Bold.ttf").setFontSize(14).setColor(0,1,1).setText(v[1]);
			g.hide();
			me.vmark[v[0]] = g;
		}
		me.ias_fail = parent.createChild("group");
		me.ias_fail.createChild("path").rect(33,376,61,245).setColorFill(0,0,0).setColor(1,1,1).setStrokeLineWidth(2);
		me.ias_fail.createChild("text").setTranslation(63.5,494).setAlignment("center-baseline")
			.setFont("LiberationFonts/LiberationSans-Bold.ttf").setFontSize(20).setColor(1,0,0).setText("IAS");
		me.ias_fail.createChild("text").setTranslation(63.5,516).setAlignment("center-baseline")
			.setFont("LiberationFonts/LiberationSans-Bold.ttf").setFontSize(20).setColor(1,0,0).setText("FAIL");
		me.ias_fail.hide();
		me.ias_failed = 0;
	},
	update_airspeed_marks: func(airspeed) {
		var ok = IAS_ok.getBoolValue();
		if( ok == me.ias_failed ){
			me.ias_failed = !ok;
			foreach( var k; ["asitape","asitapevmo","asi.rollingdigits"] ) me[k].setVisible(ok);
			me.ias_fail.setVisible(!ok);
		}
		if( !ok ){
			foreach( var k; ["IAS.10","asi.trend.up","asi.trend.down","IASbug1","IASbug2"] ) me[k].hide();
			foreach( var v; V_marks ) me.vmark[v[0]].hide();
			return;
		}
		# Trend arrow: removed when the predicted speed is within 1 kt of the indicated airspeed; none at standstill
		var trend = IAS_pred.getValue() - airspeed;
		var shown = airspeed > 30 and math.abs(trend) > 1;
		me["asi.trend.up"].setVisible(shown and trend > 0);
		me["asi.trend.down"].setVisible(shown and trend < 0);
		if( shown ){
			me[trend > 0 ? "asi.trend.up" : "asi.trend.down"].setTranslation(0, math.clamp(trend, -42, 42) * -IAS_PX);
		}
		# V1, VR, V2: only while they are on the tape; V1 = VR is one common mark "1R"
		var v1 = getprop("/instrumentation/PFD/ias-bugs/v1");
		var same = v1 == getprop("/instrumentation/PFD/ias-bugs/vr");
		foreach( var v; V_marks ){
			var g = me.vmark[v[0]];
			var speed = getprop("/instrumentation/PFD/ias-bugs/" ~ v[0]);
			var d = airspeed - speed;
			if( speed < 50 or math.abs(d) > 41 or ( same and v[0] == "vr" ) ){
				g.hide();
			} else {
				if( v[0] == "v1" ) g.text.setText( same ? "1R" : "1" );
				g.setTranslation(0, d * IAS_PX);
				g.show();
			}
		}
	},
	fast_update: func() {
		if( du_status[0] != 2 and du_status[1] != 2 and du_status[3] != 2 and du_status[4] != 2 ){
			return;
		}
		
		#Airspeed Indicator
		#IAS Bugs
		var ias_bug_1=IAS_bug1.getValue();
		var ias_bug_2=IAS_bug2.getValue();
		var ias_bug_1_diff=IAS_bug1diff.getValue();
		var ias_bug_2_diff=IAS_bug2diff.getValue();
		
		if(ias_bug_1<50){
			me["IASbug1symbol"].hide();
			me["IASbug1digit"].hide();
			me["IASbug1"].hide();
		}else{
			me["IASbug1symbol"].show();
			me["IASbug1digit"].show();
			me["IASbug1"].show();
			me["IASbug1"].setTranslation(0,ias_bug_1_diff*IAS_PX);
			me["IASbug1digit"].setText(sprintf("%s", math.round(ias_bug_1)));
		}
		if(ias_bug_2<50){
			me["IASbug2symbol"].hide();
			me["IASbug2digit"].hide();
			me["IASbug2"].hide();
		}else{
			me["IASbug2symbol"].show();
			me["IASbug2digit"].show();
			me["IASbug2"].show();
			me["IASbug2"].setTranslation(0,ias_bug_2_diff*IAS_PX);
			me["IASbug2digit"].setText(sprintf("%s", math.round(ias_bug_2)));
		}
		var airspeed=IAS.getValue();
		#Airspeed Tape
		me["asitape"].setTranslation(0,airspeed*IAS_PX);
		me["asitapevmo"].setTranslation(0,airspeed*IAS_PX);
		#Airspeed Digital Indication
		var asi10=IAS_10.getValue();
		if(asi10!=0){
			me["IAS.10"].show();
			me["IAS.10"].setText(sprintf("%2d", asi10));
		}else{
			me["IAS.10"].hide();
		}
		me["asi.rollingdigits"].setTranslation(0,math.round((10*math.mod(airspeed/10,1))*42.86, 0.1));
		me.update_airspeed_marks(airspeed);
		
		var heading=Heading_magnetic.getValue();
		me["compass"].setRotation(heading * -D2R);
		
		
		#Altimeter
		#Altitude Bug
		var altbugdiff=ALT_bugdiff.getValue();
		if(altbugdiff<-500){
			me["alt.bug"].setTranslation(0,250);
		}else if(altbugdiff>500){
			me["alt.bug"].setTranslation(0,-250);
		}else{
			me["alt.bug"].setTranslation(0,altbugdiff*(-0.5));
		}
		
		#Alt Tape
		var altitude=ALT.getValue();
		me["alt.tape"].setTranslation(0,(altitude - roundToNearest(altitude, 1000))*0.2263);
		if (roundToNearest(altitude, 1000) == 0) {
			var altNumLow = "-5";
			var altNumHigh = "5";
			var altNumCenter = altNumHigh-5;
		} elsif (roundToNearest(altitude, 1000) > 0) {
			var altNumLow = (roundToNearest(altitude, 1000)/1000 - 1)*10+5;
			var altNumHigh = (roundToNearest(altitude, 1000)/1000)*10+5;
			var altNumCenter = altNumHigh-5;
		} elsif (roundToNearest(altitude, 1000) < 0) {
			var altNumLow = roundToNearest(altitude, 1000)/100+5;
			var altNumHigh = (roundToNearest(altitude, 1000)/1000 + 1)*10+5 ;
			var altNumCenter = altNumLow-5;
		}
		if ( altNumLow == 0 ) {
			altNumLow = "";
		}
		if ( altNumHigh == 0 and altitude < 0) {
			altNumHigh = "-";
		}
		
		
		me["altTextLow1"].setText(sprintf("%s", altNumLow));
		me["altTextHigh1"].setText(sprintf("%s", altNumCenter));
		me["altTextHigh2"].setText(sprintf("%s", altNumHigh));
		
		
		#Altitude Digital Indication		
		me["alt.low.digits"].setTranslation( 0, math.mod(altitude, 100) );
		me["alt.100"].setText(sprintf("%1d", math.round( math.mod( math.floor( altitude / 100, 1 ) , 10 ))));
		me["alt.1000"].setText(sprintf("%2d", math.round( math.floor( altitude / 1000, 1 ) )));
		
		#Alt above Ground, Radar alt and ground on alt tape
		var agl = math.max( ALT_AGL.getValue() - 5.3, 0 );	# 5.3 ft with the wheels on the ground
		if(agl<2500){
			me["radaralt"].show();
			me["radaralt"].setText(sprintf("%4d", math.round(agl)));
			# Ground on the altitude tape: from the ground elevation (0.2263 px per ft like the tape) to the lower end
			var gnd = agl * 0.2263;
			if( alt_gnd_coord[0] + gnd < alt_gnd_coord[1] ){
				me["alt.ground"].set( "coord[1]", alt_gnd_coord[0] + gnd );
				me["alt.ground"].show();
			}else{
				me["alt.ground"].hide();
			}
		}else{
			me["radaralt"].hide();
			me["alt.ground"].hide();
		}
		
		
		#Vertical Speed Indicator
		var fpm=VS.getValue();
		me["VS"].setText(sprintf("%.1f", math.abs(fpm) < 50 ? 0 : fpm/1000));	# no "-0.0"
		me["VS.needle"].setRotation(VS_needle.getValue()*D2R);
		
		#Attitude Indicator
		var pitch = AI_pitch.getValue();
		var roll =  AI_roll.getValue();
		
		me.h_trans.setTranslation(0,pitch*10.63);
		me.h_rot.setRotation(-roll*D2R,me["horizon"].getCenter());
		
		me["rollpointer"].setRotation(-roll*D2R);
		me["rollpointer2"].setTranslation(math.round(Slip_Skid.getValue()*5), 0);
		
		#ILS
		var navsrc = AP_navsource.getValue();
		if(navsrc=="NAV1"){
			var nav0isloc = NAV0_isloc.getValue() or 0;
			if(nav0isloc==1){
				me["LOCGroup"].show();
				var nav0dev = NAV0_defl.getValue() or 0;
				me["loc.pointer"].setTranslation(nav0dev*88,0);
			}else{
				me["LOCGroup"].hide();
			}
			var nav0isgs = NAV0_hasgs.getValue() or 0;
			if(nav0isgs==1){
				me["GSGroup"].show();
				var nav0gs = NAV0_gsdefl.getValue() or 0;
				me["gs.pointer"].setTranslation(0,nav0gs*-129);
			}else{
				me["GSGroup"].hide();
			}
		}else if(navsrc=="NAV2"){
			var nav1isloc = NAV1_isloc.getValue() or 0;
			if(nav1isloc==1){
				me["LOCGroup"].show();
				var nav0dev = NAV1_defl.getValue() or 0;
				me["loc.pointer"].setTranslation(nav0dev*88,0);
			}else{
				me["LOCGroup"].hide();
			}
			var nav1isgs = NAV1_hasgs.getValue() or 0;
			if(nav1isgs==1){
				me["GSGroup"].show();
				var nav0gs = NAV1_gsdefl.getValue() or 0;
				me["gs.pointer"].setTranslation(0,nav0gs*-129);
			}else{
				me["GSGroup"].hide();
			}
		}else{
			me["LOCGroup"].hide();
			me["GSGroup"].hide();
		}
	},
	slow_update: func() {
		if( du_status[0] != 2 and du_status[1] != 2 and du_status[3] != 2 and du_status[4] != 2 ){
			return;
		}
		
		#AUTOPILOT INDICATIONS
		#AP ON
		if(AP_ap1.getValue()==1){
			me["AP"].show();
		}else{
			me["AP"].hide();
		}
		
		var ap_mode_lat=AP_modelat.getValue();
		if(ap_mode_lat=="T/O"){
			me["ap.lat.engaged"].setText("ROLL  HOLD");
		}else if(ap_mode_lat=="HDG"){
			me["ap.lat.engaged"].setText("HDG  HOLD");
		}else if(ap_mode_lat=="LNAV"){
			me["ap.lat.engaged"].setText("LNAV");
		}else if(ap_mode_lat=="ALGN"){
			me["ap.lat.engaged"].setText("LOC*");
		}else if(ap_mode_lat=="LOC"){
			me["ap.lat.engaged"].setText("LOC");
		}else{
			me["ap.lat.engaged"].setText("");
		}
		
		if(AP_lnavarm.getBoolValue()){
			me["ap.lat.armed"].setText("LNAV");
		}else if(AP_locarm.getBoolValue()){
			me["ap.lat.armed"].setText("LOC");
		}else{
			me["ap.lat.armed"].setText("");
		}
		
		var ap_mode_vert=AP_modevert.getValue();
		if(ap_mode_vert=="ALT CAP"){
			me["ap.vert.eng"].setText("ALT*");
			me["ap.vert.value"].hide();
		}else if(ap_mode_vert=="FPA"){
			me["ap.vert.eng"].setText("VNAV PATH");
			me["ap.vert.value"].hide();
		}else if(ap_mode_vert=="ALT HLD"){
			me["ap.vert.eng"].setText("ALT");
			me["ap.vert.value"].hide();
		}else if(ap_mode_vert=="G/S"){
			me["ap.vert.eng"].setText("GS");
			me["ap.vert.value"].hide();
		}else if(ap_mode_vert=="V/S"){
			me["ap.vert.eng"].setText("VS");
			me["ap.vert.value"].show();
			me["ap.vert.value"].setText(sprintf("%4d", math.round(AP_vs.getValue())));
		}else if(ap_mode_vert=="G/A CLB"){
			me["ap.vert.eng"].setText("GA");
			me["ap.vert.value"].hide();
		}else if(ap_mode_vert=="SPD CLB" or ap_mode_vert=="SPD DES"){
			me["ap.vert.eng"].setText("IAS");
			me["ap.vert.value"].show();
			me["ap.vert.value"].setText(sprintf("%3d", math.round(AP_ias.getValue())));
		}else{
			me["ap.vert.eng"].setText("");
			me["ap.vert.value"].hide();
		}
		
			
		me["ap.vert.arm"].setText("GS");
		me["ap.vert.arm"].setVisible(AP_gsarm.getBoolValue());
				
		me["ap-alt"].setText(sprintf("%5d", math.round(AP_alt.getValue())));
		
		var heading=Heading_magnetic.getValue() or 0;
		
		var hdgbugdiff=Heading_bugdiff.getValue();
		me["ap-hdg-bug"].setRotation(hdgbugdiff*(-D2R));
		
		me["ap-hdg"].setText(sprintf("%s", math.round(AP_hdg.getValue() or 0)));
		
		
	
		var nav_source = AP_navsource.getValue();
		me["FMSNAVtext"].setText(nav_source or "---");
		if(nav_source == "NAV1"){
			me["FMSNAVRadial"].setColor(0,1,1);
			me["FMSNAVId"].setColor(0,1,1);
			me["FMSNAVtofrom"].show();	
			me["FMSNAVId"].setText(sprintf("%3.2f", NAV0_freq.getValue()));
			var trgt_radial0 = NAV0_rad.getValue() or 0;
			me["FMSNAVRadial"].setText(sprintf("%3d", math.round(trgt_radial0)));
			if(NAV0_inrange.getValue()==1){
				me["FMSNAVpointer"].show();
				var nav0_radialdiff=heading-trgt_radial0;
				me["FMSNAVpointer"].setRotation(nav0_radialdiff*(-D2R));
				me["FMSNAVdeflectionscale"].setRotation(nav0_radialdiff*(-D2R));
				me["FMSNAVdeviation"].setTranslation(NAV0_defl.getValue()*130, 0);
				if(NAV0_dme_inrange.getValue()==1 and NAV0_dme.getValue() != nil ){
					var nav0_dist = NAV0_dme.getValue() * M2NM;
					if(nav0_dist>=10){
						me["FMSNAVDist"].setText(sprintf("%3d", math.round(nav0_dist)));
					}else{
						me["FMSNAVDist"].setText(sprintf("%2.1f", nav0_dist));
					}
				}else{
					me["FMSNAVDist"].setText("---");
				}
				if(NAV0_tofrom.getValue()==1){
					me["FMSNAVtofrom"].setRotation(180*D2R);
				}else{
					me["FMSNAVtofrom"].setRotation(0);
				}
			}else{
				me["FMSNAVpointer"].hide();
				me["FMSNAVDist"].setText("---");
			}
		}else if(nav_source == "NAV2"){
			me["FMSNAVRadial"].setColor(0,1,1);
			me["FMSNAVId"].setColor(0,1,1);
			me["FMSNAVtofrom"].show();
			me["FMSNAVId"].setText(sprintf("%3.2f", NAV1_freq.getValue()));
			var trgt_radial1 = NAV1_rad.getValue() or 0;
			me["FMSNAVRadial"].setText(sprintf("%3d", math.round(trgt_radial1)));
			if(NAV1_inrange.getValue()==1){
				me["FMSNAVpointer"].show();		
				me["FMSNAVdeviation"].setTranslation(NAV1_defl.getValue()*130, 0);
				var nav1_radialdiff=heading-trgt_radial1;
				me["FMSNAVpointer"].setRotation(nav1_radialdiff*(-D2R));
				me["FMSNAVdeflectionscale"].setRotation(nav1_radialdiff*(-D2R));				
				if(NAV1_dme_inrange.getValue()==1 and NAV1_dme.getValue() != nil){
					var nav1_dist = NAV1_dme.getValue() * M2NM;
					if(nav1_dist>=10){
						me["FMSNAVDist"].setText(sprintf("%3d", math.round(nav1_dist)));
					}else{
						me["FMSNAVDist"].setText(sprintf("%2.1f", nav1_dist));
					}
				}else{
					me["FMSNAVDist"].setText("---");
				}
				if(NAV1_tofrom.getValue()==1){
					me["FMSNAVtofrom"].setRotation(180*D2R);
				}else{
					me["FMSNAVtofrom"].setRotation(0);
				}
			}else{
				me["FMSNAVpointer"].hide();
				me["FMSNAVDist"].setText("---");			
			}
		}else if(nav_source == "FMS"){
			me["FMSNAVRadial"].setColor(1,0,1);
			me["FMSNAVId"].setColor(1,0,1);
			me["FMSNAVpointer"].show();
			var current_wp = RM_cur_wp.getValue();
			if(FMS_valid.getBoolValue() and FMS_crs.getValue() != nil){
				# FMS navigating: magnetic course, distance and deviation from the current leg. Full scale (2 dots)
				# 5 NM en route, 1 NM in the terminal area (UNS-1E training document).
				var fms_crs = FMS_crs.getValue();
				var fms_dist = FMS_dist.getValue() or 0;
				var fms_dev = -(FMS_xtk.getValue() or 0) / (FMS_phase.getValue() == "T" ? 1.0 : 5.0);
				if(fms_dev > 1) fms_dev = 1;
				if(fms_dev < -1) fms_dev = -1;
				me["FMSNAVpointer"].setRotation((fms_crs-heading)*D2R);
				me["FMSNAVdeflectionscale"].setRotation((fms_crs-heading)*D2R);
				me["FMSNAVdeviation"].setTranslation(fms_dev*130, 0);
				me["FMSNAVRadial"].setText(sprintf("%3d", math.round(fms_crs)));
				me["FMSNAVDist"].setText(fms_dist >= 10 ? sprintf("%3d", math.round(fms_dist)) : sprintf("%2.1f", fms_dist));
				me["FMSNAVId"].setText(FMS_to.getValue() or "---");
			}else if(current_wp==-1){
				me["FMSNAVRadial"].setText("---");
			}else{
				var brg = getprop("/autopilot/route-manager/route/wp["~current_wp~"]/leg-bearing-true-deg") or 0;
				var dst = getprop("/autopilot/route-manager/route/wp["~current_wp~"]/leg-distance-nm") or 0;
				var wp_id = getprop("/autopilot/route-manager/route/wp["~current_wp~"]/id") or "---";
				me["FMSNAVRadial"].setText(sprintf("%3d", brg));
				me["FMSNAVDist"].setText(sprintf("%2.1f", dst));
				me["FMSNAVId"].setText(wp_id);
			}
			me["FMSNAVtofrom"].hide();
		}else{
			me["FMSNAVRadial"].setColorFill(1,1,1);
			me["FMSNAVRadial"].setText("---");
			me["FMSNAVDist"].setText("---");
			me["FMSNAVId"].setText("---");
		}
		


		if(ADF0_inrange.getValue()==1){
			me["ADF1text"].show();
			me["ADF1symbol"].show();
			me["ADF1ind"].show();
			var ADF1_bearing=ADF0_brg.getValue();
			me["ADF1ind"].setRotation(ADF1_bearing*D2R);
		}else{
			me["ADF1text"].hide();
			me["ADF1symbol"].hide();
			me["ADF1ind"].hide();
		}
		
		if(ADF1_inrange.getValue()==1){
			me["ADF2text"].show();
			me["ADF2symbol"].show();
			me["ADF2ind"].show();
			var ADF2_bearing=ADF1_brg.getValue();
			me["ADF2ind"].setRotation(ADF2_bearing*D2R);
		}else{
			me["ADF2text"].hide();
			me["ADF2symbol"].hide();
			me["ADF2ind"].hide();
		}

		var dme_distance = DME_dist.getValue() or 0;
		if(dme_distance>=10){
			me["DMEdist"].setText(sprintf("%3d", math.round(dme_distance)));
		}else{
			me["DMEdist"].setText(sprintf("%2.1f", dme_distance));
		}
		
		
			
		me["QNH"].setText(sprintf("%4d", ALT_qnh.getValue()));
		
	},
};


var PFD_display = {
	new: func( i, du_id ) {
		var m = {	parents: [PFD_display],
				i: i,
				canvas:	canvas.new({
					"name": "PFD"~ i,
					"size": [512, 638],
					"view": [512, 638],
					"mipmapping": 1}),
				canvas_avail:	canvas.new({
					"name": "PFD AVAIL"~ i,
					"size": [512, 630],
					"view": [512, 731],
					"mipmapping": 1}),
				main: nil,
				du_id: du_id,
				update: nil,
		};
		m.update = [
			maketimer( 0.02, func() { m.update_base(); } ),
			maketimer( 0.05, func() { m.main.fast_update(); } ),
			maketimer( 0.2,  func() { m.main.slow_update(); } ),
		];
		m.canvas.addPlacement({"node": "du"~ du_id ~".screen"});
		if( du_id < 3 ){
			m.canvas.addPlacement({"node": "du"~ ( du_id + 1 ) ~".screen.PFD"});
		} else {
			m.canvas.addPlacement({"node": "du"~ ( du_id - 1 ) ~".screen.PFD"});
		}
			
		m.canvas_avail.addPlacement({"node": "du"~ du_id ~".avail_screen"});
		
		canvas.parsesvg( m.canvas_avail.createGroup(), instrument_path~"canvas/avail.svg",  {'font-mapper': font_mapper} );
		
		m.main = canvas_PFD_main.new(	m.canvas.createGroup(),	instrument_path~"canvas/pfd/PFD.svg");
		
		return m;
	},
	update_base: func() {
		if ( du_status[ me.du_id - 1 ] == 2) {
			me.main.page.show();
		} else {
			me.main.page.hide();
		}
	}
};

var PFD = nil;

setlistener("sim/signals/fdm-initialized", func {
	PFD = [
		PFD_display.new( 0, 1 ),
		PFD_display.new( 1, 5 ),
	];
	
	foreach( var el; PFD ){
		foreach( var el; el.update ){
			el.simulatedTime = 1;
			el.start();
		}
	}
});
