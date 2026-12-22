class_name Interactable
extends StaticBody3D
## Something the player can look at and press E on.

signal used
var prompt := ""
var enabled := true

static func make(parent: Node3D, pos: Vector3, size: Vector3, text: String) -> Interactable:
	var i := Interactable.new()
	i.collision_layer = 2
	i.collision_mask = 0
	i.prompt = text
	i.position = pos
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	i.add_child(c)
	parent.add_child(i)
	return i
