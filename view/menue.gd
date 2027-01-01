class_name Menue
extends Control
## Hauptmenue, Lobby und das Menue waehrend der Runde. Entscheidet nichts selbst, meldet nur.

signal solo(direct: bool)       # direct = ohne die erste Maze-Phase, mit aufgeteilter Base
signal host(player_name: String)
signal join(player_name: String, address: String)
signal start(direct: bool)      # Host startet die Runde
signal restart
signal leave                    # Lobby oder Runde verlassen
signal resume
signal controls_changed         # Steuerung umgestellt
signal grade_changed            # Schwierigkeit umgestellt
signal sound_changed            # Lautstaerke oder stumm

const FILE := "user://spieler.json"
## Regler auf der Seite "Ton": Bus -> [Beschriftung, Probe, Startwert]
const TON := {"Gesamt": ["Gesamt", "bauen", "0.8"], "Effekte": ["Kampf und Bedienung", "bauen", "1"], "Umgebung": ["Umgebung", "", "0.8"]}

## Schwierigkeit: Schluessel in balance.json -> Name auf dem Knopf
const GRADE := {"leicht": "Leicht", "normal": "Normal", "schwer": "Schwer"}

const DIREKT := "Start im Angriff, mit Gold, Kernen und Heldenlevel wie nach Phase 1. Die Base ist aufgeteilt, auf jeder Seite der Front stehen drei Spawner."

var may_quit := true            # die Zufallstests schalten das ab
var page := ""
var view: Node                  # liefert die Bausteine fuer Text und Knoepfe
var router_text := ""
var _box: VBoxContainer
var _name: LineEdit
var _fullscreen: Button
var _address: LineEdit
var _message: Label
var _saved := {"name": "", "adresse": "", "steuerung": "maus", "stumm": "", "schwierigkeit": "normal"}
var _ingame := [false, false]
var _back_to_menu := false       # Nachfrage kam aus dem Menue und nicht ueber F5
var _after_sound: Callable       # Seite, von der aus der Ton eingestellt wird


func setup(v: Node) -> void:
	view = v
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.62)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shade)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	panel.grow_vertical = GROW_DIRECTION_BOTH
	add_child(panel)
	var m := MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + s, 28)
	panel.add_child(m)
	_box = VBoxContainer.new()
	_box.custom_minimum_size.x = 460
	_box.add_theme_constant_override("separation", 12)
	m.add_child(_box)
	var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	for b: String in TON: _saved["laut_" + b] = TON[b][2]
	if o is Dictionary:
		for k: String in _saved: if o.get(k) is String: _saved[k] = o[k]
	if _saved.name == "": _saved.name = OS.get_environment("USERNAME").left(16)
	if _saved.name == "": _saved.name = "Spieler"


func player_name() -> String:
	return _saved.name


## Steuerung mit WASD statt mit der Maus
func wasd() -> bool:
	return _saved.steuerung == "wasd"


func set_controls(to: String) -> void:
	if _saved.steuerung == to: return
	_saved.steuerung = to
	_save()
	controls_changed.emit()


func volume(bus: String) -> float:
	return clampf(_saved["laut_" + bus].to_float(), 0.0, 1.0)


func muted() -> bool:
	return _saved.stumm != ""


func toggle_mute() -> void:
	_saved.stumm = "" if muted() else "ja"
	_save()
	sound_changed.emit()


## Schwierigkeit der naechsten Runde
func grade() -> String:
	return _saved.schwierigkeit if _saved.schwierigkeit in GRADE else "normal"


func set_grade(to: String) -> void:
	if grade() == to: return
	_saved.schwierigkeit = to
	_save()
	grade_changed.emit()


