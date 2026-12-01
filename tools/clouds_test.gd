extends SceneTree
## Comprueba que las nubes de cubos generan malla: godot --headless --path . --script tools/clouds_test.gd
var n := 0
var c
func _initialize() -> void:
	var p := Node3D.new()
	p.add_to_group("player")
	root.add_child(p)
	c = preload("res://scripts/craft_clouds.gd").new()
	root.add_child(c)
func _process(_d: float) -> bool:
	n += 1
	if n == 5:
		var m: ArrayMesh = c.mi.mesh
		var verts: int = 0 if m == null else (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		print("[clouds_test] vertices=", verts, " ok=", verts > 100)
		quit()
	return false
