extends Control
## A turn-based battle between the player and one or more enemies.
##
## Each round: the player picks an action in the BattleMenu, then the
## player and every enemy act once, in Speed order (ties broken randomly).
## Each action shows a line of text in the MessageBox and may play an
## animation and apply an effect. The formulas live in BattleRules.
##
## When the battle ends, battle_finished is emitted. If nothing is connected
## to it (the scene was run on its own for testing), confirm restarts it.

signal battle_finished(won: bool)
signal _confirmed

const BATTLE_ENEMY_SCENE: PackedScene = preload("res://battle/battle_enemy.tscn")
const SCREEN_SHAKE: float = 8.0
const HURT_COLOR: Color = Color(1, 0.3, 0.3)
const STATUS_COLOR: Color = Color(0.8, 0.6, 1.0)

@export var player: PlayerData
@export var enemies: Array[EnemyData] = []

var _player: Combatant
var _enemies: Array[Combatant] = []
var _waiting_for_confirm: bool = false

@onready var _enemy_row: HBoxContainer = %EnemyRow
@onready var _player_status: Control = %PlayerStatus
@onready var _player_name: Label = %PlayerName
@onready var _player_hp: Label = %PlayerHP
@onready var _menu: BattleMenu = %BattleMenu
@onready var _message_box: MessageBox = %MessageBox
@onready var _game_over: Control = %GameOver
@onready var _game_over_label: Label = %GameOverLabel


func _ready() -> void:
	_game_over.hide()
	if player == null or enemies.is_empty():
		push_error("The battle needs a player and at least one enemy.")
		return
	_player = Combatant.from_player(player)
	var names: Array[String] = _unique_names()
	for i: int in enemies.size():
		var enemy := Combatant.from_enemy(enemies[i])
		enemy.display_name = names[i]
		var view := BATTLE_ENEMY_SCENE.instantiate() as BattleEnemy
		_enemy_row.add_child(view)
		view.setup(enemies[i], enemy.display_name)
		enemy.view = view
		_enemies.append(enemy)
	_update_player_status()
	_run()


func _unhandled_input(event: InputEvent) -> void:
	if _waiting_for_confirm and event.is_action_pressed(&"confirm"):
		get_viewport().set_input_as_handled()
		_confirmed.emit()


# --- Battle flow -------------------------------------------------------------

func _run() -> void:
	await _say(_intro_text())
	while not _is_over():
		_message_box.hide()
		_menu.open(_player, _active_enemies())
		var choice: Array = await _menu.action_chosen
		_menu.close()
		await _play_round(choice[0] as BattleAction, choice[1] as Combatant)
	await _finish()


func _play_round(player_action: BattleAction, player_target: Combatant) -> void:
	var turns: Array[Dictionary] = [{"actor": _player, "action": player_action, "target": player_target}]
	for enemy: Combatant in _active_enemies():
		if not enemy.actions.is_empty():
			turns.append({"actor": enemy, "action": BattleRules.pick_action(enemy.actions), "target": _player})
	BattleRules.sort_turns(turns)

	for turn: Dictionary in turns:
		var actor: Combatant = turn["actor"]
		if not actor.is_active():
			continue
		if actor.skip_next_turn:
			actor.skip_next_turn = false
			await _say("%s is too shaken to move!" % actor.display_name)
			continue
		await _perform(actor, turn["action"], turn["target"])
		if _is_over():
			return

	for fighter: Combatant in _all_fighters():
		for stat: StringName in fighter.tick_modifiers():
			if fighter.is_active():
				await _say("%s's %s is back to normal." % [fighter.display_name, BattleStats.label(stat)])


func _finish() -> void:
	var won: bool = _player.is_active()
	var standalone: bool = battle_finished.get_connections().is_empty()
	if won:
		await _say("You won!")
	else:
		_game_over_label.text = "GAME OVER\n\nPress confirm to try again." if standalone else "GAME OVER"
		_game_over.show()
	battle_finished.emit(won)
	if standalone:
		if won:
			await _say("Press confirm to fight again.")
		else:
			await _wait_for_confirm()
		get_tree().reload_current_scene()


# --- Actions -----------------------------------------------------------------

func _perform(user: Combatant, action: BattleAction, chosen: Combatant) -> void:
	var targets: Array[Combatant] = _targets_for(user, action, chosen)
	if targets.is_empty():
		return
	user.consume_use(action)
	if not action.message.is_empty():
		await _say(_format(action.message, user, targets))

	match action.kind:
		BattleAction.Kind.MELEE, BattleAction.Kind.RANGED:
			await _attack(user, action, targets)
		BattleAction.Kind.MENTAL:
			for target: Combatant in targets:
				await _mental(user, action, target)
		BattleAction.Kind.FOCUS:
			user.focus_multiplier = BattleRules.focus_multiplier(user, action)
			await _play_status(user)
			await _say("%s's next attack will be %d%% stronger." % [user.display_name, roundi((user.focus_multiplier - 1.0) * 100.0)])
		BattleAction.Kind.ANALYZE:
			for target: Combatant in targets:
				await _say(BattleRules.describe(target))
				var hint: String = BattleRules.analyze_hint(user, target)
				if not hint.is_empty():
					await _say(hint)
		BattleAction.Kind.HEAL:
			for target: Combatant in targets:
				var healed: int = target.heal(action.power)
				_update_player_status()
				if healed > 0:
					await _say("%s recovers %d HP." % [target.display_name, healed])
				else:
					await _say("%s's HP is already full." % target.display_name)
		BattleAction.Kind.CHECK:
			for target: Combatant in targets:
				await _say(target.check_text if not target.check_text.is_empty() else "Nothing special about %s." % target.display_name)


