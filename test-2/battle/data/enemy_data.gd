class_name EnemyData
extends Resource
## Definition of an enemy type: looks, stats and the actions it can use.

@export var display_name: String = "Enemy"
## Placeholder body color, used when no texture is set.
@export var color: Color = Color(0.6, 0.6, 0.6)
@export var texture: Texture2D
@export var body_size: Vector2 = Vector2(160, 160)
@export var stats: BattleStats
## The enemy picks one of these at random each turn.
@export var actions: Array[BattleAction] = []
## Shown by the Check action.
@export_multiline var check_text: String = ""
