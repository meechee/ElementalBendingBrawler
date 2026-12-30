class_name CombatantConfig
extends RefCounted
## One seat in a match.

## How this seat is driven. The core only stores it; the scene that hosts the
## match turns it into an InputSource. Known values: keyboard, gamepad, bot,
## remote, none.
var controller: StringName = &"none"
## Gamepad index for "gamepad", difficulty for "bot".
var device: int = 0
var display_name: String = ""
var element_id: StringName = &"earth"
var team: int = 0
var look: LookRecord = LookRecord.new()
## Set directly to bypass `controller` (tests, replays, netcode).
var input_source: InputSource


static func make(element: StringName, control: StringName = &"none", team_id: int = 0,
		name: String = "") -> CombatantConfig:
	var c := CombatantConfig.new()
	c.element_id = element
	c.controller = control
	c.team = team_id
	c.display_name = name
	return c
