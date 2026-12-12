extends Node
## HAPTICS: the phone's vibration (copied from Project Ship's UI/Haptics/haptics.gd, Enrico, Dec 2026, so the two
## projects feel the same). An autoload called Haptics (Project Settings > Globals), like a GameInstance subsystem
## in Unreal: any script calls Haptics.tap(), Haptics.tick()… and the phone buzzes.
## Each kind of buzz is one short vibration: how long (milliseconds) and how strong (0..1).
## Input.vibrate_handheld does the buzzing: on Android it needs the VIBRATE permission (ticked in the Android export
## preset), in the browser it uses the page's vibration (Android Chrome yes, iPhones ignore it), on the PC nothing.

var enabled := true               # false: no vibration at all
var strength := 1.0               # scales every buzz (1 = as written below)
var min_gap_ms := 30              # two buzzes closer than this: the second is skipped (unless forced), so a fast
                                  # drag doesn't become one long rattle
var shake_to_vibration := 2.0     # a camera shake's strength (metres) × this = how strong its buzz is

var last_vibration_ms := 0        # when the last buzz started (milliseconds since the game began)


## One buzz: `duration_ms` long, `amount` strong (0..1). `force` ignores min_gap_ms (for the important ones).
func vibrate(duration_ms: int, amount: float, force := false) -> void:
	if not enabled:
		return
	var now := Time.get_ticks_msec()
	if not force and now - last_vibration_ms < min_gap_ms:
		return
	last_vibration_ms = now
	Input.vibrate_handheld(duration_ms, clampf(amount * strength, 0.0, 1.0))


## A finger touching a control (the wheel).
func tap() -> void:
	vibrate(25, 0.3)


## A small step: the wheel passing a notch, the throttle lever passing a notch.
func tick() -> void:
	vibrate(21, 0.25)


## Something clicked into place or happened: the lever at an end, the interaction button used. Always felt.
func snap() -> void:
	vibrate(30, 0.6, true)


## A faint rumble (Ship: the lever dragged between its ends).
func buzz() -> void:
	vibrate(40, 0.15)


## The camera shakes (boat_camera.gd shake_hard): a buzz as long as the shake, as strong as it.
func shake(shake_strength: float, duration: float) -> void:
	vibrate(int(duration * 1000.0), shake_strength * shake_to_vibration)
