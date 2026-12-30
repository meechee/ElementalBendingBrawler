class_name FighterVisual
extends Node3D
## Base for anything that draws a fighter. It is added as a child of the
## Fighter node, so it already follows position and facing; its job is the
## body, the pose and the reaction to hits. It reads the fighter and never
## changes it. The creator lane replaces Mannequin with the real rig by
## extending this class.

var fighter: Fighter


func bind(target: Fighter) -> void:
	fighter = target
	target.add_child(self)


## The pose family to show this instant: a move's pose, or one of
## idle, walk, guard, hitstun, ko.
func pose_family() -> StringName:
	if fighter == null:
		return &"idle"
	match fighter.status:
		Fighter.Status.KO:
			return &"ko"
		Fighter.Status.HITSTUN:
			return &"hitstun"
		Fighter.Status.MOVE:
			return fighter.current.pose() if fighter.current != null else &"idle"
	if fighter.guarding:
		return &"guard"
	if Vector2(fighter.vel.x, fighter.vel.z).length() > 0.6:
		return &"walk"
	return &"idle"


func pose_phase() -> int:
	if fighter != null and fighter.status == Fighter.Status.MOVE and fighter.current != null:
		return fighter.current.phase()
	return 0
