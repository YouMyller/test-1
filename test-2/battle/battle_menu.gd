class_name BattleMenu
extends VBoxContainer
## The player's command menu. Level 1 picks a category (Action, Fight,
## Think, Item), level 2 an action in it, and level 3 a target if the action
## hits one enemy and several are left. "cancel" goes back one level.

signal action_chosen(action: BattleAction, target: Combatant)

enum Level { CATEGORY, ACTION, TARGET }

## Indexed by BattleAction.Category.
const CATEGORY_NAMES: Array[String] = ["Action", "Fight", "Think", "Item"]
const CATEGORY_HINTS: Array[String] = [
	"Do something other than fighting.",
	"Attack an enemy.",
	"Use your head.",
	"Use an item.",
]
const EMPTY_HINTS: Array[String] = [
	"You can't think of anything to do.",
	"You don't know how to fight.",
	"Nothing comes to mind.",
	"You have no items left.",
]
const CURSOR: String = "> "
const NO_CURSOR: String = "   "
const COLUMNS: int = 2
const SELECTED_COLOR: Color = Color(1, 0.85, 0.2)

var _player: Combatant
var _enemies: Array[Combatant] = []
var _level: Level = Level.CATEGORY
## Remembered between turns, like in most RPGs.
var _category: int = BattleAction.Category.FIGHT
var _index: int = 0
var _actions: Array[BattleAction] = []
var _chosen: BattleAction
var _category_labels: Array[Label] = []

@onready var _category_row: HBoxContainer = $CategoryRow
@onready var _grid: GridContainer = $ActionGrid
@onready var _description: Label = $Description


func _ready() -> void:
	for category_name: String in CATEGORY_NAMES:
		var label := Label.new()
		_category_row.add_child(label)
		_category_labels.append(label)
	_grid.columns = COLUMNS
	hide()


## Shows the menu at the category level. `enemies` should only contain
## enemies that can still be targeted.
func open(player: Combatant, enemies: Array[Combatant]) -> void:
	_player = player
	_enemies = enemies
	_level = Level.CATEGORY
	show()
	_refresh()


func close() -> void:
	_show_target(null)
	hide()


func is_choosing_category() -> bool:
	return visible and _level == Level.CATEGORY


func current_category() -> int:
	return _category


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"confirm"):
		get_viewport().set_input_as_handled()
		_confirm()
	elif event.is_action_pressed(&"cancel"):
		get_viewport().set_input_as_handled()
		_back()
	elif event.is_action_pressed(&"move_left"):
		get_viewport().set_input_as_handled()
		_move(-1, 0)
	elif event.is_action_pressed(&"move_right"):
		get_viewport().set_input_as_handled()
		_move(1, 0)
	elif event.is_action_pressed(&"move_up"):
		get_viewport().set_input_as_handled()
		_move(0, -1)
	elif event.is_action_pressed(&"move_down"):
		get_viewport().set_input_as_handled()
		_move(0, 1)


func _move(dx: int, dy: int) -> void:
	match _level:
		Level.CATEGORY:
			if dx != 0:
				_category = wrapi(_category + dx, 0, CATEGORY_NAMES.size())
		Level.ACTION:
			var next: int = _index + dx + dy * COLUMNS
			if next >= 0 and next < _actions.size():
				_index = next
		Level.TARGET:
			if dx != 0:
				_index = wrapi(_index + dx, 0, _enemies.size())
	_refresh()


func _confirm() -> void:
	match _level:
		Level.CATEGORY:
			_actions = _available_actions(_category)
			if _actions.is_empty():
				_description.text = EMPTY_HINTS[_category]
				return
			_level = Level.ACTION
			_index = 0
			_refresh()
		Level.ACTION:
			_chosen = _actions[_index]
			match _chosen.target:
				BattleAction.Target.SELF:
					action_chosen.emit(_chosen, _player)
				BattleAction.Target.ALL_ENEMIES:
					action_chosen.emit(_chosen, null)
				_:
					if _enemies.size() == 1:
						action_chosen.emit(_chosen, _enemies[0])
					else:
						_level = Level.TARGET
						_index = 0
						_refresh()
		Level.TARGET:
			action_chosen.emit(_chosen, _enemies[_index])


func _back() -> void:
	match _level:
		Level.ACTION:
			_level = Level.CATEGORY
		Level.TARGET:
			_level = Level.ACTION
			_index = maxi(0, _actions.find(_chosen))
	_refresh()


func _available_actions(category: int) -> Array[BattleAction]:
	var result: Array[BattleAction] = []
	for action: BattleAction in _player.actions:
		if action.category == category and _player.uses_left(action) != 0:
			result.append(action)
	return result


func _refresh() -> void:
	for i: int in _category_labels.size():
		var label: Label = _category_labels[i]
		var selected: bool = i == _category
		var cursor: String = CURSOR if selected and _level == Level.CATEGORY else NO_CURSOR
		label.text = cursor + CATEGORY_NAMES[i]
		label.modulate = SELECTED_COLOR if selected else Color.WHITE

	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()

	match _level:
		Level.CATEGORY:
			_description.text = CATEGORY_HINTS[_category]
			_show_target(null)
		Level.ACTION:
			for i: int in _actions.size():
				var action: BattleAction = _actions[i]
				var text: String = action.display_name
				var uses: int = _player.uses_left(action)
				if uses > 0:
					text += " x%d" % uses
				_add_grid_label(text, i == _index)
			_description.text = _actions[_index].description
			_show_target(null)
		Level.TARGET:
			for i: int in _enemies.size():
				_add_grid_label(_enemies[i].display_name, i == _index)
			_description.text = "%s: choose a target." % _chosen.display_name
			_show_target(_enemies[_index])


func _add_grid_label(text: String, selected: bool) -> void:
	var label := Label.new()
	label.text = (CURSOR if selected else NO_CURSOR) + text
	label.custom_minimum_size.x = 320.0
	_grid.add_child(label)


func _show_target(target: Combatant) -> void:
	for enemy: Combatant in _enemies:
		if enemy.view != null:
			enemy.view.set_targeted(enemy == target)
