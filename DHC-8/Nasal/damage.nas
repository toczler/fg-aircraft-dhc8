# DHC-8 damage model
#
# Limits come from /limits of the variant (load factor, Vmo, flap and gear speeds). Above a limit:
#   load factor > limit (2.5 g)            structure overstressed: flaps jam
#   load factor > 1.5 x limit (3.75 g)     structural failure: ailerons gone, most of the elevator gone
#   speed > 1.15 x Vmo for 3 s             aileron flutter: most of the aileron effect gone (factor is an estimate)
#   flaps out > 10 kt above their limit    flaps jam (after 3 s)
#   gear moving > 15 kt above its limit    one leg jams on its way (after 1.5 s)
#   touchdown > 600 ft/min                 hard landing, inspection needed (message only)
#   touchdown > 900 ft/min                 the leg that hit the ground first folds
#   propeller touches the ground           that engine stops
#   airframe scrapes along the ground      sparks and dust (Models/Effects/scrape)
# The gear switches in the FDM (Systems/FDM/*-fcs.xml, channel "Landing Gear") read /dhc-8/damage/gear-*.
# Single legs can also be jammed by hand: menu "Damage and Landing Gear". The alternate extension there frees
# jammed legs (gravity), but neither folded ones nor mechanically blocked ones (gear-jam-* = 2).

var D = "/dhc-8/damage/";
var LEGS = ["nose", "left", "right"];
var LEG_NAMES = {nose: "nose gear", left: "left main gear", right: "right main gear"};
var FACTOR_BREAK = 1.5;      # ultimate load = 1.5 x limit load
var FACTOR_FLUTTER = 1.15;
var SINK_HARD = 600; var SINK_FOLD = 900;     # ft/min
var DT = 0.05;

var t_flutter = 0; var t_flaps = 0; var t_gear = 0; var t_air = 0; var grace = 10;
var overstressed = 0; var broken = 0; var sink = 0; var was_ground = 1; var overspeed_said = 0;
var g_count = 0; var g_break_count = 0;

var num = func(p, d = 0) { var v = getprop(p); return v == nil ? d : num_or(v, d); };
var num_or = func(v, d) { var n = globals.num(v); return n == nil ? d : n; };

var tell = func(text) {
    setprop(D ~ "message", text);
    props.globals.getNode(D ~ "log", 1).addChild("entry").setValue((getprop("/sim/time/gmt-string") or "") ~ "  " ~ text);
    if (getprop("/dhc-8/popups-enabled")) screen.log.write("Damage: " ~ text, 1.0, 0.5, 0.2);
    print("DHC-8 damage: ", text);
};

var reset_timers = func { t_flutter = 0; t_flaps = 0; t_gear = 0; t_air = 0; was_ground = 1; overspeed_said = 0; g_count = 0; g_break_count = 0; };

var repair = func {
    foreach (var l; LEGS) { setprop(D ~ "gear-jam-" ~ l, 0); setprop(D ~ "gear-collapsed-" ~ l, 0); }
    foreach (var p; ["flaps-jam", "aileron-loss", "elevator-loss", "engine-failed[0]", "engine-failed[1]"]) setprop(D ~ p, 0);
    overstressed = 0; broken = 0; reset_timers();
    setprop(D ~ "message", "No damage");
};

var alternate_extension = func {
    var freed = 0; var blocked = "";
    foreach (var l; LEGS) {
        var j = getprop(D ~ "gear-jam-" ~ l);
        if (j == 1) { setprop(D ~ "gear-jam-" ~ l, 0); freed = 1; }
        elsif (j == 2) blocked = LEG_NAMES[l];        # mechanically blocked, e.g. wheel caught by the gear door
    }
    # Uplocks released: the legs fall down by gravity, no hydraulic pressure needed
    setprop("/controls/gear/gear-down", 1); setprop("/controls/gear/gear-down-int", 1);
    tell(blocked != "" ? "alternate gear extension - " ~ blocked ~ " is blocked" : freed ? "alternate gear extension - legs released" : "alternate gear extension");
};

