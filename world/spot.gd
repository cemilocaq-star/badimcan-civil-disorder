extends Node3D
# A place where "interact" does something: a chair, a counter, a machine.
const Loc = preload("res://core/loc.gd")

var kind := ""
var text := ""               # Azerbaijani source string
var note := ""               # not translated: a price, for example
var radius := 2.0
var on_use := Callable()
var available := Callable()  # optional: false while somebody else is using it

func _init() -> void:
	add_to_group("interactable")

func reach(player: Node3D) -> float:
	var d := global_position - player.global_position
	if absf(d.y) > 2.0: return INF
	var flat := Vector2(d.x, d.z).length()
	return flat if flat < radius else INF

func prompt(_player: Node3D) -> String:
	if available.is_valid() and not available.call(): return ""
	return Loc.t(text) + note

func interact(_player: Node3D) -> void:
	if on_use.is_valid(): on_use.call()