## Knoepfe nebeneinander, der gewaehlte ist gedrueckt. options: Schluessel -> Text
func _choice(options: Dictionary, chosen: String, f: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_box.add_child(row)
	for k: String in options:
		var b: Button = view._button(row, options[k], f.bind(k))
		b.toggle_mode = true
		b.button_pressed = k == chosen
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 42


## Vor der Runde, beim Hosten in der Lobby. Darunter steht, was sie bedeutet.
func _grades(changed: Callable) -> void:
	_line("Schwierigkeit")
	_choice(GRADE, grade(), func(k: String) -> void: set_grade(k); changed.call())
	_line(_grade_text(view.own_cfg.schwierigkeit), 14)


func _grade_text(life: Dictionary) -> String:
	var more := roundi((life[grade()] / life.normal - 1.0) * 100.0)
	if more == 0: return "Gegner haben ihr normales Leben."
	return "Gegner, Bosse und ihre Gebäude haben %d %% %s Leben." % [absi(more), "mehr" if more > 0 else "weniger"]


func _controls(changed: Callable) -> void:
	_line("Steuerung des Helden")
	_choice({"maus": "Maus (klassisch)", "wasd": "WASD"}, _saved.steuerung, func(k: String) -> void: set_controls(k); changed.call())
	_line("WASD bewegt im Angriff den Helden, die Kamera folgt ihm. In der Verteidigung bewegen die Tasten die Kamera." if wasd()
		else "Rechtsklick schickt den Helden im Angriff los oder greift an. Die Kamera ist frei, die Leertaste holt sie zum Helden.", 14)


func _save() -> void:
	if is_instance_valid(_name): _saved.name = _name.text.strip_edges()
	if is_instance_valid(_address): _saved.adresse = _address.text.strip_edges()
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(_saved))


func _clear(title: String) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_name = null
	_address = null
	_message = null
	show()
	var t: Label = view._text(_box, 30)
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _big(t: String, f: Callable) -> Button:
	var b: Button = view._button(_box, t, f)
	b.custom_minimum_size.y = 50
	return b


func _line(t: String, size := 16, c := Color("b8c2d6")) -> Label:
	var l: Label = view._text(_box, size, c)
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 460
	return l


func _field(label: String, value: String, hint: String) -> LineEdit:
	_line(label)
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = hint
	e.custom_minimum_size.y = 42
	_box.add_child(e)
	return e


# --- Seiten ------------------------------------------------------------------