var flap_limit = func(pos) {
    # lowest speed limit of all flap settings that are reached
    var v = nil; var l = props.globals.getNode("/limits");
    if (l == nil) return nil;
    foreach (var c; l.getChildren("max-flap-extension-speed")) {
        var f = c.getValue("flaps"); var s = c.getValue("speed");
        if (f != nil and s != nil and pos >= f - 0.02 and (v == nil or s < v)) v = s;
    }
    return v;
};

# Sparks and dust while scraping along the ground
var scrape = func {
    var fast = num("/velocities/groundspeed-kt") > 12;
    foreach (var sc; SCRAPE) {
        var on = 0;
        if (fast) foreach (var i; sc[1]) if (getprop("/gear/gear[" ~ i ~ "]/wow")) on = 1;
        if (on != sc[2]) { sc[2] = on; setprop(D ~ "scrape/" ~ sc[0], on); }
    }
};

var update = func {
    if (getprop("/sim/freeze/replay-state")) { grace = 3; return; }
    if (!getprop("/sim/sceneryloaded")) { grace = 5; return; }
    if (getprop("/sim/freeze/master") or getprop("/sim/freeze/clock")) { grace = math.max(grace, 0.5); return; }      # also short stops, e.g. for a screenshot
    if (getprop(D ~ "enabled")) scrape();
    if (grace > 0) { grace -= DT; reset_timers(); return; }       # load spikes after start and reposition
    if (!getprop(D ~ "enabled")) return;

    var kt = num("/velocities/airspeed-kt");
    var ground = getprop("/gear/gear[0]/wow") or getprop("/gear/gear[1]/wow") or getprop("/gear/gear[2]/wow");

    # Load factor. Two samples in a row, so that a single spike does not break the aircraft
    var g = num("/fdm/jsbsim/accelerations/Nz", 1);
    var g_max = num("/limits/max-positive-g", 2.5); var g_min = num("/limits/max-negative-g", -1);
    if (!ground and t_air > 2) {
        g_count = (g > g_max + 0.05 or g < g_min - 0.05) ? g_count + 1 : 0;
        g_break_count = (g > g_max * FACTOR_BREAK or g < g_min * FACTOR_BREAK) ? g_break_count + 1 : 0;
        if (g_break_count >= 2 and !broken) {
            broken = 1; overstressed = 1;
            setprop(D ~ "aileron-loss", 1); setprop(D ~ "elevator-loss", 0.8); setprop(D ~ "flaps-jam", 1);
            tell(sprintf("%.1f g - structural failure (ultimate load %.2f g)", g, g_max * FACTOR_BREAK));
        } elsif (g_count >= 2 and !overstressed) {
            overstressed = 1; setprop(D ~ "flaps-jam", 1);
            tell(sprintf("%.1f g - structure overstressed (limit %.1f g), flaps jammed", g, g > 0 ? g_max : g_min));
        }
    }

    # Speed
    var vmo = num("/limits/vne", 242);
    if (kt > vmo + 3 and !overspeed_said) { overspeed_said = 1; tell(sprintf("overspeed %d kt (Vmo %d kt)", kt, vmo)); }
    elsif (kt < vmo - 5) overspeed_said = 0;
    t_flutter = kt > vmo * FACTOR_FLUTTER ? t_flutter + DT : 0;
    if (t_flutter > 3 and getprop(D ~ "aileron-loss") < 0.7) { setprop(D ~ "aileron-loss", 0.7); tell(sprintf("aileron flutter at %d kt, ailerons damaged", kt)); }

    var flaps = num("/surface-positions/flap-pos-norm");
    var vfe = flaps > 0.05 ? flap_limit(flaps) : nil;
    t_flaps = (vfe != nil and kt > vfe + 10) ? t_flaps + DT : 0;
    if (t_flaps > 3 and !getprop(D ~ "flaps-jam")) { setprop(D ~ "flaps-jam", 1); tell(sprintf("flaps out at %d kt (limit %d kt), flaps jammed", kt, vfe)); }

    # Gear in motion too fast
    var vlo = num("/limits/max-gear-extension-speed", 158); var moving = nil; var least = 2;
    forindex (var i; LEGS) {
        var p = num("/gear/gear[" ~ i ~ "]/position-norm");
        if (p > 0.05 and p < 0.95 and !getprop(D ~ "gear-jam-" ~ LEGS[i])) { if (moving == nil) moving = []; append(moving, LEGS[i]); }
    }
    t_gear = (moving != nil and kt > vlo + 15) ? t_gear + DT : 0;
    if (t_gear > 1.5) {
        var l = moving[int(rand() * size(moving))]; setprop(D ~ "gear-jam-" ~ l, 1); t_gear = -999;
        tell(sprintf("landing gear moved at %d kt (limit %d kt), %s jammed", kt, vlo, LEG_NAMES[l]));
    }
    if (moving == nil and t_gear < 0) t_gear = 0;

    # Touchdown: the sink rate of the last moment in the air counts
    if (!ground) { sink = -num("/velocities/vertical-speed-fps") * 60; t_air += DT; }
    elsif (!was_ground and t_air > 2) {
        if (sink > SINK_FOLD) {
            var first = nil; var most = -1;
            forindex (var i; LEGS) {
                var c = num("/gear/gear[" ~ i ~ "]/compression-norm");
                if (getprop("/gear/gear[" ~ i ~ "]/wow") and c > most) { most = c; first = LEGS[i]; }
            }
            if (first != nil) { setprop(D ~ "gear-collapsed-" ~ first, 1); tell(sprintf("touchdown with %d ft/min, %s collapsed", sink, LEG_NAMES[first])); }
        } elsif (sink > SINK_HARD) tell(sprintf("hard landing with %d ft/min, inspection needed", sink));
    }
    if (ground) t_air = 0;
    was_ground = ground;

    # Propeller strike: contact points ENG_n_FAN_BOTTOM
    foreach (var e; [[0, PROP_CONTACT[0]], [1, PROP_CONTACT[1]]]) {
        if (e[1] != nil and getprop("/gear/gear[" ~ e[1] ~ "]/wow") and !getprop(D ~ "engine-failed[" ~ e[0] ~ "]") and num("/engines/engine[" ~ e[0] ~ "]/rpm") > 100) {
            setprop(D ~ "engine-failed[" ~ e[0] ~ "]", 1); tell("propeller strike, engine " ~ (e[0] + 1) ~ " stopped");
        }
    }
};

