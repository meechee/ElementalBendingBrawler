class_name WindSails
extends Node3D
## The wind tower's sails, turning on the drawing clock.


func _process(_delta: float) -> void:
	rotation.z = Stepped.drawing() * 0.12