func _attack(user: Combatant, action: BattleAction, targets: Array[Combatant]) -> void:
	if user.view != null:
		await user.view.play_attack()
	for target: Combatant in targets:
		var amount: int = BattleRules.damage(user, target, action)
		target.take_damage(amount)
		await _play_hit(target)
		await _say("%s takes %d damage." % [target.display_name, amount])
		if target.hp == 0:
			await _defeat(target)
	user.focus_multiplier = 1.0


func _mental(user: Combatant, action: BattleAction, target: Combatant) -> void:
	var chance: float = BattleRules.mental_chance(user, target, action)
	# The player can't be talked out of their own battle.
	var allowed: bool = not (target.is_player and action.status == BattleAction.Status.LEAVE_BATTLE)
	if not allowed or not BattleRules.roll(chance):
		await _say(_format(action.fail_message, user, [target]))
		return
	match action.status:
		BattleAction.Status.LOWER_DEFENSE:
			target.add_modifier(&"defense", BattleRules.DEFENSE_DOWN_MULTIPLIER, action.status_turns)
		BattleAction.Status.SKIP_TURN:
			target.skip_next_turn = true
		BattleAction.Status.LEAVE_BATTLE:
			target.gone = true
	if action.status == BattleAction.Status.LEAVE_BATTLE and target.view != null:
		await target.view.play_leave()
	else:
		await _play_status(target)
	if not action.success_message.is_empty():
		await _say(_format(action.success_message, user, [target]))


func _defeat(target: Combatant) -> void:
	if target.is_player:
		await _say("%s collapses..." % target.display_name)
	else:
		await target.view.play_defeat()
		await _say("%s is defeated!" % target.display_name)


func _targets_for(user: Combatant, action: BattleAction, chosen: Combatant) -> Array[Combatant]:
	var result: Array[Combatant] = []
	match action.target:
		BattleAction.Target.SELF:
			result.append(user)
		BattleAction.Target.ALL_ENEMIES:
			if user.is_player:
				result = _active_enemies()
			elif _player.is_active():
				result.append(_player)
		_:
			if not user.is_player:
				if _player.is_active():
					result.append(_player)
			elif chosen != null and chosen.is_active():
				result.append(chosen)
			else:
				var active: Array[Combatant] = _active_enemies()
				if not active.is_empty():
					result.append(active[0])
	return result


# --- Animations --------------------------------------------------------------

func _play_hit(target: Combatant) -> void:
	if target.view != null:
		await target.view.play_hit()
		return
	_update_player_status()
	_player_hp.modulate = HURT_COLOR
	var tween: Tween = create_tween()
	for i: int in 3:
		tween.tween_property(self, "position", Vector2(SCREEN_SHAKE, -SCREEN_SHAKE * 0.5), 0.04)
		tween.tween_property(self, "position", Vector2(-SCREEN_SHAKE, SCREEN_SHAKE * 0.5), 0.04)
	tween.tween_property(self, "position", Vector2.ZERO, 0.04)
	tween.tween_property(_player_hp, "modulate", Color.WHITE, 0.3)
	await tween.finished


func _play_status(target: Combatant) -> void:
	if target.view != null:
		await target.view.play_status()
		return
	var tween: Tween = create_tween()
	tween.tween_property(_player_status, "modulate", STATUS_COLOR, 0.15)
	tween.tween_property(_player_status, "modulate", Color.WHITE, 0.25)
	await tween.finished


# --- Helpers -----------------------------------------------------------------

func _say(line: String) -> void:
	_message_box.show()
	await _message_box.show_line(line)


func _wait_for_confirm() -> void:
	_waiting_for_confirm = true
	await _confirmed
	_waiting_for_confirm = false


func _format(template: String, user: Combatant, targets: Array[Combatant]) -> String:
	var target_name: String = targets[0].display_name if targets.size() == 1 else "everyone"
	return template.format({"user": user.display_name, "target": target_name})


func _update_player_status() -> void:
	_player_name.text = _player.display_name
	_player_hp.text = "HP %d / %d" % [_player.hp, _player.get_stat(&"max_hp")]


func _active_enemies() -> Array[Combatant]:
	var result: Array[Combatant] = []
	for enemy: Combatant in _enemies:
		if enemy.is_active():
			result.append(enemy)
	return result


func _all_fighters() -> Array[Combatant]:
	var result: Array[Combatant] = [_player]
	result.append_array(_enemies)
	return result


func _is_over() -> bool:
	return not _player.is_active() or _active_enemies().is_empty()


func _intro_text() -> String:
	var names: Array[String] = []
	for enemy: Combatant in _enemies:
		names.append(enemy.display_name)
	if names.size() == 1:
		return "%s appears!" % names[0]
	return "%s and %s appear!" % [", ".join(PackedStringArray(names.slice(0, -1))), names[-1]]


## Enemy names, with " A", " B"... added when the same name appears twice.
func _unique_names() -> Array[String]:
	var counts: Dictionary[String, int] = {}
	for data: EnemyData in enemies:
		counts[data.display_name] = counts.get(data.display_name, 0) + 1
	var seen: Dictionary[String, int] = {}
	var result: Array[String] = []
	for data: EnemyData in enemies:
		var base: String = data.display_name
		if counts[base] == 1:
			result.append(base)
		else:
			seen[base] = seen.get(base, 0) + 1
			result.append("%s %s" % [base, String.chr(64 + seen[base])])
	return result
