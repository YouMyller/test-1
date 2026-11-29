class_name PlayerData
extends Resource
## The player character's battle setup.

@export var display_name: String = "Hero"
@export var stats: BattleStats
## Every action the player knows, including items. The battle menu groups
## them by category.
@export var actions: Array[BattleAction] = []
