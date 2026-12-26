extends Node
## The Sfx autoload: the game's sound effects (Aryan's idea in #51). A part
## clicking into its slot, a cable plugging in, a wrong move, a task finished,
## menu buttons, the PC booting and its fans spinning up.
##
## Every sound is made here from a few layers of tones and noise, so the game
## carries no audio files (nothing to license). They are all built once, on
## another thread as the game starts: sample by sample takes a tenth of a
## second on a laptop and longer in the headset, too long for one frame. One
## that isn't ready yet is skipped: nothing ever waits for a sound.
##
## Missions don't call this. It listens to signals that already exist, wiring
## each node as it enters the tree:
##   SnapZone   snapped -> the part's own sound (PART_SOUNDS), rejected and
##              blocked -> "wrong", refused -> "refuse", removed -> "unplug",
##              probed -> "probe"
##   GrabbablePart   dropped -> "place", for one set down on Open World's desk
##   the grabbers   part_grabbed -> "pickup"
##   MonitorScreen   boot_started -> "boot" and "fan", then "hum" until the
##              monitor goes off or the player leaves. beeped -> "post_beep",
##              or "post_beep_long" for a PC that fails its memory test
##   a mission   result_shown -> "done", or "act_done" for the end of an act,
##              then a "star" for each star. jobs_finished -> the job tile by
##              tile, then shared: how much shorter it is, by ear
##   PacketFlow   packet_arrived -> "packet", a note for each number, in the
##              order they come. message_delivered -> the same notes in the
##              right order. path_lost -> "packet_lost", path_back -> "link_up"
##   LinkLight   lit -> "link_up", went_out -> "link_down"
##   TrainingManager module_completed -> "done" (after the boot, if one plays),
##              mistake_noted -> "wrong", or "zap" for a part touched without
##              the wrist strap, with a tiny spark
##   any Button, and a mission's I'm stuck and Back to menu plates
##              pressed -> "click", or "ui_back" for the ones that go back
## Anything else asks for one by name, if this autoload is there:
##   var sfx := get_node_or_null("/root/Sfx")
##   if sfx: sfx.play("power_switch", strip)
## Only the player makes noise. Cables that start plugged in, a saved desk and
## parts sent home use the same signals, so a slot is only heard about a part
## that was let go in the same frame, or that is pulled out by a hand.
## A cable's own `plugged` only fires once both ends are in, so each plug's
## click comes from the port (SnapZone) it goes into instead.
##
## Sounds in the world (snaps, cables, the boot) come from where they happen
## (AudioStreamPlayer3D); menu clicks and "done" are flat (AudioStreamPlayer).
## A few players are made up front and reused, so playing a sound makes no
## nodes and allocates nothing.
##
## Volume: everything plays on its own bus, "Sfx", whose level is the Settings
## page's "Sound volume" (SaveService setting "volume", 0 to 100 as text like
## "desk_height"). It is applied at start-up and whenever the save changes.