# Index of the contact points under the propellers: 3 wheels, nose x2, belly x2, top x2, then engine 1 and 2
# (order in Systems/FDM/*ground_reactions.xml)
var PROP_CONTACT = [9, 10];
var SCRAPE = [["nose", [3, 4], 0], ["belly", [5, 6], 0], ["engine-left", [9, 11], 0], ["engine-right", [10, 12], 0], ["wingtip-left", [19], 0], ["wingtip-right", [20], 0]];
foreach (var sc; SCRAPE) setprop(D ~ "scrape/" ~ sc[0], 0);

var timer = maketimer(DT, update); timer.simulatedTime = 1;
setlistener("/sim/signals/fdm-initialized", func(n) { if (n.getBoolValue() and !timer.isRunning) { repair(); grace = 10; timer.start(); print("DHC-8 damage model ready"); } }, 1, 0);
setlistener("/sim/signals/reinit", func(n) { if (n.getBoolValue()) { repair(); grace = 10; } }, 0, 0);

# For key bindings, other scripts and tests: set these to 1
foreach (var c; [["repair", repair], ["alternate-extension", alternate_extension]]) {
    (func(name, f) {
        setprop(D ~ "command/" ~ name, 0);
        setlistener(D ~ "command/" ~ name, func(n) { if (n.getValue()) { n.setValue(0); f(); } }, 0, 0);
    })(c[0], c[1]);
}
