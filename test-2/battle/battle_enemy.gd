class_name BattleEnemy
extends Control
## On-screen view of one enemy: a placeholder body (or texture), its name,
## a target cursor, and simple tween animations. All play_*() functions can
## be awaited.

const MARGIN: Vector2 = Vector2(20, 36)
const NAME_HEIGHT: float = 36.0
const MIN_WIDTH: float = 160.0
const SHAKE_DISTANCE: float = 10.0

var _rest_position: Vector2

@onready var _visual: Control = $Visual
@onready var _body: ColorRect = $Visual/Body
@onready var _sprite: TextureRect = $Visual/Sprite
@onready var _flash: ColorRect = $Visual/Flash
@onready var _name_label: Label = $NameLabel
@onready var _cursor: Label = $Cursor


## Call after the node has been added to the tree.
func setup(data: EnemyData, shown_name: String) -> void:
	var body_size: Vector2 = data.body_size
	custom_minimum_size = Vector2(maxf(body_size.x, MIN_WIDTH) + MARGIN.x * 2.0, MARGIN.y + body_size.y + NAME_HEIGHT)
	_rest_position = Vector2((custom_minimum_size.x - body_size.x) / 2.0, MARGIN.y)
	_visual.position = _rest_position
	_visual.size = body_size
	_body.color = data.color
	if data.texture != null:
		_sprite.texture = data.texture
		_sprite.show()
		_body.hide()
	_cursor.size = Vector2(custom_minimum_size.x, MARGIN.y)
	_name_label.text = shown_name
	_name_label.position = Vector2(0, MARGIN.y + body_size.y + 4.0)
	_name_label.size = Vector2(custom_minimum_size.x, NAME_HEIGHT)


func set_targeted(targeted: bool) -> void:
	_cursor.visible = targeted


## White flash and a sideways shake.
func play_hit() -> void:
	var flash: Tween = create_tween()
	flash.tween_property(_flash, "modulate:a", 0.8, 0.05)
	flash.tween_property(_flash, "modulate:a", 0.0, 0.15)
	var shake: Tween = create_tween()
	for i: int in 3:
		shake.tween_property(_visual, "position:x", _rest_position.x + SHAKE_DISTANCE, 0.04)
		shake.tween_property(_visual, "position:x", _rest_position.x - SHAKE_DISTANCE, 0.04)
	shake.tween_property(_visual, "position:x", _rest_position.x, 0.04)
	await shake.finished


## A quick lunge toward the player (down the screen).
func play_attack() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_visual, "position:y", _rest_position.y + 24.0, 0.1)
	tween.tween_property(_visual, "position:y", _rest_position.y, 0.15)
	await tween.finished


## A color pulse, for status effects.
func play_status() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_visual, "modulate", Color(0.8, 0.6, 1.0), 0.15)
	tween.tween_property(_visual, "modulate", Color.WHITE, 0.25)
	await tween.finished


## Fades out. The node keeps its space so the other enemies don't move.
func play_defeat() -> void:
	set_targeted(false)
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	await tween.finished


## Slides away and fades out.
func play_leave() -> void:
	set_targeted(false)
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(_visual, "position:x", _rest_position.x + 240.0, 0.5)
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	await tween.finished
