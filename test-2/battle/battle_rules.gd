class_name BattleRules
extends RefCounted
## All battle formulas, in one place so they are easy to tune.
##
## Every formula reads stats through Combatant.get_stat(), so temporary
## modifiers (e.g. lowered Defense) are always included. Randomness goes
## through `rng`, which tests can seed.

const VARIANCE: float = 0.1
const MIN_CHANCE: float = 0.05
const MAX_CHANCE: float = 0.95
const DEFENSE_DOWN_MULTIPLIER: float = 0.75
## Stats compared by Analyze's hint.
const HINT_STATS: Array[StringName] = [
	&"strength", &"dexterity", &"defense", &"intelligence", &"will", &"charisma", &"speed",
]

static var rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func _static_init() -> void:
	rng.randomize()


## MELEE uses Strength, RANGED uses Dexterity.
static func attack_stat(action: BattleAction) -> StringName:
	return &"dexterity" if action.kind == BattleAction.Kind.RANGED else &"strength"


## damage = power x focus x Atk / (Atk + Def) x (1 +/- VARIANCE), at least 1.
static func damage(user: Combatant, target: Combatant, action: BattleAction) -> int:
	var attack: float = user.get_stat(attack_stat(action))
	var defense: float = target.get_stat(&"defense")
	var variance: float = rng.randf_range(1.0 - VARIANCE, 1.0 + VARIANCE)
	return maxi(1, roundi(action.power * user.focus_multiplier * attack / (attack + defense) * variance))


## Charisma vs Will. Equal stats give exactly base_chance. LEAVE_BATTLE gets
## easier the more HP the target has lost.
static func mental_chance(user: Combatant, target: Combatant, action: BattleAction) -> float:
	var charisma: float = user.get_stat(&"charisma")
	var will: float = target.get_stat(&"will")
	var chance: float = action.base_chance * 2.0 * charisma / (charisma + will)
	if action.status == BattleAction.Status.LEAVE_BATTLE:
		chance *= 2.0 - float(target.hp) / target.get_stat(&"max_hp")
	return clampf(chance, MIN_CHANCE, MAX_CHANCE)


static func roll(chance: float) -> bool:
	return rng.randf() < chance


## Focus: next attack x (1 + power% x Int / (Int + 10)).
static func focus_multiplier(user: Combatant, action: BattleAction) -> float:
	var intelligence: float = user.get_stat(&"intelligence")
	return 1.0 + action.power / 100.0 * intelligence / (intelligence + 10.0)


## Sorts turns ({"actor": Combatant, ...}) by Speed, highest first. Equal
## Speed is broken randomly.
static func sort_turns(turns: Array[Dictionary]) -> void:
	for turn: Dictionary in turns:
		turn["tiebreak"] = rng.randf()
	turns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var speed_a: int = (a["actor"] as Combatant).get_stat(&"speed")
		var speed_b: int = (b["actor"] as Combatant).get_stat(&"speed")
		if speed_a != speed_b:
			return speed_a > speed_b
		return a["tiebreak"] > b["tiebreak"])


static func pick_action(actions: Array[BattleAction]) -> BattleAction:
	return actions[rng.randi_range(0, actions.size() - 1)]


## Analyze: the target's current stats.
static func describe(target: Combatant) -> String:
	return "%s  HP %d/%d\nSTR %d  DEX %d  DEF %d  INT %d\nWIL %d  CHA %d  SPD %d" % [
		target.display_name, target.hp, target.get_stat(&"max_hp"),
		target.get_stat(&"strength"), target.get_stat(&"dexterity"),
		target.get_stat(&"defense"), target.get_stat(&"intelligence"),
		target.get_stat(&"will"), target.get_stat(&"charisma"), target.get_stat(&"speed"),
	]


## Analyze: if the user is at least as smart as the target, names the
## target's weakest stat compared to the user's. Empty string otherwise.
static func analyze_hint(user: Combatant, target: Combatant) -> String:
	if user.get_stat(&"intelligence") < target.get_stat(&"intelligence"):
		return ""
	var weakest: StringName = HINT_STATS[0]
	var lowest_ratio: float = INF
	for stat: StringName in HINT_STATS:
		var ratio: float = float(target.get_stat(stat)) / user.get_stat(stat)
		if ratio < lowest_ratio:
			lowest_ratio = ratio
			weakest = stat
	return "%s's %s looks weak compared to yours." % [target.display_name, BattleStats.label(weakest)]
