extends SceneTree
## Grundlage der Tests, die das echte Spiel mit Maus und Tasten bedienen: bauen.gd, steuerung.gd, start.gd.
## Bilder ohne Bedienung macht blick.gd.
var main: Node3D
var out := ""

func _init() -> void: run()

## Der eigentliche Test, steht in der abgeleiteten Datei.
func run() -> void: quit()

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(n: String) -> void:
	await frames(2)
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func screen(c: Vector2i) -> Vector2:
	return main.cam.unproject_position(Vector3(c.x + 0.5, 0, c.y + 0.5))

func mouse(p: Vector2, pressed: Variant = null, held := false, mask := 0) -> void:
	var t := root.get_final_transform()
	if pressed == null:
		var m := InputEventMouseMotion.new()
		m.position = t * p; m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if held else mask
		if mask == 0: root.warp_mouse(p)
		Input.parse_input_event(m)
	else:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT; b.pressed = pressed
		b.position = t * p; b.global_position = b.position
		Input.parse_input_event(b)
	await frames(3)

func key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k; e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	await release(k)

func release(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k; e.pressed = false
	Input.parse_input_event(e)
	await frames(2)

func hold(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k; e.pressed = true
	Input.parse_input_event(e)
	await frames(4)


func button(b_: int, pressed: bool, p: Vector2) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = b_; b.pressed = pressed
	b.position = root.get_final_transform() * p; b.global_position = b.position
	Input.parse_input_event(b)
	await frames(3)


func rclick(c: Vector2i) -> void:
	await rclick_at(screen(c))


func rclick_at(p: Vector2) -> void:
	await mouse(p)
	for down: bool in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_RIGHT; b.pressed = down
		b.position = root.get_final_transform() * p; b.global_position = b.position
		Input.parse_input_event(b)
		await frames(3)
