class_name BattleStats
extends Resource
## The eight battle stats, shared by the player and enemies.
##
## - max_hp: when HP reaches 0 the fighter is defeated (for the player: game over).
## - strength: power of melee attacks.
## - dexterity: power of ranged attacks.
## - defense: reduces damage from received hits.
## - intelligence: used by some Think commands.
## - will: "mental defense" against Action commands.
## - charisma: "mental offense" for Action commands.
## - speed: decides who acts first each turn.

const LABELS: Dictionary[StringName, String] = {
	&"max_hp": "Max HP",
	&"strength": "Strength",
	&"dexterity": "Dexterity",
	&"defense": "Defense",
	&"intelligence": "Intelligence",
	&"will": "Will",
	&"charisma": "Charisma",
	&"speed": "Speed",
}

@export var max_hp: int = 30
@export var strength: int = 10
@export var dexterity: int = 10
@export var defense: int = 10
@export var intelligence: int = 10
@export var will: int = 10
@export var charisma: int = 10
@export var speed: int = 10


## Human-readable name of a stat, e.g. &"defense" -> "Defense".
static func label(stat: StringName) -> String:
	return LABELS.get(stat, String(stat))