func show_main(message := "") -> void:
	page = "haupt"
	_clear("Koop-TD")
	if message != "": _line(message, 17, Color("ff9a7b"))
	_grades(func() -> void: _save(); show_main(message))
	_big("Allein spielen", func() -> void: _save(); solo.emit(false))
	_big("Direkt in Phase 2", func() -> void: _save(); solo.emit(true))
	_line(DIREKT, 14)
	_name = _field("Dein Name", _saved.name, "Name")
	_name.max_length = 16
	_big("Spiel hosten", func() -> void: _save(); host.emit(_saved.name))
	_address = _field("Adresse des Hosts", _saved.adresse, "zum Beispiel 192.168.178.20")
	var go := func() -> void: _save(); join.emit(_saved.name, _saved.adresse)
	_address.text_submitted.connect(func(_t: String) -> void: go.call())
	_big("Spiel beitreten", go)
	_controls(func() -> void: _save(); show_main(message))
	_line("Bis zu 6 Spieler. Einer hostet, die anderen treten mit seiner Adresse bei. Alle brauchen dieselbe Version (%s)." % Netz.version(), 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_box.add_child(row)
	for o: Array in [[_fullscreen_text(), func() -> void: view.toggle_fullscreen()], ["Ton einstellen", show_sound.bind(show_main)], ["Beenden", quit]]:
		var b: Button = view._button(row, o[0], o[1])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 50
		if o[0] == _fullscreen_text(): _fullscreen = b


func _fullscreen_text() -> String:
	return "Fenster (F11)" if get_window().mode == Window.MODE_FULLSCREEN else "Vollbild (F11)"


## Umgeschaltet, auch mit F11: die Aufschrift stimmt wieder
func fullscreen_changed(_full: bool) -> void:
	if page == "haupt" and is_instance_valid(_fullscreen): _fullscreen.text = _fullscreen_text()


## Lautstaerke. Von hier geht es zurueck auf die Seite, von der man kam.
func show_sound(from: Callable) -> void:
	page = "ton"
	_after_sound = from
	_save()
	_clear("Ton")
	for b: String in TON:
		var l := _line("")
		var sl := HSlider.new()
		sl.name = "Regler" + b
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = volume(b)
		sl.custom_minimum_size.y = 28
		sl.focus_mode = FOCUS_NONE
		_box.add_child(sl)
		var show_value := func() -> void: l.text = "%s: %d %%" % [TON[b][0], roundi(sl.value * 100)]
		show_value.call()
		sl.value_changed.connect(func(v: float) -> void:
			_saved["laut_" + b] = str(v)
			show_value.call()
			sound_changed.emit())
		sl.drag_ended.connect(func(_c: bool) -> void:
			_save()
			view.klang.probe(TON[b][1]))
	_big("Ton wieder einschalten" if muted() else "Ton ausschalten", func() -> void: toggle_mute(); show_sound(from))
	_line("Während der Runde schaltet M den Ton aus und wieder ein.", 14)
	_big("Zurück", back)


func show_wait(address: String) -> void:
	page = "warten"
	_clear("Verbinde ...")
	_line("Verbindung zu %s" % address)
	_big("Abbrechen", func() -> void: leave.emit())


func show_lobby(names: Array[String], me: int, is_host: bool, host_grade: String) -> void:
	page = "lobby"
	_clear("Lobby   %d von %d" % [names.size(), Netz.MAX])
	for i in names.size():
		_line("%s%s%s" % [names[i], "   (Host)" if i == 0 else "", "   (du)" if i == me else ""], 20, Netz.COLORS[i])
	if is_host:
		var local := Netz.local_addresses()
		for a in local: _copy_row("Im selben Netz", a)
		if local.is_empty(): _line("Keine Adresse im eigenen Netz gefunden.")
		if router_text.begins_with("="): _copy_row("Über das Internet", router_text.substr(1))
		else: _line(router_text, 14)
		_grades(func() -> void: show_lobby(names, me, is_host, grade()))
		_big("Runde starten", func() -> void: start.emit(false))
		_big("Direkt in Phase 2", func() -> void: start.emit(true))
		_line(DIREKT, 14)
	else:
		_line("Schwierigkeit: %s" % GRADE.get(host_grade, "Normal"), 18)
		_line("Der Host startet die Runde, sobald alle da sind.")
	_big("Verlassen", func() -> void: leave.emit())


func _copy_row(what: String, address: String) -> void:
	var row := HBoxContainer.new()
	_box.add_child(row)
	var l: Label = view._text(row, 17)
	l.text = "%s:  %s" % [what, address]
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	view._button(row, "Kopieren", func() -> void: DisplayServer.clipboard_set(address))


func show_ingame(can_restart: bool, multi: bool) -> void:
	page = "runde"
	_ingame = [can_restart, multi]
	_clear("Menü")
	if not view.sim.ended(): _line("Das Spiel ist für alle angehalten, solange du hier bist." if multi else "Das Spiel ist angehalten.").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line("Schwierigkeit: %s" % GRADE.get(view.sim.cfg.spiel.schwierigkeit, "Normal")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big("Weiterspielen", func() -> void: resume.emit())
	if can_restart: _big("Neu starten", ask_restart.bind(multi, true))
	_controls(func() -> void: show_ingame(_ingame[0], _ingame[1]))
	_big("Ton einstellen", show_sound.bind(func() -> void: show_ingame(_ingame[0], _ingame[1])))
	_keys()
	var lost := "Die laufende Runde geht verloren."
	if multi: lost = "Du bist der Host, die Runde endet damit für alle." if can_restart else "Die anderen bekommen dein Gold und deine Bauteile. Du kannst mit derselben Adresse wieder einsteigen."
	_big("Zum Hauptmenü", _ask.bind("Zum Hauptmenü?", lost, "Ja, zum Hauptmenü", func() -> void: leave.emit(), true))
	_big("Spiel beenden", _ask.bind("Spiel beenden?", lost, "Ja, beenden", quit, true))


func ask_restart(multi: bool, from_menu: bool) -> void:
	_ask("Neu starten?", "Die Runde beginnt für alle von vorn." if multi else "Die laufende Runde geht verloren.", "Ja, neu starten", func() -> void: restart.emit(), from_menu)


## Nachfrage vor allem, was die Runde beendet. Ist sie schon entschieden, geht es sofort.
func _ask(title: String, text: String, yes: String, f: Callable, from_menu: bool) -> void:
	if view.sim.ended():
		f.call()
		return
	page = "sicher"
	_back_to_menu = from_menu
	_clear(title)
	_line(text, 18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big(yes, f)
	_big("Abbrechen", back)


## Eine Seite zurueck, auch mit Esc
func back() -> void:
	if page == "ton": _after_sound.call()
	elif page == "sicher" and _back_to_menu: show_ingame(_ingame[0], _ingame[1])
	else: hide()


# Je Zeile: Taste, Wirkung und, wenn es nur fuer eine Steuerung oder mit Arbeitern gilt, welche
const KEYS := [
	["Links", "Bauen, Turm auswählen"], ["Links ziehen", "Linie, auch diagonal, folgt Mauern"], ["mit Umschalt", "Direkt an Mauern anbauen"],
	["2× Rechts", "Alle eigenen Türme auf diesen Gegner"],
	["Rechts", "Held schicken, Ziel wählen, abbrechen", "maus"], ["WASD", "Verteidigung: Kamera, Angriff: Held", "wasd"],
	["Rechts", "Ziel wählen, Bauen abbrechen", "wasd"],
	["Leertaste", "Zum Helden, halten: ihm folgen", "maus"], ["Leertaste", "Kamera zurück zum Helden", "wasd"],
	["Mausrad halten", "Kamera drehen, Doppelklick: gerade"], ["WASD, Pfeile", "Kamera, auch am Bildrand", "maus"], ["Pfeile", "Kamera", "wasd"], ["1 bis 8", "Baumenü, nochmal: andere Stufe"], ["0", "Abreißen"], ["B", "Arbeiter kaufen", "arbeiter"], ["U", "Bereit für Start, Angriff oder Boss"], ["G", "Plus im Baumenü oder Mini-Boss"], ["Rechts auf Einheit", "Im Angriff: 5 bestellen"], ["Doppelklick", "Alle Türme dieser Art auswählen"], ["Alt", "Leben der Gegner und kleine Zahlen an/aus"], ["H", "Alle Türme dieser Linie aufwerten"],
	["Q", "Fähigkeit 1: halten zum Zielen, loslassen"], ["E", "Fähigkeit 2"], ["R", "Stärkste Fähigkeit"], ["Klick auf Q, E, R", "Geht auch, danach aufs Ziel"], ["F", "Kamera folgt dauerhaft"],
	["T", "Stelle markieren"], ["V, Z, X", "Turm aufwerten, Ziel, abreißen"],
	["+ und -", "Spieltempo 1- bis 4-fach"], ["Esc", "Menü und Pause"], ["M", "Ton aus und an"],
	["F1", "Entwickleroptionen"], ["F11", "Vollbild"]]


## Die Tasten in zwei Spalten
func _keys() -> void:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 3)
	_box.add_child(g)
	for k: Array in KEYS:
		if k.size() > 2 and k[2] != _saved.steuerung and not (k[2] == "arbeiter" and view.cfg.schalter.arbeiter > 0): continue
		var a: Label = view._text(g, 17, UiTeile.GOLD)
		a.text = k[0]
		var b: Label = view._text(g, 17, Color("d5d0c4"))
		b.text = k[1]


func quit() -> void:
	if may_quit: get_tree().quit()
