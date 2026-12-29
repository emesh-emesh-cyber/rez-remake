extends CanvasLayer
# zasobniky, nabijeni (R) a ubytek ucinnosti na dalku

const FX := preload("res://scripts/fx.gd")
const RELOAD_SOUND := preload("res://assets/audio/pistol-cock-extended.wav")
const MAG := {1: 17, 2: 8}
var ammo := {1: 17, 2: 8}
var time_left := 0.0
var reloading := 0 # cislo zbrane, 0 = nenabiji se
var label := Label.new()
var click := AudioStreamPlayer.new()
var reload_audio := AudioStreamPlayer.new()

func _ready() -> void:
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.position -= Vector2(24, 24)
	label.add_theme_font_size_override("font_size", 28)
	add_child(label)
	click.stream = FX.shot_sound(0.08, 60.0, 900.0)
	add_child(click)
	reload_audio.stream = RELOAD_SOUND
	add_child(reload_audio)

static func damage(weapon: int, dist: float) -> int:
	if weapon == 1: # pistole: plna do 15 m, na 40 m 60 %
		return roundi(25.0 * clampf(remap(dist, 15.0, 40.0, 1.0, 0.6), 0.6, 1.0))
	# brokovnice (na brok): plna do 4 m, na 16 m 10 %
	return maxi(1, roundi(18.0 * clampf(remap(dist, 4.0, 16.0, 1.0, 0.1), 0.1, 1.0)))

func try_fire(weapon: int) -> bool:
	if reloading == weapon:
		if weapon == 1 or ammo[2] == 0:
			return false
		reloading = 0 # brokovnici jde nabijeni prerusit vystrelem
		reload_audio.stop()
	if ammo[weapon] == 0:
		start_reload(weapon)
		return false
	ammo[weapon] -= 1
	return true

func start_reload(weapon: int) -> void:
	if reloading == weapon or ammo[weapon] == MAG[weapon]:
		return
	reload_audio.stop()
	reloading = weapon
	var player := get_parent()
	time_left = float(player.call("get_pistol_reload_duration")) if weapon == 1 and player.has_method("get_pistol_reload_duration") else (1.4 if weapon == 1 else 0.45)
	reload_audio.play()
	if weapon == 1 and player.has_method("play_pistol_action"):
		player.call("play_pistol_action", "pistol_reload")
	if weapon == 1:
		_drop(Vector3(0.03, 0.11, 0.045), Color(0.08, 0.08, 0.08), -0.9)

func _drop(size: Vector3, color: Color, dy: float) -> void:
	var player := get_parent() as Node3D
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.mesh = mesh
	get_tree().current_scene.add_child(part)
	var hand: Vector3 = player.hand_attach.global_position
	# zasobnik vypadne z ruky, naboj se do ni naopak zasune
	part.global_position = hand if dy < 0 else hand - Vector3(0, dy, 0)
	var tween := part.create_tween()
	tween.tween_property(part, "global_position", part.global_position + Vector3(0, dy, 0), 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(part.queue_free)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_R:
		start_reload(get_parent().current_weapon)

func _process(delta: float) -> void:
	var weapon: int = get_parent().current_weapon
	if reloading != 0 and reloading != weapon:
		var cancelled_reload := reloading
		reloading = 0 # prepnuti zbrane nabijeni zrusi
		reload_audio.stop()
		if cancelled_reload == 1 and get_parent().has_method("stop_pistol_action"):
			get_parent().call("stop_pistol_action")
	if reloading != 0:
		time_left -= delta
		if time_left <= 0.0:
			click.play()
			if reloading == 1:
				ammo[1] = MAG[1]
				reloading = 0
				reload_audio.stop()
				var player := get_parent()
				if player.has_method("stop_pistol_action"):
					player.call("stop_pistol_action")
			else:
				ammo[2] += 1
				_drop(Vector3(0.025, 0.025, 0.07), Color(0.75, 0.08, 0.05), 0.35)
				if ammo[2] == MAG[2]:
					reloading = 0
					reload_audio.stop()
				else:
					time_left = 0.45
	label.text = "%d / %d%s" % [ammo[weapon], MAG[weapon], "  NABÍJÍM..." if reloading else ""]
