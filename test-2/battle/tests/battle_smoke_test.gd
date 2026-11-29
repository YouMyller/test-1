extends SceneTree
## Headless smoke test for the battle system. From the test-2 folder:
##   godot --path . --headless --script res://battle/tests/battle_smoke_test.gd
## Checks the BattleRules formulas, then plays battle.tscn by feeding input
## (always Fight > Punch > first target) until the battle ends.
## Exits with code 1 if anything failed.

const BATTLE_SCENE: String = "res://battle/battle.tscn"
const MAX_FRAMES: int = 60000
const TIME_SCALE: float = 20.0

var _failures: int = 0
var _battle: Node
var _menu: BattleMenu
var _outcome: String = ""
var _frame: int = 0
var _running: bool = false


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	BattleRules.rng.seed = 12345
	_check_rules()
	Engine.time_scale = TIME_SCALE
	_battle = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_battle.battle_finished.connect(func(won: bool) -> void: _outcome = "won" if won else "lost")
	root.add_child(_battle)
	_menu = _battle.get_node(^"%BattleMenu")
	_running = true


func _process(_delta: float) -> bool:
	if not _running:
		return false
	_frame += 1
	if not _outcome.is_empty():
		var player: Combatant = _battle.get("_player")
		print("Battle ended (player %s, HP %d left) after %d frames." % [_outcome, player.hp, _frame])
		_done()
	elif _frame > MAX_FRAMES:
		_fail("The battle didn't end within %d frames." % MAX_FRAMES)
		_done()
	elif _frame % 2 == 0:
		if _menu.is_choosing_category() and _menu.current_category() != BattleAction.Category.FIGHT:
			_tap(&"move_right")
		else:
			_tap(&"confirm")
	return false


func _done() -> void:
	_running = false
	Engine.time_scale = 1.0
	print("PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)


func _check_rules() -> void:
	var no_actions: Array[BattleAction] = []
	var weak_stats := BattleStats.new()
	weak_stats.strength = 1
	weak_stats.charisma = 1
	weak_stats.will = 1
	var strong_stats := BattleStats.new()
	strong_stats.defense = 999
	strong_stats.will = 999
	strong_stats.charisma = 999
	var weak := Combatant.new("Weak", weak_stats, no_actions, true)
	var strong := Combatant.new("Strong", strong_stats, no_actions)

	var punch := BattleAction.new()
	punch.kind = BattleAction.Kind.MELEE
	punch.power = 12
	for i: int in 50:
		_expect(BattleRules.damage(weak, strong, punch) >= 1, "damage is at least 1")

	var persuade := BattleAction.new()
	persuade.kind = BattleAction.Kind.MENTAL
	persuade.base_chance = 0.9
	persuade.status = BattleAction.Status.LEAVE_BATTLE
	strong.hp = 1
	var high: float = BattleRules.mental_chance(strong, weak, persuade)
	var low: float = BattleRules.mental_chance(weak, strong, persuade)
	_expect(high <= BattleRules.MAX_CHANCE, "mental chance is capped (%f)" % high)
	_expect(low >= BattleRules.MIN_CHANCE, "mental chance has a floor (%f)" % low)

	var taunt := BattleAction.new()
	taunt.kind = BattleAction.Kind.MENTAL
	taunt.base_chance = 0.5
	var even_a := Combatant.new("A", BattleStats.new(), no_actions)
	var even_b := Combatant.new("B", BattleStats.new(), no_actions)
	_expect(is_equal_approx(BattleRules.mental_chance(even_a, even_b, taunt), 0.5), "equal Charisma and Will give base_chance")

	var slow := _fighter("Slow", 6)
	var fast := _fighter("Fast", 14)
	var mid := _fighter("Mid", 10)
	var turns: Array[Dictionary] = [{"actor": slow}, {"actor": fast}, {"actor": mid}]
	BattleRules.sort_turns(turns)
	_expect(turns[0]["actor"] == fast and turns[1]["actor"] == mid and turns[2]["actor"] == slow, "turns are sorted by Speed")

	var tie_a := _fighter("TieA", 10)
	var tie_b := _fighter("TieB", 10)
	var a_first: int = 0
	for i: int in 200:
		var tie_turns: Array[Dictionary] = [{"actor": tie_a}, {"actor": tie_b}]
		BattleRules.sort_turns(tie_turns)
		if tie_turns[0]["actor"] == tie_a:
			a_first += 1
	_expect(a_first > 0 and a_first < 200, "Speed ties are broken randomly (%d/200)" % a_first)

	even_a.add_modifier(&"defense", BattleRules.DEFENSE_DOWN_MULTIPLIER, 3)
	_expect(even_a.get_stat(&"defense") == 8, "lowered Defense applies (got %d)" % even_a.get_stat(&"defense"))
	even_a.tick_modifiers()
	even_a.tick_modifiers()
	var expired: Array[StringName] = even_a.tick_modifiers()
	_expect(expired == [&"defense"] and even_a.get_stat(&"defense") == 10, "modifiers expire after their turns")

	var item := BattleAction.new()
	item.max_uses = 2
	var items: Array[BattleAction] = [item]
	var user := Combatant.new("User", BattleStats.new(), items, true)
	user.consume_use(item)
	user.consume_use(item)
	user.consume_use(item)
	_expect(user.uses_left(item) == 0, "item uses run out at 0")


func _fighter(fighter_name: String, speed: int) -> Combatant:
	var stats := BattleStats.new()
	stats.speed = speed
	var no_actions: Array[BattleAction] = []
	return Combatant.new(fighter_name, stats, no_actions)


func _expect(condition: bool, description: String) -> void:
	if not condition:
		_fail(description)


func _fail(description: String) -> void:
	_failures += 1
	push_error("FAIL: " + description)
	printerr("FAIL: " + description)
