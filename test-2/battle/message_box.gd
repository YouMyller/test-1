class_name MessageBox
extends Label
## Battle text box. show_line() types a line out letter by letter and then
## waits for "confirm". Pressing "confirm" while the line is still typing
## shows all of it at once.

signal _advanced

const CHARS_PER_SECOND: float = 50.0
const PREFIX: String = "* "

var _tween: Tween
var _waiting: bool = false


## Await this: returns once the player has read the line and pressed confirm.
func show_line(line: String) -> void:
	text = PREFIX + line
	visible_ratio = 0.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "visible_ratio", 1.0, maxf(text.length() / CHARS_PER_SECOND, 0.05))
	_waiting = true
	await _advanced
	_waiting = false


func _unhandled_input(event: InputEvent) -> void:
	if not _waiting or not is_visible_in_tree() or not event.is_action_pressed(&"confirm"):
		return
	get_viewport().set_input_as_handled()
	if visible_ratio < 1.0:
		_tween.kill()
		visible_ratio = 1.0
	else:
		_advanced.emit()
