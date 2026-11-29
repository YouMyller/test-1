extends CanvasLayer
## Autoload "SceneChanger": moves the player between rooms with a fade to
## and from black.
##
## Call change_room() with the room scene to load and the name of the Door
## in that room where the player should arrive. While the screen is black,
## the player is moved to that door's spawn point, so they never land on
## the door itself and get sent straight back.

const FADE_DURATION: float = 0.3
const PLAYER_GROUP: StringName = &"player"
const DOOR_GROUP: StringName = &"doors"

var _changing: bool = false
var _overlay: ColorRect


func _ready() -> void:
	layer = 100	# Draw above everything else.
	process_mode = Node.PROCESS_MODE_ALWAYS	# Keep fading while the game is paused.
	_overlay = ColorRect.new()
	_overlay.color = Color.BLACK
	_overlay.modulate.a = 0.0
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)


func change_room(scene_path: String, arrival_door: StringName) -> void:
	if _changing:
		return
	_changing = true
	var tree: SceneTree = get_tree()
	tree.paused = true	# Freeze the player and doors during the fade-out.
	await _fade_to(1.0)

	var error: Error = tree.change_scene_to_file(scene_path)
	if error != OK:
		push_error("Couldn't load room '%s' (error %d)." % [scene_path, error])
	else:
		await tree.scene_changed
		_place_player(arrival_door)

	tree.paused = false
	# Give the camera one physics step to follow the moved player, then snap
	# it there, all while the screen is still black.
	await tree.physics_frame
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera != null:
		camera.reset_smoothing()
	await _fade_to(0.0)
	_changing = false


func _place_player(door_name: StringName) -> void:
	var player := get_tree().get_first_node_in_group(PLAYER_GROUP) as Node2D
	if player == null:
		push_warning("No node in group '%s' in the new room." % PLAYER_GROUP)
		return
	for node: Node in get_tree().get_nodes_in_group(DOOR_GROUP):
		if node.name == door_name and node is Door:
			player.global_position = (node as Door).get_spawn_position()
			player.reset_physics_interpolation()	# Don't interpolate from the old spot.
			return
	push_warning("No door named '%s' in the new room; player stays at its default position." % door_name)


func _fade_to(alpha: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_overlay, "modulate:a", alpha, FADE_DURATION)
	await tween.finished
