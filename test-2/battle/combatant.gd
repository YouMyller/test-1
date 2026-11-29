class_name Combatant
extends RefCounted
## Runtime state of one fighter (the player or an enemy) during a battle.

var display_name: String = ""
## Base stats. Shared with the data resource, so never modify them here;
## use add_modifier() for temporary changes.
var stats: BattleStats
var hp: int = 0
var is_player: bool = false
## The enemy's on-screen node, or null for the player.
var view: BattleEnemy = null
var actions: Array[BattleAction] = []
var check_text: String = ""
## Temporary stat changes: stat name -> {"multiplier": float, "turns_left": int}.
var modifiers: Dictionary[StringName, Dictionary] = {}
## Set by Intimidate-like actions; the fighter loses its next turn.
var skip_next_turn: bool = false
## Set by Focus; multiplies the next attack's damage, then resets to 1.0.
var focus_multiplier: float = 1.0
## True for an enemy that fled or was persuaded to leave.
var gone: bool = false

var _uses_left: Dictionary[BattleAction, int] = {}


func _init(fighter_name: String, base_stats: BattleStats, known_actions: Array[BattleAction], player: bool = false) -> void:
	display_name = fighter_name
	stats = base_stats if base_stats != null else BattleStats.new()
	hp = stats.max_hp
	actions = known_actions
	is_player = player
	for action: BattleAction in actions:
		if action.max_uses > 0:
			_uses_left[action] = action.max_uses


static func from_player(data: PlayerData) -> Combatant:
	return Combatant.new(data.display_name, data.stats, data.actions, true)


static func from_enemy(data: EnemyData) -> Combatant:
	var enemy := Combatant.new(data.display_name, data.stats, data.actions)
	enemy.check_text = data.check_text
	return enemy


## A stat with active modifiers applied. Never below 1, so formulas can
## safely divide by it.
func get_stat(stat: StringName) -> int:
	var value: float = float(stats.get(stat))
	if modifiers.has(stat):
		value *= float(modifiers[stat]["multiplier"])
	return maxi(1, roundi(value))


func add_modifier(stat: StringName, multiplier: float, turns: int) -> void:
	modifiers[stat] = {"multiplier": multiplier, "turns_left": turns}


## Counts down modifiers at the end of a round. Returns the stats whose
## modifiers just expired.
func tick_modifiers() -> Array[StringName]:
	var expired: Array[StringName] = []
	for stat: StringName in modifiers.keys():
		modifiers[stat]["turns_left"] -= 1
		if modifiers[stat]["turns_left"] <= 0:
			modifiers.erase(stat)
			expired.append(stat)
	return expired


func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)


## Returns how much HP was actually restored.
func heal(amount: int) -> int:
	var before: int = hp
	hp = mini(get_stat(&"max_hp"), hp + amount)
	return hp - before


## Uses left for a limited action (an item), or -1 if it is unlimited.
func uses_left(action: BattleAction) -> int:
	return _uses_left.get(action, -1)


func consume_use(action: BattleAction) -> void:
	if _uses_left.has(action):
		_uses_left[action] = maxi(0, _uses_left[action] - 1)


func is_active() -> bool:
	return hp > 0 and not gone
