extends RefCounted
## What the controllers let the hands feel (Settings: Vibration, on unless it's
## turned off, each device its own). The hand layer (vr_grabber.gd) and the menu
## pointer (menu_pointer.gd) use it.
##
## In the headset you can't feel a slot. A tick says "there is something here",
## over every slot, right or wrong: over the right one only, it would give away
## the answers. As with sounds, whatever is felt can also be seen.

## Each is [strength 0 to 1, seconds]. Starting values, to tune on a Quest.
const OVER_A_SLOT := [0.15, 0.015]
const GRAB := [0.25, 0.03]
const SEATED := [0.5, 0.03]
## A graphics card, a cooler: it lands with weight.
const SEATED_HEAVY := [0.7, 0.045]
## Twice, for a mistake. Once, for a slot that isn't ready yet.
const MISTAKE := [0.3, 0.025]
const MENU := [0.08, 0.008]
## From the start of a mistake's first pulse to its second (seconds).
const TWICE_S := 0.105

const SETTING := "vibration"
## The action it goes out on, in openxr_action_map.tres.
const ACTION := "haptic"


static func is_on(node: Node) -> bool:
	var saves := node.get_node_or_null("/root/SaveService")
	return saves == null or saves.setting(SETTING, "on") != "off"


## Makes `hand` vibrate. OpenXR has no pulse for later (Godot ignores the delay),
## so the second one is sent when it's time.
static func feel(hand: XRController3D, what: Array, twice := false) -> void:
	if hand == null or not hand.is_inside_tree() or not is_on(hand):
		return
	hand.trigger_haptic_pulse(ACTION, 0.0, what[0], what[1], 0.0)
	if twice:
		hand.get_tree().create_timer(TWICE_S).timeout.connect(func() -> void:
			if is_instance_valid(hand) and hand.is_inside_tree():
				hand.trigger_haptic_pulse(ACTION, 0.0, what[0], what[1], 0.0))
