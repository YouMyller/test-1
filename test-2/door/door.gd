class_name Door
extends Area2D
## A floor tile that sends the player to another room when they touch it.
##
## Set target_scene to the room to load and target_door to the name of the
## Door node in that room where the player should arrive. spawn_offset is
## where a player arriving through THIS door is placed, relative to the
## door; point it into the room so the player doesn't land on the door.

const PLAYER_GROUP: StringName = &"player"

@export_file("*.tscn") var target_scene: String
@export var target_door: StringName
@export var spawn_offset: Vector2 = Vector2(0, 80)


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func get_spawn_position() -> Vector2:
	return global_position + spawn_offset


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group(PLAYER_GROUP):
		return
	if target_scene.is_empty():
		push_warning("Door '%s' has no target_scene." % name)
		return
	# Looked up at runtime rather than via the global "SceneChanger" name, so
	# this script still compiles (and its exports still show in the
	# inspector) when the editor hasn't registered the autoload.
	var changer: Node = get_node_or_null(^"/root/SceneChanger")
	if changer == null:
		push_error("SceneChanger autoload is missing; check Project Settings > Globals > Autoload.")
		return
	changer.change_room(target_scene, target_door)
