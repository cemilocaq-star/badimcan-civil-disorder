extends Node3D
const Sound = preload("res://core/sound.gd")
# Limbs, blinking and mouth for the eggplant. Driven by how the node actually moves,
# so the local player, network avatars and NPCs all animate without extra sync.
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var lid_l: Node3D
var lid_r: Node3D
var smile: Node3D
var open: Node3D
var last := Vector3.ZERO
var speed := 0.0
var air := 0.0
var step := 0.0
var blink := 2.0

func _ready() -> void:
	arm_l = get_node("ArmL")
	arm_r = get_node("ArmR")
	leg_l = get_node("LegL")
	leg_r = get_node("LegR")
	lid_l = get_node("LidL")
	lid_r = get_node("LidR")
	smile = get_node("Smile")
	open = get_node("MouthOpen")
	open.visible = false
	blink = randf_range(.5, 4.0)
	last = global_position

func _process(dt: float) -> void:
	if dt <= 0.0: return
	var body: Node3D = get_parent().get_parent()
	var d := body.global_position - last
	last = body.global_position
	var flat := Vector2(d.x, d.z).length() / dt
	if flat > 80.0: flat = 0.0
	speed = lerpf(speed, flat, minf(1.0, 12.0 * dt))
	air = lerpf(air, clampf(absf(d.y / dt) / 4.0, 0.0, 1.0), minf(1.0, 10.0 * dt))
	var before := floori(step / PI)
	step += dt * clampf(speed * 1.7, 0.0, 15.0)
	# a foot lands every half turn of the stride
	if floori(step / PI) != before and body is CharacterBody3D and Sound.instance and speed > 1.0 \
			and air < 0.3 and position.y < 0.02 and body.get("ride") == null and body.get("pose") == 0:
		Sound.instance.step(body.global_position, clampf(speed / 9.0, 0.35, 1.0))
	var amount := clampf(speed / 6.0, 0.0, 1.0)
	var swing := sin(step) * amount * .85
	var idle := sin(Time.get_ticks_msec() * .002 + get_instance_id() % 7) * .04
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing
	var up := air * 1.6
	var wave := 0.0
	if open.visible:
		up = 2.1
		wave = sin(Time.get_ticks_msec() * .02) * .5
	elif position.y > .02:
		up = 1.7
		wave = sin(Time.get_ticks_msec() * .012) * .6
	arm_l.rotation = Vector3(-swing * .9 + wave, 0, -up - idle)
	arm_r.rotation = Vector3(swing * .9 - wave, 0, up + idle)
	var holder := get_parent().get_node_or_null("Holder")
	if holder and holder.get_meta("w") >= 0 and not open.visible:
		arm_l.rotation = Vector3(-1.2, 0, -.12)  # aim the held weapon
	smile.visible = not open.visible
	blink -= dt
	var shut := 1.25 if blink < .13 else 0.0
	if blink < 0.0: blink = randf_range(1.5, 5.0)
	lid_l.rotation.x = shut
	lid_r.rotation.x = shut
