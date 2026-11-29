class_name BattleAction
extends Resource
## One command that the player or an enemy can use in battle.
##
## Text fields are templates: "{user}" and "{target}" are replaced with the
## names of the fighters involved.

## Menu group. The order here is the order shown in the battle menu.
enum Category { ACTION, FIGHT, THINK, ITEM }
## Who the action affects. For enemies, ONE_ENEMY means the player.
enum Target { SELF, ONE_ENEMY, ALL_ENEMIES }
## What the action does; see BattleRules for the formulas.
enum Kind { MELEE, RANGED, MENTAL, FOCUS, ANALYZE, HEAL, CHECK }
## Effect applied by a successful MENTAL action.
enum Status { NONE, LOWER_DEFENSE, SKIP_TURN, LEAVE_BATTLE }

@export var display_name: String = ""
@export var category: Category = Category.FIGHT
@export_multiline var description: String = ""
@export var target: Target = Target.ONE_ENEMY
@export var kind: Kind = Kind.MELEE
## Base damage (MELEE/RANGED), HP restored (HEAL) or Focus strength in percent (FOCUS).
@export var power: int = 10

@export_group("Mental")
## Success chance when the user's Charisma equals the target's Will.
@export_range(0.0, 1.0) var base_chance: float = 0.5
@export var status: Status = Status.NONE
## How many turns LOWER_DEFENSE lasts.
@export var status_turns: int = 3
@export var success_message: String = ""
@export var fail_message: String = "{target} isn't impressed."

@export_group("Text")
## Line shown when the action is used. Leave empty for no line.
@export var message: String = "{user} attacks {target}!"

@export_group("Item")
## How many times the action can be used per battle; 0 means unlimited.
@export var max_uses: int = 0
