class_name ThrownDistraction
extends Node3D
## Thrown Ceramic Distraction Plate. Arcs through the air and shatters loudly on
## impact, emitting a high-radius acoustic pulse that lures Staff away.

var velocity: Vector3 = Vector3.ZERO
var distraction_radius: float = 28.0
var world_ref: Node = null
var _age: float = 0.0


func launch(start_pos: Vector3, dir: Vector3, speed: float, radius: float, p_world: Node) -> void:
	global_position = start_pos
	velocity = dir.normalized() * speed + Vector3(0.0, 2.5, 0.0)
	distraction_radius = radius
	world_ref = p_world

	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.14
	cm.height = 0.03
	mi.mesh = cm
	mi.material_override = ProceduralTextures.get_colored_material(Color(0.94, 0.94, 0.96), 0.25)
	add_child(mi)


func _physics_process(delta: float) -> void:
	_age += delta
	velocity.y -= 14.0 * delta
	var next_pos := global_position + velocity * delta
	rotation.y += delta * 12.0

	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(global_position, next_pos)
	var hit := space.intersect_ray(query)
	if not hit.is_empty() or next_pos.y <= 0.08 or _age > 4.0:
		var impact_pos: Vector3 = hit.get("position", next_pos)
		_shatter(impact_pos)
		return

	global_position = next_pos


func _shatter(pos: Vector3) -> void:
	AudioManager.play_sfx_3d("plate_shatter", pos, 3.0)
	if world_ref and world_ref.has_method("emit_noise"):
		world_ref.call("emit_noise", pos, distraction_radius, 1.0, "distraction")
	else:
		GameEvents.noise_emitted.emit(pos, distraction_radius, 1.0, "distraction")
	GameEvents.notification_requested.emit("Ceramic plate shattered! Staff alerted to distraction.", "info")
	queue_free()