const SnapZone := preload("res://scripts/snap_zone.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const Cable := preload("res://scripts/parts/cable.gd")
const MonitorScreen := preload("res://scripts/parts/monitor_screen.gd")
const BackButton := preload("res://scripts/ui/back_button.gd")
const HintButton := preload("res://scripts/ui/hint_button.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

const BUS := &"Sfx"
## The save's settings key, and its value on a fresh save (percent).
const SETTING := "volume"
const DEFAULT_VOLUME := 70
const MIX_RATE := 22050
## How many sounds can play at once, in the world and flat.
const WORLD_PLAYERS := 6
const FLAT_PLAYERS := 3
## How far world sounds carry: full level within UNIT_SIZE meters.
const UNIT_SIZE := 1.5
const MAX_DISTANCE := 10.0
## How far a sound at the side goes to one ear (1 is all the way): a laptop's
## two speakers would throw it hard left or right.
const PANNING := 0.6
## The bus never gets louder than this (dB), however many sounds play at once.
const CEILING_DB := -3.0

## The sounds. Each is a list of layers that are added together:
##   at, len      when it starts and how long it lasts (seconds)
##   hz           [from, to]: a tone sliding between the two pitches
##   noise        [from, to]: instead of a tone, soft noise with its top end
##                (low-pass cutoff, Hz) sliding between the two
##   gain         how loud (1 is full scale; every sound here stays quiet)
##   above        noise only: cuts what's under this (Hz), for a thin, bright tick
##   times, every the layer again, this often, this many seconds apart
##   attack       seconds to fade in (default 3 ms, so nothing clicks)
##   fade         how fast it dies away after the attack: 2 drops quickly,
##                1 evenly, under 1 holds then falls (default 2)
##   buzz         adds odd harmonics, for a soft reedy tone instead of a
##                pure one (the endings' chord)
const RECIPES := {
	# A small, crisp tick for menu buttons.
	"click": [
		{"at": 0.0, "len": 0.03, "hz": [1700.0, 1300.0], "gain": 0.12, "attack": 0.001},
		{"at": 0.0, "len": 0.012, "noise": [5000.0, 2500.0], "gain": 0.08, "attack": 0.0005},
	],
	# A part seating in its slot: a click on top of a small, low knock.
	"snap": [
		{"at": 0.0, "len": 0.012, "noise": [6000.0, 3000.0], "gain": 0.3, "attack": 0.0005},
		{"at": 0.0, "len": 0.035, "hz": [2300.0, 1700.0], "gain": 0.12, "attack": 0.001},
		{"at": 0.004, "len": 0.07, "hz": [210.0, 140.0], "gain": 0.28, "attack": 0.002},
	],
	# A plug going into a port: a dull push, then the latch catching.
	"plug": [
		{"at": 0.0, "len": 0.06, "hz": [170.0, 115.0], "gain": 0.26, "attack": 0.003},
		{"at": 0.0, "len": 0.02, "noise": [1800.0, 900.0], "gain": 0.16},
		{"at": 0.055, "len": 0.01, "noise": [7000.0, 4000.0], "gain": 0.26, "attack": 0.0005},
		{"at": 0.055, "len": 0.03, "hz": [2600.0, 2200.0], "gain": 0.09, "attack": 0.001},
	],
	# Back to the menu, or a page back: the same tick, lower.
	"ui_back": [
		{"at": 0.0, "len": 0.04, "hz": [1150.0, 850.0], "gain": 0.12, "attack": 0.001},
		{"at": 0.0, "len": 0.014, "noise": [3500.0, 1800.0], "gain": 0.07, "attack": 0.0005},
	],
	# Memory: its two latches close one after the other, the second firmer.
	# One click on a real board means the stick isn't in yet.
	"snap_ram": [
		{"at": 0.0, "len": 0.012, "noise": [7000.0, 4000.0], "gain": 0.2, "attack": 0.0005},
		{"at": 0.0, "len": 0.035, "hz": [520.0, 400.0], "gain": 0.12, "attack": 0.001},
		{"at": 0.085, "len": 0.014, "noise": [6500.0, 3000.0], "gain": 0.32, "attack": 0.0005},
		{"at": 0.085, "len": 0.05, "hz": [430.0, 330.0], "gain": 0.16, "attack": 0.001},
		{"at": 0.087, "len": 0.06, "hz": [200.0, 145.0], "gain": 0.16, "attack": 0.002},
	],
	# A CPU drops in with no force at all; then its lever comes down.
	"snap_cpu": [
		{"at": 0.0, "len": 0.01, "noise": [6000.0, 3500.0], "gain": 0.09, "attack": 0.0005},
		{"at": 0.0, "len": 0.025, "hz": [900.0, 700.0], "gain": 0.04, "attack": 0.001},
		{"at": 0.12, "len": 0.09, "noise": [1400.0, 3000.0], "gain": 0.07, "attack": 0.05, "above": 500.0},
		{"at": 0.21, "len": 0.014, "noise": [4500.0, 2200.0], "gain": 0.2, "attack": 0.0005},
		{"at": 0.21, "len": 0.08, "hz": [250.0, 190.0], "gain": 0.14, "attack": 0.002},
	],
	# A graphics card, a power supply, a cooler: weight, then a latch.
	"snap_heavy": [
		{"at": 0.0, "len": 0.16, "hz": [150.0, 85.0], "gain": 0.27, "attack": 0.003},
		{"at": 0.0, "len": 0.09, "hz": [310.0, 190.0], "gain": 0.14, "attack": 0.002},
		{"at": 0.0, "len": 0.04, "noise": [2500.0, 900.0], "gain": 0.18},
		{"at": 0.075, "len": 0.014, "noise": [6000.0, 3000.0], "gain": 0.18, "attack": 0.0005},
		{"at": 0.075, "len": 0.03, "hz": [950.0, 750.0], "gain": 0.06, "attack": 0.001},
	],
	# An Ethernet plug: its little plastic clip, thin and bright.
	"plug_small": [
		{"at": 0.0, "len": 0.01, "noise": [8000.0, 5000.0], "gain": 0.34, "attack": 0.0005, "above": 1800.0},
		{"at": 0.0, "len": 0.024, "hz": [1550.0, 1200.0], "gain": 0.1, "attack": 0.001},
		{"at": 0.032, "len": 0.016, "noise": [6000.0, 3500.0], "gain": 0.2, "attack": 0.0005, "above": 1500.0},
	],
	# A power plug: a longer, deeper push, with no ring to it.
	"plug_power": [
		{"at": 0.0, "len": 0.045, "noise": [3000.0, 1000.0], "gain": 0.2},
		{"at": 0.012, "len": 0.12, "hz": [190.0, 120.0], "gain": 0.3, "attack": 0.003},
		{"at": 0.012, "len": 0.07, "hz": [390.0, 250.0], "gain": 0.12, "attack": 0.002},
	],
	# A thing set down on the desk: a soft tap on wood.
	"place": [
		{"at": 0.0, "len": 0.1, "hz": [140.0, 95.0], "gain": 0.22, "attack": 0.002},
		{"at": 0.0, "len": 0.05, "hz": [300.0, 220.0], "gain": 0.14, "attack": 0.001},
		{"at": 0.0, "len": 0.03, "noise": [1500.0, 600.0], "gain": 0.14, "attack": 0.001},
	],
	# A tile of work put on a machine.
	"tile": [
		{"at": 0.0, "len": 0.012, "noise": [5500.0, 3000.0], "gain": 0.18, "attack": 0.0005, "above": 1200.0},
		{"at": 0.0, "len": 0.055, "hz": [620.0, 540.0], "gain": 0.16, "attack": 0.001},
	],
	# Something picked up: barely there.
	"pickup": [
		{"at": 0.0, "len": 0.022, "noise": [4000.0, 2500.0], "gain": 0.07, "attack": 0.001},
		{"at": 0.0, "len": 0.05, "hz": [420.0, 540.0], "gain": 0.06, "attack": 0.002},
	],
	# The screwdriver's ratchet.
	"screw": [
		{"at": 0.0, "len": 0.012, "noise": [7000.0, 4000.0], "gain": 0.22, "attack": 0.0005, "above": 1200.0, "times": 5, "every": 0.048},
		{"at": 0.0, "len": 0.024, "hz": [720.0, 640.0], "gain": 0.07, "attack": 0.001, "times": 5, "every": 0.048},
	],
	# Two strokes of a cloth.
	"wipe": [
		{"at": 0.0, "len": 0.145, "noise": [3800.0, 2200.0], "gain": 0.2, "attack": 0.05, "fade": 1.3, "above": 700.0},
		{"at": 0.145, "len": 0.15, "noise": [4200.0, 2400.0], "gain": 0.18, "attack": 0.04, "fade": 1.3, "above": 900.0},
	],
	# Thermal paste out of its tube: a soft squeeze.
	"paste": [
		{"at": 0.0, "len": 0.25, "noise": [1100.0, 500.0], "gain": 0.2, "attack": 0.05, "fade": 1.2, "above": 200.0},
		{"at": 0.0, "len": 0.2, "hz": [230.0, 160.0], "gain": 0.06, "attack": 0.03, "fade": 1.2},
	],
	# The wrist strap's snap fastener.
	"strap": [
		{"at": 0.0, "len": 0.01, "noise": [9000.0, 5000.0], "gain": 0.24, "attack": 0.0005, "above": 2000.0},
		{"at": 0.055, "len": 0.015, "noise": [5200.0, 3000.0], "gain": 0.26, "attack": 0.0005, "above": 1000.0},
		{"at": 0.055, "len": 0.04, "hz": [820.0, 620.0], "gain": 0.08, "attack": 0.001},
	],
	# Static: three tiny sparks.
	"zap": [
		{"at": 0.0, "len": 0.008, "noise": [10000.0, 8000.0], "gain": 0.9, "attack": 0.0003, "above": 2800.0},
		{"at": 0.017, "len": 0.007, "noise": [10000.0, 8000.0], "gain": 0.65, "attack": 0.0003, "above": 2800.0},
		{"at": 0.031, "len": 0.014, "noise": [10000.0, 6000.0], "gain": 0.5, "attack": 0.0003, "above": 2500.0},
	],
	# A switch with some weight: the PC's power button.
	"power_switch": [
		{"at": 0.0, "len": 0.014, "noise": [5000.0, 2500.0], "gain": 0.26, "attack": 0.0005},
		{"at": 0.004, "len": 0.075, "hz": [220.0, 145.0], "gain": 0.26, "attack": 0.002},
		{"at": 0.045, "len": 0.012, "noise": [7000.0, 4500.0], "gain": 0.12, "attack": 0.0005, "above": 1500.0},
	],
	# A link light coming on: two quick rising blips. And going dark.
	"link_up": [
		{"at": 0.0, "len": 0.06, "hz": [880.0, 880.0], "gain": 0.1, "attack": 0.003},
		{"at": 0.06, "len": 0.09, "hz": [1318.5, 1318.5], "gain": 0.1, "attack": 0.003},
	],
	"link_down": [
		{"at": 0.0, "len": 0.07, "hz": [659.25, 659.25], "gain": 0.12, "attack": 0.003},
		{"at": 0.07, "len": 0.11, "hz": [440.0, 440.0], "gain": 0.12, "attack": 0.003},
	],
	# A packet arriving: a short pluck. Its number sets the note (note_for).
	"packet": [
		{"at": 0.0, "len": 0.13, "hz": [523.25, 523.25], "gain": 0.16, "attack": 0.002},
		{"at": 0.0, "len": 0.07, "hz": [1046.5, 1046.5], "gain": 0.04, "attack": 0.002},
	],
	# Packets with no way through: the note slides down.
	"packet_lost": [
		{"at": 0.0, "len": 0.26, "hz": [523.25, 261.6], "gain": 0.15, "attack": 0.004, "fade": 1.4},
		{"at": 0.0, "len": 0.18, "hz": [1046.5, 523.25], "gain": 0.035, "attack": 0.004, "fade": 1.4},
	],
	# One star on the results: a small, clean ping. Three make a chord.
	"star": [
		{"at": 0.0, "len": 0.24, "hz": [1046.5, 1046.5], "gain": 0.1, "attack": 0.002},
		{"at": 0.0, "len": 0.1, "hz": [2093.0, 2093.0], "gain": 0.025, "attack": 0.002},
	],
	# The task that ends an act: "done", slower and fuller.
	"act_done": [
		{"at": 0.0, "len": 1.2, "hz": [261.63, 261.63], "gain": 0.13, "attack": 0.006},
		{"at": 0.14, "len": 1.1, "hz": [392.0, 392.0], "gain": 0.11, "attack": 0.006},
		{"at": 0.28, "len": 1.05, "hz": [523.25, 523.25], "gain": 0.11, "attack": 0.006},
		{"at": 0.42, "len": 1.0, "hz": [659.25, 659.25], "gain": 0.1, "attack": 0.006},
		{"at": 0.56, "len": 1.0, "hz": [1046.5, 1046.5], "gain": 0.09, "attack": 0.006},
	],
	# A PC's little speaker: one short beep when all is well (a moment after
	# the part that fixed it goes in), three long ones for bad memory.
	"post_beep": [
		{"at": 0.35, "len": 0.13, "hz": [1000.0, 1000.0], "gain": 0.08, "attack": 0.004, "fade": 0.3},
	],
	"post_beep_long": [
		{"at": 0.0, "len": 0.45, "hz": [1000.0, 1000.0], "gain": 0.08, "attack": 0.004, "fade": 0.15, "times": 3, "every": 0.8},
	],
	# The fans once they have settled. Loops (LOOPS).
	"hum": [
		{"at": 0.0, "len": 2.0, "noise": [700.0, 700.0], "gain": 0.05, "above": 120.0},
		{"at": 0.0, "len": 2.0, "hz": [118.0, 118.0], "gain": 0.012},
		{"at": 0.0, "len": 2.0, "hz": [236.0, 236.0], "gain": 0.006},
	],
	# A plug or part pulled back out: a soft, rising pop.
	"unplug": [
		{"at": 0.0, "len": 0.025, "noise": [2500.0, 4500.0], "gain": 0.14},
		{"at": 0.0, "len": 0.06, "hz": [700.0, 1100.0], "gain": 0.1, "attack": 0.004},
	],
	# A wrong move: two soft, low notes going down. A class of thirty shouldn't
	# hear someone get it wrong. The soft overtones are for small speakers,
	# which hardly play the notes themselves.
	"wrong": [
		{"at": 0.0, "len": 0.13, "hz": [196.0, 185.0], "gain": 0.17, "attack": 0.01, "fade": 1.6},
		{"at": 0.0, "len": 0.12, "hz": [392.0, 370.0], "gain": 0.07, "attack": 0.01, "fade": 1.6},
		{"at": 0.0, "len": 0.08, "hz": [588.0, 555.0], "gain": 0.02, "attack": 0.01, "fade": 1.6},
		{"at": 0.11, "len": 0.17, "hz": [156.0, 147.0], "gain": 0.16, "attack": 0.01, "fade": 1.6},
		{"at": 0.11, "len": 0.15, "hz": [312.0, 294.0], "gain": 0.08, "attack": 0.01, "fade": 1.6},
		{"at": 0.11, "len": 0.1, "hz": [468.0, 441.0], "gain": 0.025, "attack": 0.01, "fade": 1.6},
	],
	# Turned away, but not a mistake (a machine that isn't ready yet): one
	# plain note, neither up nor down.
	"refuse": [
		{"at": 0.0, "len": 0.15, "hz": [294.0, 294.0], "gain": 0.16, "attack": 0.005},
		{"at": 0.0, "len": 0.09, "hz": [588.0, 588.0], "gain": 0.05, "attack": 0.005},
	],
	# The multimeter's beep as it reads.
	"probe": [
		{"at": 0.0, "len": 0.11, "hz": [1480.0, 1480.0], "gain": 0.08, "attack": 0.004, "fade": 0.35},
	],
	# A task finished: four rising notes, like a small bell.
	"done": [
		{"at": 0.0, "len": 0.3, "hz": [523.25, 523.25], "gain": 0.13, "attack": 0.004},
		{"at": 0.0, "len": 0.2, "hz": [1046.5, 1046.5], "gain": 0.03, "attack": 0.004},
		{"at": 0.1, "len": 0.3, "hz": [659.25, 659.25], "gain": 0.13, "attack": 0.004},
		{"at": 0.1, "len": 0.2, "hz": [1318.5, 1318.5], "gain": 0.03, "attack": 0.004},
		{"at": 0.2, "len": 0.3, "hz": [783.99, 783.99], "gain": 0.13, "attack": 0.004},
		{"at": 0.2, "len": 0.2, "hz": [1568.0, 1568.0], "gain": 0.03, "attack": 0.004},
		{"at": 0.3, "len": 0.5, "hz": [1046.5, 1046.5], "gain": 0.15, "attack": 0.004, "fade": 1.6},
		{"at": 0.3, "len": 0.35, "hz": [2093.0, 2093.0], "gain": 0.03, "attack": 0.004},
	],
	# The PC switching on: the power relay's thump, the start-up test's one
	# short beep, then a soft, warm chord as it comes up.
	"boot": [
		{"at": 0.0, "len": 0.16, "hz": [95.0, 55.0], "gain": 0.3, "attack": 0.004},
		{"at": 0.0, "len": 0.02, "noise": [1200.0, 600.0], "gain": 0.12},
		{"at": 0.32, "len": 0.12, "hz": [1000.0, 1000.0], "gain": 0.07, "attack": 0.004, "fade": 0.4},
		{"at": 0.55, "len": 0.85, "hz": [392.0, 392.0], "gain": 0.07, "attack": 0.25, "fade": 1.2},
		{"at": 0.55, "len": 0.85, "hz": [587.33, 587.33], "gain": 0.05, "attack": 0.3, "fade": 1.2},
		{"at": 0.55, "len": 0.85, "hz": [783.99, 783.99], "gain": 0.04, "attack": 0.35, "fade": 1.2},
	],
	# The fans spinning up: a low hum rising in pitch with a soft rush of air,
	# then easing off so it doesn't drone.
	"fan": [
		{"at": 0.0, "len": 1.4, "hz": [35.0, 105.0], "gain": 0.16, "attack": 0.7, "fade": 1.0},
		{"at": 0.0, "len": 1.4, "hz": [70.0, 210.0], "gain": 0.05, "attack": 0.7, "fade": 1.0},
		{"at": 0.0, "len": 1.4, "noise": [250.0, 1400.0], "gain": 0.12, "attack": 0.8, "fade": 1.0},
	],
	# For the endings: a small relay, and a slow, open chord under it all.
	"relay": [
		{"at": 0.0, "len": 0.008, "noise": [6000.0, 3500.0], "gain": 0.26, "attack": 0.0005, "above": 1200.0},
		{"at": 0.0, "len": 0.03, "hz": [360.0, 270.0], "gain": 0.12, "attack": 0.001},
	],
	"finale_pad": [
		{"at": 0.0, "len": 6.0, "hz": [98.0, 98.0], "gain": 0.05, "attack": 1.8, "fade": 1.3, "buzz": true},
		{"at": 0.0, "len": 6.0, "hz": [147.0, 147.0], "gain": 0.04, "attack": 2.1, "fade": 1.3, "buzz": true},
		{"at": 0.0, "len": 6.0, "hz": [196.0, 196.0], "gain": 0.04, "attack": 2.4, "fade": 1.3},
		{"at": 0.0, "len": 6.0, "hz": [246.94, 246.94], "gain": 0.04, "attack": 2.8, "fade": 1.3},
		{"at": 0.0, "len": 6.0, "hz": [392.0, 392.0], "gain": 0.035, "attack": 3.2, "fade": 1.3},
	],
}
## The sounds that go on until they're stopped: their layers don't fade, and the
## end runs into the start.
const LOOPS := ["hum"]
const LOOP_OVER_S := 0.25
## Flat sounds that belong to the scene they play in, and stop with it. The other
## flat ones are short: a click, a chime.
const OF_THE_SCENE := [&"finale_pad"]
## Long, low sounds need fewer samples a second: less time to build, less memory.
const RATES := {"hum": 11025, "finale_pad": 5512}
## The fans' hum fades in under "fan" (seconds), and after a while it's nearly
## gone: after this long, by this much (dB).
const HUM_IN_S := 1.4
const HUM_SETTLES_S := 10.0
const HUM_SETTLED_DB := -6.0
## What going into a slot sounds like, by part type (or by the tool a step
## needs). A part that isn't here gets "snap", a cable's plug "plug".
const PART_SOUNDS := {
	&"ram": &"snap_ram", &"cpu": &"snap_cpu",
	&"gpu": &"snap_heavy", &"psu": &"snap_heavy", &"motherboard": &"snap_heavy", &"cooler": &"snap_heavy",
	&"rack_unit": &"snap_heavy", &"side_panel": &"snap_heavy", &"case": &"snap_heavy",
	&"ethernet": &"plug_small", &"wan": &"plug_small", &"link": &"plug_small", &"fan_plug": &"plug_small", &"sata": &"plug_small",
	&"hdmi": &"plug", &"usb": &"plug",
	&"power_plug": &"plug_power", &"wall_plug": &"plug_power", &"power_cable": &"plug_power",
	&"atx24": &"plug_power", &"eps8": &"plug_power", &"pcie8": &"plug_power", &"12v2x6": &"plug_power",
	&"sata_power": &"plug_power", &"ac": &"plug_power", &"mains": &"plug_power",
	&"tower": &"place", &"monitor": &"place", &"keyboard": &"place", &"mouse": &"place", &"input": &"place",
	&"message": &"place", &"packet": &"place",
	&"job": &"tile", &"serial_job": &"tile", &"parallel_job": &"tile", &"data": &"tile",
	&"finger": &"power_switch",
	&"screwdriver": &"screw", &"cloth": &"wipe", &"thermal_paste": &"paste", &"wrist_strap": &"strap",
}
## A little higher or lower each time (up to this share of the pitch), so the
## same part twice isn't the same sound twice.
const SPREAD := {
	&"snap": 0.05, &"snap_ram": 0.04, &"snap_cpu": 0.03, &"snap_heavy": 0.04, &"plug": 0.05, &"plug_small": 0.06,
	&"plug_power": 0.04, &"unplug": 0.06, &"place": 0.06, &"pickup": 0.08, &"screw": 0.05, &"wipe": 0.06,
	&"paste": 0.04, &"strap": 0.03, &"zap": 0.06, &"click": 0.02, &"ui_back": 0.02,
}
## Other names for some of them: the ones in the design's sound list.
const ALSO := {
	&"snap_part": &"snap", &"miss": &"wrong", &"wait": &"refuse", &"task_done": &"done", &"fan_loop": &"hum", &"ui_press": &"click", &"fan_up": &"fan",
}
## A scale with no sour notes in it, in semitones: packet 1 is C, then D, E, G, A.
const SCALE := [0, 2, 4, 7, 9]
const STAR_PITCH := [1.0, 1.26, 1.498]
## Seconds between the notes when a message plays back in order, and between
## the stars.
const NOTE_S := 0.11
const STAR_S := 0.13
## When the stars start, after "done" or "act_done" does.
const DONE_S := 0.75
const ACT_DONE_S := 1.4
## The shared job, by ear: its tiles one after another and then side by side fit
## in this long, with a pause between.
const JOBS_S := 2.0
const JOBS_PAUSE_S := 0.3
## A link light is heard this soon after the player's hand (seconds), and this
## long after the plug, so the two don't run together.
const HAND_S := 0.25
const LINK_AFTER_S := 0.12
## How long the spark shows (seconds), and its size (meters).
const SPARK_S := 0.06
const SPARK_SIZE := 0.05
## How many sounds `recent` remembers.
const REMEMBERED := 32

## A sound started: its name, and where (a Vector3) or null when flat. For
## tests and debugging; nothing in the game needs it.
signal played(sound: StringName, at)

## The last sounds that started, oldest first. For tests and debugging.
var recent: Array[StringName] = []

## The volume, 0 (silent) to 1, as on the Settings page.
var volume := DEFAULT_VOLUME / 100.0

## The sounds that are ready. Two threads use this while they are being built,
## so only with _lock.
var _streams := {}
var _lock := Mutex.new()
## The thread's task building the sounds (-1 once they're all there).
var _building := -1
## The game is closing: the thread stops after the sound it's on.
var _closing := false
var _world: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _next_world := 0
var _next_flat := 0
## The frame and the pitch each sound last played on: the same sound twice in
## one frame (both lights of a cable) is heard once.
var _last_frame := {}
var _last_pitch := {}
## A PC that starts in the frame its scene loads was left on (a saved Open
## World desk): not heard.
var _quiet_until := -1
## The part the player let go of last (its instance id), and in which frame.
var _dropped := 0
var _dropped_frame := -1
## Where the player last took hold of a part, and in which frame.
var _grabbed_at := Vector3.ZERO
var _grabbed_frame := -1
## The slot that last had a say about a part, for a mistake's place.
var _last_slot := Vector3.ZERO
var _manager: Node
## The static spark: one small star, and how much longer it shows (seconds).
var _spark: MeshInstance3D
var _spark_left := 0.0
## Sounds waiting their turn, so an ending isn't one heap of them: [[when,
## sound, at, pitch, db], ...], the time now, and when the last one is over
## (seconds since the line started).
var _line := []
var _line_now := 0.0
var _line_end := 0.0
## The fans of the PC that's on: a player of their own, the monitor they came on
## with, and what turns them up and down.
var _hum: AudioStreamPlayer3D
var _hum_of: Node3D = null
var _hum_fade: Tween
## A link's light, or its packets, about to be heard ("" for none).
var _link_sound := &""
var _link_at := Vector3.ZERO
var _link_left := 0.0
## When the player last let go of a part or took hold of one (milliseconds).
var _hand_ms := -100000
## "done" waits while the PC boots, and plays when the boot ends.
var _done_waiting := false
## The mission that says itself when its results show (result_shown).
var _teller: Node = null
var _boot_frame := -1
var _bus := -1
## No sound card (headless runs, the tests): the Dummy driver never mixes,
## so a started sound would never be cleared. Everything but the start runs.
var _silent := false


func _ready() -> void:
	_silent = AudioServer.get_driver_name() == "Dummy"
	_building = WorkerThreadPool.add_task(_build_all, false, "Sfx sounds")
	_bus = _make_bus()
	for i in WORLD_PLAYERS:
		_world.append(_world_player("World%d" % i))
	_hum = _world_player("Hum")
	for i in FLAT_PLAYERS:
		var p := AudioStreamPlayer.new()
		p.name = "Flat%d" % i
		p.bus = BUS
		add_child(p)
		_flat.append(p)
	_spark = _make_spark()
	add_child(_spark)
	set_process(false)
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		saves.profile_changed.connect(apply_saved_volume)
	apply_saved_volume()
	_manager = get_node_or_null("/root/TrainingManager")
	if _manager:
		_manager.module_completed.connect(_on_module_completed)
		_manager.mistake_noted.connect(_on_mistake)
		_manager.mission_started.connect(_forget_done.unbind(1))
		_manager.mission_left.connect(_leave_the_room.unbind(1))
	get_tree().scene_changed.connect(_leave_the_room)
	get_tree().node_added.connect(watch)
	# Anything already in the tree (the first scene loads with the autoloads).
	for node in get_tree().root.find_children("*", "", true, false):
		watch(node)


func _world_player(player_name: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = player_name
	p.bus = BUS
	p.unit_size = UNIT_SIZE
	p.max_distance = MAX_DISTANCE
	p.panning_strength = PANNING
	# The recipe says how loud it is: nearer isn't louder than that. And no
	# filter for the distance: everything is within a few steps.
	p.max_db = 0.0
	p.attenuation_filter_cutoff_hz = 20500.0
	add_child(p)
	return p


func _exit_tree() -> void:
	_closing = true
	_finish_building()


## Runs on another thread, the menus' click first.
func _build_all() -> void:
	for sound in RECIPES:
		if _closing:
			return
		var stream := build(RECIPES[sound], RATES.get(sound, MIX_RATE), sound in LOOPS)
		_lock.lock()
		_streams[StringName(sound)] = stream
		_lock.unlock()


## Waits for the sounds if they're still being built. Only for the tests, the
## tools and the way out: playing never waits.
func _finish_building() -> void:
	if _building != -1:
		WorkerThreadPool.wait_for_task_completion(_building)
		_building = -1


## Plays a sound by name. `at` (a Vector3 or a Node3D) is where in the world it
## comes from; leave it out for a flat sound. `pitch` is a multiple of its own
## pitch, `db` makes it quieter. Returns false when nothing plays: an unknown
## name (never an error), one that isn't built yet, the volume at 0, or the
## same sound at the same pitch already started this frame.
func play(sound: StringName, at = null, pitch := 1.0, db := 0.0) -> bool:
	if volume <= 0.0 or not is_inside_tree():
		return false
	sound = ALSO.get(sound, sound)
	_lock.lock()
	var stream: AudioStreamWAV = _streams.get(sound)
	_lock.unlock()
	if stream == null:
		return false
	var frame := Engine.get_process_frames()
	if _last_frame.get(sound, -1) == frame and _last_pitch[sound] == pitch:
		return false
	_last_frame[sound] = frame
	_last_pitch[sound] = pitch
	if at is Node3D:
		at = at.global_position
	var spread: float = SPREAD.get(sound, 0.0)
	var heard_at := pitch * randf_range(1.0 - spread, 1.0 + spread)
	if at is Vector3:
		var p := _pick_world()
		p.stream = stream
		p.global_position = at
		p.pitch_scale = heard_at
		p.volume_db = db
		if not _silent:
			p.play()
	else:
		var p := _pick_flat()
		p.stream = stream
		p.pitch_scale = heard_at
		p.volume_db = db
		if not _silent:
			p.play()
	if recent.size() >= REMEMBERED:
		recent.pop_front()
	recent.append(sound)
	played.emit(sound, at)
	return true


## Every sound's name.
func names() -> Array:
	return RECIPES.keys().map(func(sound) -> StringName: return StringName(sound))


## A sound's audio, or null when there is no such sound. Waits until they're
## all built: for tests and tools.
func stream_for(sound: StringName) -> AudioStreamWAV:
	_finish_building()
	return _streams.get(sound)


## Sets the volume, 0 to 1, on the Sfx bus. Not saved: the Settings page saves
## it when the slider is let go.
func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	if _bus >= 0:
		AudioServer.set_bus_volume_db(_bus, linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(_bus, volume <= 0.0)


## Applies the saved volume (start-up, and whenever the save changes).
func apply_saved_volume() -> void:
	set_volume(saved_volume(get_node_or_null("/root/SaveService")))


## The volume in a save, 0 to 1 (DEFAULT_VOLUME when it has none).
static func saved_volume(saves) -> float:
	var percent: String = str(saves.setting(SETTING, str(DEFAULT_VOLUME))) if saves else str(DEFAULT_VOLUME)
	return clampf(float(percent) / 100.0, 0.0, 1.0) if percent.is_valid_float() else DEFAULT_VOLUME / 100.0


## Hooks a node's existing signals to their sounds, if it has any. Called for
## every node entering the tree.
func watch(node: Node) -> void:
	if node is BaseButton:
		var button := node as BaseButton
		var press := _on_back_pressed if button.name == &"BackButton" else _on_button_pressed
		if not button.pressed.is_connected(press):
			button.pressed.connect(press)
		return
	if node.get_script() == null:
		return
	if node is SnapZone:
		var zone := node as SnapZone
		if zone.snapped.is_connected(_on_snapped):
			return
		zone.snapped.connect(_on_snapped)
		zone.rejected.connect(_on_wrong)
		zone.blocked.connect(_on_wrong)
		zone.refused.connect(_on_refused)
		zone.removed.connect(_on_removed)
		zone.probed.connect(_on_probed)
		_quiet_until = Engine.get_process_frames()
	elif node is GrabbablePart:
		var part := node as GrabbablePart
		if not part.dropped.is_connected(_on_dropped):
			part.dropped.connect(_on_dropped)
			part.removed.connect(_on_pulled)
	elif node is MonitorScreen:
		var screen := node as MonitorScreen
		if not screen.boot_started.is_connected(_on_boot_started):
			screen.boot_started.connect(_on_boot_started)
			screen.boot_finished.connect(_on_boot_finished)
			screen.visibility_changed.connect(_on_screen_changed.bind(screen))
			_listen(screen, &"beeped", _on_beeped.bind(screen))
	elif node is HintButton:
		_listen(node, &"pressed", _on_button_pressed)  # a Back plate by its look only
	elif node is BackButton:
		var back := node as BackButton
		if not back.pressed.is_connected(_on_back_pressed):
			back.pressed.connect(_on_back_pressed)
	else:
		_listen(node, &"part_grabbed", _on_part_grabbed)
		_listen(node, &"packet_arrived", _on_packet_arrived.bind(node))
		_listen(node, &"message_delivered", _on_message_delivered.bind(node))
		_listen(node, &"path_lost", _on_path_lost.bind(node))
		_listen(node, &"path_back", _on_path_back.bind(node))
		_listen(node, &"lit", _on_light.bind(&"link_up", node))
		_listen(node, &"went_out", _on_light.bind(&"link_down", node))
		_listen(node, &"jobs_finished", _on_jobs_finished.bind(node))
		if _listen(node, &"result_shown", _on_result_shown):
			_teller = node


## Connects a signal the node may have. True when it does.
static func _listen(node: Node, what: StringName, to: Callable) -> bool:
	if not node.has_signal(what):
		return false
	if not node.is_connected(what, to):
		node.connect(what, to)
	return true


## True while the scene that just loaded is still setting itself up.
func _settling() -> bool:
	return Engine.get_process_frames() <= _quiet_until


func _on_button_pressed() -> void:
	play(&"click")


func _on_back_pressed() -> void:
	play(&"ui_back")


func _on_part_grabbed(part: Node3D) -> void:
	if part == null:
		return
	_hand_ms = Time.get_ticks_msec()
	_grabbed_at = part.global_position
	_grabbed_frame = Engine.get_process_frames()
	# The mission hears of the grab after this and can call it off (no wrist
	# strap yet), so wait for the frame's end to see.
	_play_pickup.call_deferred(part)


func _play_pickup(part) -> void:
	# A plug pulled out of its port has already been heard.
	if is_instance_valid(part) and part.is_held and _last_frame.get(&"unplug", -1) != Engine.get_process_frames():
		play(&"pickup", part)


func _on_dropped(part: Node3D) -> void:
	_dropped = part.get_instance_id()
	_dropped_frame = Engine.get_process_frames()
	_hand_ms = Time.get_ticks_msec()
	if part.get("free_placement"):
		# Open World: a port takes it after this, or it's set down on the desk.
		_last_slot = Vector3.INF
		_play_place.call_deferred(part)


## Comes before the cable tells its lights.
func _on_pulled(part: Node3D, _zone) -> void:
	if part.is_held:
		_hand_ms = Time.get_ticks_msec()


func _play_place(part) -> void:
	if is_instance_valid(part) and not part.is_installed and _last_slot == Vector3.INF:
		play(&"place", part)


## True when the player let go of this part just now.
func _is_dropped(part: Node3D) -> bool:
	return _dropped_frame == Engine.get_process_frames() and _dropped == part.get_instance_id()


func _on_snapped(zone: Area3D, part: Node3D) -> void:
	if not _is_dropped(part):
		return
	_last_slot = zone.global_position
	play(sound_of(part, zone.required_tool), _last_slot)


## What a part sounds like as it goes into a slot. A tool step (`tool`) sounds
## like the work the tool does.
static func sound_of(part: Node3D, tool := &"") -> StringName:
	var type = part.get("part_type") if tool == &"" else tool
	if PART_SOUNDS.has(type):
		return PART_SOUNDS[type]
	var parent := part.get_parent()
	return &"plug" if part.has_meta("cable") or (parent != null and parent is Cable) else &"snap"


## In a mission the manager counts the mistake and says so (_on_mistake). Open
## World counts none, so there it's the slot.
func _on_wrong(zone: Area3D, part: Node3D) -> void:
	if not _is_dropped(part):
		return
	_last_slot = zone.global_position
	if _manager == null or _manager.state != _manager.State.ACTIVE:
		play(&"wrong", _last_slot)


## A mistake with a part just let go of is a wrong move. With one just touched,
## the wrist strap was missing: static.
func _on_mistake(_count: int) -> void:
	var frame := Engine.get_process_frames()
	if _dropped_frame == frame:
		play(&"wrong", _last_slot)
	elif _grabbed_frame == frame:
		play(&"zap", _grabbed_at)
		_show_spark(_grabbed_at)
	else:
		play(&"wrong")


func _on_refused(zone: Area3D, part: Node3D) -> void:
	if _is_dropped(part):
		_last_slot = zone.global_position
		play(&"refuse", _last_slot)


func _on_removed(zone: Area3D, part: Node3D) -> void:
	if part.get("is_held"):
		play(&"unplug", zone.global_position)


func _on_probed(zone: Area3D, _part: Node3D) -> void:
	play(&"probe", zone.global_position)


func _on_boot_started(screen: Node3D) -> void:
	if _settling():
		return
	_boot_frame = Engine.get_process_frames()
	play(&"boot", screen.global_position)
	if play(&"fan", screen.global_position):
		_start_hum(screen)


## The fans go on, quietly. In the background, so it isn't one of the sounds
## played() tells about.
func _start_hum(screen: Node3D) -> void:
	_stop_hum()
	_lock.lock()
	_hum.stream = _streams.get(&"hum")
	_lock.unlock()
	if _hum.stream == null:
		return
	_hum_of = screen
	_hum.global_position = screen.global_position
	_hum.volume_db = -40.0
	_hum_fade = create_tween()
	_hum_fade.tween_property(_hum, "volume_db", 0.0, HUM_IN_S)
	_hum_fade.tween_interval(HUM_SETTLES_S)
	_hum_fade.tween_property(_hum, "volume_db", HUM_SETTLED_DB, 2.0)
	if not _silent:
		_hum.play()


func _stop_hum() -> void:
	if _hum_fade:
		_hum_fade.kill()
		_hum_fade = null
	_hum.stop()
	_hum.stream = null
	_hum_of = null


## No PC has power any more, though the monitor may still be saying so
## (Open World): their fans have stopped.
func fans_stopped() -> void:
	_stop_hum()


## The monitor went dark: the PC is off.
func _on_screen_changed(screen: Node3D) -> void:
	if _hum_of == screen and not screen.visible:
		_stop_hum()


func _on_beeped(kind: StringName, screen: Node3D) -> void:
	play(&"post_beep_long" if kind == &"long" else &"post_beep", screen)


func _on_boot_finished() -> void:
	if _done_waiting and not _is_told():
		_finish(0, false)


## A mission is over. Its monitor may start booting in the same frame (the
## mission hears module_completed after this does), so wait for the frame's
## end to see: then "done" plays now, or once the boot has finished. A mission
## with result_shown says itself when its panel is up.
func _on_module_completed(_module_id: String, _score: int, _duration_s: int) -> void:
	_done_waiting = true
	_play_done_unless_booting.call_deferred(Engine.get_process_frames())


func _play_done_unless_booting(frame: int) -> void:
	if _done_waiting and _boot_frame < frame and not _is_told():
		_finish(0, false)


func _is_told() -> bool:
	return is_instance_valid(_teller) and _teller.is_inside_tree()


func _on_result_shown(stars: int, act_done: bool) -> void:
	_finish(stars, act_done)


func _finish(stars: int, act_done: bool) -> void:
	_done_waiting = false
	var stars_at := ACT_DONE_S if act_done else DONE_S
	var steps := [[0.0, &"act_done" if act_done else &"done", null, 1.0, 0.0]]
	for i in mini(stars, STAR_PITCH.size()):
		steps.append([stars_at + i * STAR_S, &"star", null, STAR_PITCH[i], 0.0])
	_line_up(steps, stars_at + stars * STAR_S)


func _forget_done() -> void:
	_done_waiting = false
	_line.clear()
	_line_end = 0.0
	_link_sound = &""


# ---------------------------------------------------------------- the network

## The pitch of packet `number` (from 1): C, D, E, G, A, then an octave up.
static func note_for(number: int) -> float:
	var n := clampi(number, 1, 10) - 1
	return pow(2.0, (SCALE[n % SCALE.size()] + 12 * (n / SCALE.size())) / 12.0)


## Packets of a message are heard as they come, so out of order when they are.
## A stream has no order to hear: it's silent.
func _on_packet_arrived(_from: String, to: String, index: int, flow: Node) -> void:
	if not flow.messages.is_empty():
		play(&"packet", _device(flow, to), note_for(index))


## Put back together: the same notes in the right order.
func _on_message_delivered(_from: String, to: String, packets: int, _text: String, flow: Node) -> void:
	var at = _device(flow, to)
	var steps := []
	for i in packets:
		steps.append([JOBS_PAUSE_S + i * NOTE_S, &"packet", at, note_for(i + 1), 0.0])
	_line_up(steps, JOBS_PAUSE_S + (packets + 1) * NOTE_S)


## The device a packet flow calls `id`, or null.
static func _device(flow: Node, id: String) -> Node3D:
	return flow.mission.devices.get(id) as Node3D if flow.mission else null


## The packets have no way through: that says more than the light going dark.
func _on_path_lost(from: String, flow: Node) -> void:
	_hear_link(&"packet_lost", _device(flow, from))


func _on_path_back(from: String, flow: Node) -> void:
	_hear_link(&"link_up", _device(flow, from))


## A light is only heard when the player's hand did it, not as a scene loads.
func _on_light(sound: StringName, light: Node3D) -> void:
	if not _settling() and Time.get_ticks_msec() - _hand_ms <= HAND_S * 1000.0 and _link_sound != &"packet_lost":
		_hear_link(sound, light)


func _hear_link(sound: StringName, from: Node3D) -> void:
	if from:
		_link_sound = sound
		_link_at = from.global_position
		_link_left = LINK_AFTER_S
		set_process(true)


## Parallel, by ear: every tile after the other, as one machine would do them,
## then the machines side by side, a tile each at a time. In the time bar's own
## proportions, so it's heard to be shorter, and not as many times shorter as
## there are machines.
func _on_jobs_finished(counts: Array, mission: Node) -> void:
	var tiles := 0
	var most := 0
	for count in counts:
		tiles += count
		most = maxi(most, count)
	if tiles == 0:
		return
	var beat := JOBS_S / (tiles + most)
	var ids: Array = mission.job_counts.keys()
	var at := []
	for i in counts.size():
		at.append(mission.devices.get(ids[i]) if i < ids.size() else null)
	var steps := []
	for i in tiles:
		steps.append([i * beat, &"tile", at[0], 1.0, 0.0])
	var side_by_side := tiles * beat + JOBS_PAUSE_S
	for n in most:
		for i in counts.size():
			if counts[i] > n:
				# A note for each machine, a little quieter: they add up.
				steps.append([side_by_side + n * beat, &"tile", at[i], note_for(i + 1), -3.0])
	_line_up(steps, side_by_side + most * beat)


# ---------------------------------------------------------------- one after another

## Plays `steps` ([seconds from the first, sound, at, pitch, db], in order) once
## what is already in line is over. `lasts`: when the next in line may start.
func _line_up(steps: Array, lasts: float) -> void:
	if _line_now >= _line_end:
		_line.clear()
		_line_now = 0.0
		_line_end = 0.0
	for step in steps:
		_line.append([_line_end + step[0]] + step.slice(1))
	_line_end += lasts
	_play_whats_due()
	set_process(true)


func _play_whats_due() -> void:
	while not _line.is_empty() and _line[0][0] <= _line_now:
		var next: Array = _line.pop_front()
		play(next[1], next[2] if is_instance_valid(next[2]) else null, next[3], next[4])


## The player left the scene: what was going on in it stops with it.
func _leave_the_room() -> void:
	_forget_done()
	_spark_left = 0.0
	_stop_hum()
	for p in _world:
		p.stop()
		p.stream = null
	for sound in OF_THE_SCENE:
		stop(sound)


## Stops a flat sound that's still going, if it is.
func stop(sound: StringName) -> void:
	_lock.lock()
	var stream: AudioStreamWAV = _streams.get(sound)
	_lock.unlock()
	for p in _flat:
		if stream and p.stream == stream:
			p.stop()
			p.stream = null


## Static is normally invisible, which is why people skip the strap. Not with
## Reduce motion on.
func _show_spark(at: Vector3) -> void:
	if MenuTheme.reduce_motion:
		return
	_spark.global_position = at + Vector3(0, 0.02, 0)
	_spark.visible = true
	_spark_left = SPARK_S
	set_process(true)


## Only runs while something is going on.
func _process(delta: float) -> void:
	# After a hitch the notes go on from where they were, not all at once.
	delta = minf(delta, 0.05)
	_spark_left -= delta
	_spark.visible = _spark_left > 0.0
	if _link_sound != &"":
		_link_left -= delta
		if _link_left <= 0.0:
			play(_link_sound, _link_at)
			_link_sound = &""
	if _line_now < _line_end:
		_line_now += delta
		_play_whats_due()
	set_process(_spark.visible or _link_sound != &"" or _line_now < _line_end)


## A small star with long thin points, drawn as one flat shape that faces the
## player.
static func _make_spark() -> MeshInstance3D:
	var points := PackedVector3Array()
	for i in 16:
		var out := 0.09 if i % 2 else (0.5 if i % 4 == 0 else 0.26)
		points.append(Vector3(cos(TAU * i / 16.0), sin(TAU * i / 16.0), 0.0) * out * SPARK_SIZE)
	var corners := PackedVector3Array()
	for i in 16:
		corners.append_array([Vector3.ZERO, points[(i + 1) % 16], points[i]])
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = corners
	var star := ArrayMesh.new()
	star.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = MenuTheme.PRIMARY_HOVER
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	var spark := MeshInstance3D.new()
	spark.name = "Spark"
	spark.mesh = star
	spark.material_override = look
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spark.visible = false
	return spark


func _pick_world() -> AudioStreamPlayer3D:
	for i in _world.size():
		var p := _world[(_next_world + i) % _world.size()]
		if not p.playing:
			_next_world = (_next_world + i + 1) % _world.size()
			return p
	var oldest := _world[_next_world]
	_next_world = (_next_world + 1) % _world.size()
	return oldest


func _pick_flat() -> AudioStreamPlayer:
	for i in _flat.size():
		var p := _flat[(_next_flat + i) % _flat.size()]
		if not p.playing:
			_next_flat = (_next_flat + i + 1) % _flat.size()
			return p
	var oldest := _flat[_next_flat]
	_next_flat = (_next_flat + 1) % _flat.size()
	return oldest


## The Sfx bus with its limiter, made on first use and sent to Master. Returns
## its index.
static func _make_bus() -> int:
	var at := AudioServer.get_bus_index(BUS)
	if at == -1:
		at = AudioServer.bus_count
		AudioServer.add_bus(at)
		AudioServer.set_bus_name(at, BUS)
		AudioServer.set_bus_send(at, &"Master")
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = CEILING_DB
		AudioServer.add_bus_effect(at, limiter)
	return at


## Turns a recipe (layers, see RECIPES) into audio: 16-bit mono at `rate`.
## Layers are added together; the whole is kept under full scale so it never
## crackles, and every layer fades in and out so nothing clicks. With `loops` it
## doesn't fade: the end runs into the start.
static func build(layers: Array, rate := MIX_RATE, loops := false) -> AudioStreamWAV:
	var seconds := 0.0
	var each := []
	for layer in layers:
		for n in int(layer.get("times", 1)):
			each.append([layer, float(layer.at) + n * float(layer.get("every", 0.0))])
	for one in each:
		seconds = maxf(seconds, one[1] + float(one[0].len))
	var count := int(ceil(seconds * rate))
	var samples := PackedFloat32Array()
	samples.resize(count)
	# Noise from a fixed seed, so a sound is the same every time.
	var rng := 22222
	for one in each:
		var layer: Dictionary = one[0]
		var first := int(one[1] * rate)
		var length := mini(int(float(layer.len) * rate), count - first)
		var gain := float(layer.gain)
		var attack := maxf(float(layer.get("attack", 0.003)) * rate, 1.0)
		var fade := float(layer.get("fade", 2.0))
		var release := 0.004 * rate
		var is_noise: bool = layer.has("noise")
		var sweep: Array = layer.noise if is_noise else layer.hz
		var buzz: bool = layer.get("buzz", false)
		var phase := 0.0
		var low := 0.0
		# "above": what's under it is followed with another low-pass, and taken off.
		var cut := 1.0 - exp(-TAU * float(layer.get("above", 0.0)) / rate)
		var under := 0.0
		# A loop's noise is made a little longer, and that end is laid over the
		# start. Its tones fit whole waves, so they join up by themselves.
		var over := int(LOOP_OVER_S * rate) if loops and is_noise else 0
		for i in length + over:
			var along := float(i) / float(length)
			var shape := 1.0
			if loops:
				if i < over:
					shape = sqrt(float(i) / over)
				elif i >= length:
					shape = sqrt(1.0 - float(i - length) / over)
			else:
				shape = minf(float(i) / attack, 1.0)
				if float(i) > attack:
					shape *= pow(1.0 - (float(i) - attack) / (float(length) - attack), fade)
				shape *= minf(float(length - 1 - i) / release, 1.0)
			var hz := lerpf(float(sweep[0]), float(sweep[1]), along)
			var value: float
			if is_noise:
				rng = (rng * 1103515245 + 12345) & 0x7fffffff
				var white := float(rng) / 1073741823.5 - 1.0
				# One-pole low-pass: the cutoff sets how bright the noise is,
				# and the noise is scaled back up so a dull one isn't fainter.
				var a := 1.0 - exp(-TAU * hz / rate)
				low += a * (white - low)
				under += cut * (low - under)
				value = (low - under) * sqrt((2.0 - a) / a) * 0.5
			else:
				phase = fmod(phase + TAU * hz / rate, TAU)
				value = sin(phase)
				if buzz:
					value += 0.3 * sin(3.0 * phase) + 0.12 * sin(5.0 * phase)
			samples[first + i % length] += value * shape * gain
	var peak := 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
	var scale := 0.95 / peak if peak > 0.95 else 1.0
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(clampf(samples[i] * scale, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	if loops:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream
