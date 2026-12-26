# DHC-8-100/200/300 ID-802 Advisory Display by Bea Wolf based on
# A3XX Lower ECAM Canvas by Joshua Davidson (Octal450)

# References: see id-802.xml

var id802_main = nil;
var id802_display = nil;

var volts_property = props.globals.getNode("/systems/electrical/outputs/advsy[0]", 1); # TODO Left/Right Display feed from advsy[0]/advsy[1]
var state = 0;	# state 0 = off, 1 = system test, 2 = ready

var sat = props.globals.getNode("/environment/temperature-degc");
var tas = props.globals.getNode("/instrumentation/airspeed-indicator/true-speed-kt", 1);

var sat_tas = props.globals.initNode("/instrumentation/id-802[0]/sat-tas", 0, "BOOL"); # 0 = sat (default), 1 = tas (TAS switchlight pressed, momentary action)

var wow = props.globals.getNode("/gear/gear[1]/wow");

var ap = {
	lat:	props.globals.getNode("/it-autoflight/mode/lat"),
	vert:	props.globals.getNode("/it-autoflight/mode/vert"),
	settings: {
		vs:	props.globals.getNode("/it-autoflight/input/vs"),
		ias:	props.globals.getNode("/it-autoflight/input/kts", 1),
	},
};

var canvas_id802_base = {
	init: func(canvas_group, file) {
		var font_mapper = func(family, weight) {
			return "LiberationFonts/LiberationSans-Regular.ttf";
		};

		canvas.parsesvg(canvas_group, file, {"font-mapper": font_mapper});

		var svg_keys = me.getKeys();
		
		foreach(var key; svg_keys) {
			me[key] = canvas_group.getElementById(key);
		}

		me.page = canvas_group;

		return me;
	},
	getKeys: func() {
		return [];
	},
	update: func() {
		if ( volts_property.getDoubleValue() > 15.0 ) {
			if( !state ) state = 1;
			id802_main.page.show();
			id802_main.update();
		} else {
			id802_main.page.hide();
			state = 0;	# system test again after the next power-up
		}
	},
};

var canvas_id802_main = {
	new: func(canvas_group, file) {
		var m = { parents: [canvas_id802_main,canvas_id802_base] };
		m.init(canvas_group, file);

		return m;
	},
	getKeys: func() {
		return [ "op_msg", "sat_tas", "lat_act_mode", "vert_act_mode" ];
	},
	clear_op_msg: func{
		me["op_msg"].setText("");
	},
	update: func() {	
		if( !sat_tas.getBoolValue() ){
			# Default: Show SAT
			me["sat_tas"].setText( sprintf("%+2d", math.round( sat.getDoubleValue() ) ) ~"c SAT" );
		} else {
			# TAS Switchlight pressed: Show TAS
			me["sat_tas"].setText( sprintf("%3d", math.round( tas.getDoubleValue() ) ) ~" TAS" );
		}
		if( state == 1 ){
			state = 2;
			me["op_msg"].setText("SYSTEM TEST");
			me.timer_clear_op_msg( 30 + rand() * 10 );
		}
		
		#	Lateral Active Mode
		var lat = ap.lat.getValue();
		if( lat == "HDG" ){
			me["lat_act_mode"].setText( "HDG SEL" );
		} else {
			me["lat_act_mode"].setText( lat );
		}
		
		#	Vertical Active Mode
		var vert = ap.vert.getValue();
		if( vert == "V/S" ){
			# VS Mode
			me["vert_act_mode"].setText("VS "~ math.round( ap.settings.vs.getDoubleValue(), 100 )~" FPM");
		} elsif( vert =="SPD CLB" or vert == "SPD DES" ){
			# IAS Mode
			me["vert_act_mode"].setText("IAS "~ math.round( ap.settings.ias.getDoubleValue(), 1 )~" KTS");
		} else {
			me["vert_act_mode"].setText( vert );
		}
	},
	mom_op_msg: func( msg ){
		if( msg == "ongnd" ){
			me["op_msg"].setText("ACFT ON GND");
		} elsif( msg == "enginh" ){
			me["op_msg"].setText("ENGAGE INHIBIT");
		}
		me.timer_clear_op_msg( 1.0 );
	},
	timer_clear_op_msg: func( time ){
		me.op_timer = maketimer( time, func { me.clear_op_msg(); } );
		me.op_timer.singleShot = 1;
		me.op_timer.simulatedTime = 1;
		me.op_timer.start();
	},
};

var id802_update = maketimer( 0.1, func(){ canvas_id802_base.update() } );
id802_update.simulatedTime = 1;

setlistener("sim/signals/fdm-initialized", func {
	id802_display = canvas.new({
		"name": "ID-802",
		"size": [640, 256],
		"view": [640, 256],
		"mipmapping": 1
	});
	id802_display.addPlacement({"node": "id_802.display"});
	id802_display.addPlacement({"node": "id_802.display", "texture": "emissive"});   # next: glows (2024.1: no texture of this name)

	id802_main = canvas_id802_main.new(id802_display.createGroup(), "Aircraft/DHC-8/Models/Cockpit/Instruments/ID-802/id-802-display.svg");

	id802_update.start();
});
