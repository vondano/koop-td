class_name Netz
extends RefCounted
## Mehrspieler. Einer hostet und ist Taktgeber, bis zu fuenf treten bei. Jeder PC rechnet
## dieselbe Simulation: Befehle gehen zum Host, der sie einem Schritt zuordnet und an alle
## schickt. Uebertragen werden nur Befehle, deshalb ist die Menge der Gegner egal.
## Pruefsummen erkennen Abweichungen, dann schickt der Host seinen ganzen Stand.

signal lobby_changed
signal started(sim: Sim)            # neue Runde oder neuer Stand vom Host, siehe fresh
signal closed(why: String)          # Verbindung weg oder abgelehnt

enum Mode { OFF, HOST, CLIENT }
const PORT := 24555
const MAX := 6
const COLORS: Array[Color] = [Color("4cc4ff"), Color("ffa03c"), Color("64dc64"), Color("ff78b4"), Color("ffe650"), Color("f0f0f0")]
const CHECK := 20                   # alle so viele Schritte meldet sich jeder Mitspieler
const BUFFER := 2                   # so viele Schritte Vorrat gleichen Schwankungen aus
const CONNECT_S := 8.0
const WAIT_LAG := 100               # so viele Schritte zurueck, dann wartet der Host

# Befehle, die ein Mitspieler schicken darf, mit ihren Feldern
const ALLOWED := {
	"bauen": {"kind": TYPE_STRING, "cell": TYPE_VECTOR2I}, "abreissen": {"cell": TYPE_VECTOR2I},
	"vormerken": {"kind": TYPE_STRING, "cell": TYPE_VECTOR2I}, "vormerkung_weg": {"cell": TYPE_VECTOR2I}, "fokus": {"gegner": TYPE_INT}, "linie_hoch": {"kind": TYPE_STRING},
	"ziel": {"cell": TYPE_VECTOR2I, "ziel": TYPE_STRING}, "tempo": {"stufe": TYPE_INT},
	"arbeiter": {}, "kredit": {}, "tilgen": {}, "rolle": {"rolle": TYPE_STRING}, "karte": {"karte": TYPE_STRING},
	"upgrade": {"teil": TYPE_STRING}, "einheiten_upgrade": {}, "kaufen": {"kind": TYPE_STRING}, "abbestellen": {"kind": TYPE_STRING}, "mini_rufen": {},
	"held_gehe": {"pos": TYPE_VECTOR2}, "held_angriff": {"ziel": TYPE_INT, "folgen": TYPE_BOOL},
	"held_ziel": {"gegner": TYPE_INT, "folgen": TYPE_BOOL}, "held_lauf": {"dir": TYPE_VECTOR2},
	"held_flaeche": {"pos": TYPE_VECTOR2}, "held_berserker": {}, "held_ultimate": {"pos": TYPE_VECTOR2},
	"held_wahl": {"held": TYPE_STRING}, "held_fest": {"an": TYPE_BOOL},
	"gold_geben": {"an": TYPE_INT, "menge": TYPE_FLOAT}, "gold_bitte": {}, "pause": {"an": TYPE_BOOL},
	"markieren": {"pos": TYPE_VECTOR2, "gegner": TYPE_INT, "text": TYPE_STRING},
}

var mode := Mode.OFF
var me := 0
var names: Array[String] = []       # Platznummer = Spielernummer
var in_game := false
var grade := "normal"               # Schwierigkeit der naechsten Runde, waehlt der Host
var fresh := true                   # false = nur der Stand wurde ersetzt, die Runde laeuft weiter
var alpha := 0.0                    # Anteil des laufenden Schritts, fuer die Darstellung
var resyncs := 0
var checks := 0                     # nur Host: verglichene Pruefsummen
var address := ""

var _peer: ENetMultiplayerPeer
var _slots: Array[int] = []         # nur Host: Verbindung je Platz, 1 = Host, 0 = weg
var _acked: Array[int] = []         # nur Host: zuletzt gemeldeter Schritt je Platz
var _sent_state: Array[int] = []    # nur Host: Schritt des letzten Stands je Platz
var _sums := {}                     # Schritt -> Pruefsumme
var _pending: Array[Dictionary] = []
var _queue: Array = []              # nur Mitspieler: Befehle je Schritt
var _step := 0
var _acc := 0.0
var _connecting := 0.0
var _name := ""
var _sim: Sim


# --- Verbindung --------------------------------------------------------------

func host(player_name: String, port := PORT) -> String:
	close()
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_server(port, MAX + 2) != OK:
		_peer = null
		return "Der Port %d ist belegt. Läuft schon ein Spiel als Host?" % port
	_peer.peer_disconnected.connect(_lost)
	_peer.peer_connected.connect(_patience)
	mode = Mode.HOST
	names = [_tidy(player_name)]
	_slots = [1]
	me = 0
	lobby_changed.emit()
	return ""


func join(player_name: String, to: String) -> String:
	close()
	address = to.strip_edges()
	var ip := address
	var port := PORT
	if ip.count(":") == 1:
		port = int(ip.get_slice(":", 1))
		ip = ip.get_slice(":", 0)
	if ip == "" or port <= 0 or port > 65535: return "Bitte die Adresse des Hosts eintragen"
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_client(ip, port) != OK:
		_peer = null
		return "Diese Adresse funktioniert nicht: %s" % address
	_peer.peer_connected.connect(_patience)
	mode = Mode.CLIENT
	_name = _tidy(player_name)
	_connecting = CONNECT_S
	return ""


func close() -> void:
	if _peer:
		# Damit die anderen es gleich merken und nicht erst nach der Wartezeit
		if mode == Mode.HOST: for p in _slots: if p > 1: _peer.get_peer(p).peer_disconnect_now()
		if mode == Mode.CLIENT and _connecting <= 0.0 and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED: _peer.get_peer(1).peer_disconnect_now()
		_peer.close()
	_peer = null
	mode = Mode.OFF
	in_game = false
	me = 0
	names.clear()
	_slots.clear()
	_queue.clear()
	_pending.clear()
	_sim = null


func _fail(why: String) -> void:
	close()
	closed.emit(why)


## Kurze Aussetzer (Fenster verschieben, Laden) sind erlaubt, nach 15 s gilt der Platz als frei.
func _patience(id: int) -> void:
	_peer.get_peer(id).set_timeout(32, 8000, 15000)
	if mode == Mode.CLIENT:
		_connecting = 0.0
		_put(1, ["hallo", version(), _name])


static func version() -> String:
	return ProjectSettings.get_setting("application/config/version")


static func _tidy(n: String) -> String:
	n = n.strip_edges().replace("\n", " ").left(16)
	return n if n != "" else "Spieler"


func ping_ms() -> int:
	if mode != Mode.CLIENT or _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: return 0
	return int(_peer.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))


func _put(to: int, msg: Array) -> void:
	# Wer gerade die Verbindung trennt, bekommt nichts mehr.
	if _peer.get_peer(to).get_state() != ENetPacketPeer.STATE_CONNECTED: return
	_peer.set_target_peer(to)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_peer.put_packet(var_to_bytes(msg))


func _put_all(msg: Array) -> void:
	for p in _slots: if p > 1: _put(p, msg)


## Einmal je Bild aufrufen, auch im Menue.
func poll(delta: float) -> void:
	if _peer == null: return
	_peer.poll()
	while _peer != null and _peer.get_available_packet_count() > 0:
		var from := _peer.get_packet_peer()
		var raw := _peer.get_packet()
		if mode == Mode.HOST and raw.size() > 4096: continue
		var msg: Variant = bytes_to_var(raw)
		if not msg is Array or msg.is_empty() or not msg[0] is String: continue
		if mode == Mode.HOST: _from_player(from, msg)
		else: _from_host(msg)
	if _peer == null: return
	if _connecting > 0.0:
		_connecting -= delta
		if _connecting <= 0.0: _fail("Keine Antwort von %s. Stimmt die Adresse, und ist beim Host der Port %d (UDP) offen?" % [address, PORT])
	elif mode == Mode.CLIENT and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_fail("Die Verbindung zum Host ist weg.")


# --- Host --------------------------------------------------------------------

func _from_player(id: int, msg: Array) -> void:
	if msg[0] == "hallo":
		if msg.size() == 3 and msg[1] is String and msg[2] is String and not id in _slots: _welcome(id, msg[1], _tidy(msg[2]))
		return
	var slot := _slots.find(id)
	if slot < 0 or not in_game: return
	match msg[0]:
		"cmd":
			if msg.size() != 2 or _pending.size() > 2000: return
			var c := clean(msg[1], slot)
			if not c.is_empty(): _pending.append(c)
		"pruef":
			if msg.size() != 3 or not msg[1] is int or not msg[2] is int: return
			_acked[slot] = clampi(msg[1], _acked[slot], _step)
			if _sums.has(msg[1]): checks += 1
			# Meldungen von vor dem letzten Stand zaehlen nicht mehr.
			if msg[1] > _sent_state[slot] and _sums.has(msg[1]) and _sums[msg[1]] != msg[2]:
				resyncs += 1
				_send_state(slot)


## Nur bekannte Befehle mit richtigen Feldern, und immer im Namen des Absenders.
static func clean(c: Variant, slot: int) -> Dictionary:
	if not c is Dictionary or not c.get("type") is String or not ALLOWED.has(c.type): return {}
	var out := {"type": c.type, "player": slot}
	for f: String in ALLOWED[c.type]:
		var v: Variant = c.get(f)
		if typeof(v) != ALLOWED[c.type][f]: return {}
		if v is Vector2 and not v.is_finite() or v is float and (not is_finite(v) or v < 0.0): return {}
		if v is Vector2: v = v.clamp(Vector2(-50, -50), Vector2(300, 150))
		if v is Vector2i and not Rect2i(0, 0, MazeGrid.LANE_LEN, MazeGrid.LANE_WIDTH).has_point(v): return {}
		if v is String: v = v.left(60)
		out[f] = v
	if out.type in ["bauen", "vormerken"] and c.get("dir") is int: out.dir = clampi(c.dir, -1, 3)     # darf fehlen
	if out.type == "einheiten_upgrade" and c.get("an") is bool: out.an = c.an
	if out.type == "bauen" and c.get("warten") is bool: out.warten = c.warten
	if out.type == "held_angriff" and (out.ziel < 0 or out.ziel >= EnemyBase.STRONG[-1] + 1): return {}
	return out


func _refuse(id: int, why: String) -> void:
	_put(id, ["nein", why])
	_peer.get_peer(id).peer_disconnect_later()


func _welcome(id: int, v: String, n: String) -> void:
	if v != version(): return _refuse(id, "Ihr habt verschiedene Versionen: Der Host spielt %s, du %s." % [version(), v])
	if not in_game:
		if names.size() >= MAX: return _refuse(id, "Das Spiel ist schon voll (6 Spieler).")
		names.append(_unique(n))
		_slots.append(id)
		_tell_lobby()
		return
	# Mitten in der Runde nur auf einen frei gewordenen Platz, am liebsten den eigenen.
	var slot := -1
	for s in _slots.size():
		if _slots[s] == 0 and (slot < 0 or names[s] == n): slot = s
	if slot < 0: return _refuse(id, "%s ist noch verbunden. Versuch es in ein paar Sekunden noch einmal." % n if n in names else "Die Runde läuft schon, und kein Platz ist frei.")
	_slots[slot] = id
	if names[slot] != n: names[slot] = _unique(n)
	_pending.append({"type": "zurueck", "player": slot})
	_send_state(slot)
	_tell_lobby()


func _unique(n: String) -> String:
	var out := n
	var i := 2
	while out in names:
		out = "%s %d" % [n, i]
		i += 1
	return out


func set_grade(to: String) -> void:
	if grade == to and mode != Mode.HOST: return
	grade = to
	if mode == Mode.HOST and not in_game: _tell_lobby()


func _tell_lobby() -> void:
	for s in _slots.size(): if _slots[s] > 1: _put(_slots[s], ["lobby", names, s, grade])
	lobby_changed.emit()


func _lost(id: int) -> void:
	var slot := _slots.find(id)
	if slot < 0: return
	if in_game:
		_slots[slot] = 0
		_pending.append({"type": "verlassen", "player": slot})
	else:
		_slots.remove_at(slot)
		names.remove_at(slot)
	_tell_lobby()


## Neue Runde mit allen, die gerade da sind.
func start(cfg: Dictionary) -> void:
	for s in range(_slots.size() - 1, -1, -1):
		if _slots[s] == 0:
			_slots.remove_at(s)
			names.remove_at(s)
	cfg.spiel.spieler = names.size()
	var seed_value := (randi() << 16) ^ Time.get_ticks_usec() | 1
	in_game = true
	_reset()
	for l: Array[int] in [_acked, _sent_state]:
		l.resize(names.size())
		l.fill(0)
	_sums.clear()
	for s in _slots.size(): if _slots[s] > 1: _put(_slots[s], ["start", cfg, seed_value, names, s])
	fresh = true
	_sim = Sim.new(cfg, seed_value, names.size())
	started.emit(_sim)


func _reset() -> void:
	_step = 0
	_acc = 0.0
	alpha = 0.0
	_pending.clear()
	_queue.clear()


func _send_state(slot: int) -> void:
	_sent_state[slot] = _step
	_acked[slot] = _step
	_put(_slots[slot], ["stand", _step, Abbild.save(_sim), names, slot])


## Auf wen der Host gerade wartet, "" = auf niemanden
func waiting_for() -> String:
	if mode != Mode.HOST or not in_game: return ""
	for s in _slots.size(): if _slots[s] > 1 and _step - _acked[s] > WAIT_LAG: return names[s]
	return ""


# --- Mitspieler --------------------------------------------------------------

func _from_host(msg: Array) -> void:
	match msg[0]:
		"nein": _fail(msg[1])
		"lobby":
			names.assign(msg[1])
			me = msg[2]
			grade = msg[3]
			lobby_changed.emit()
		"start":
			names.assign(msg[3])
			me = msg[4]
			in_game = true
			_reset()
			fresh = true
			_sim = Sim.new(msg[1], msg[2], names.size())
			started.emit(_sim)
		"stand":
			names.assign(msg[3])
			me = msg[4]
			fresh = not in_game
			in_game = true
			_reset()
			_step = msg[1]
			resyncs += 1
			_sim = Abbild.restore(msg[2])
			started.emit(_sim)
		"takte":
			if in_game: _queue.append_array(msg[1])


# --- Spielablauf -------------------------------------------------------------

func send(c: Dictionary) -> void:
	c.player = me
	if mode == Mode.HOST: _pending.append(c)
	elif _peer: _put(1, ["cmd", c])


## Rechnet die faelligen Schritte. delta ist die vergangene Zeit mal Spieltempo.
## Liefert, wie viele Schritte gelaufen sind.
func advance(delta: float) -> int:
	if not in_game: return 0
	return _advance_host(delta) if mode == Mode.HOST else _advance_client(delta)


func _advance_host(delta: float) -> int:
	var out := []
	if not _sim.running():
		# Die Zeit steht, Befehle gelten trotzdem sofort.
		if not _pending.is_empty(): out.append(_host_step())
	elif waiting_for() == "":
		_acc = minf(_acc + delta, Sim.DT * 10)
		while _acc >= Sim.DT and _sim.running():
			_acc -= Sim.DT
			out.append(_host_step())
	if not out.is_empty(): _put_all(["takte", out])
	alpha = clampf(_acc / Sim.DT, 0.0, 1.0)
	return out.size()


func _host_step() -> Array:
	var cmds := _pending.duplicate()
	_pending.clear()
	_sim.step(cmds)
	_step += 1
	if _step % CHECK == 0:
		_sums[_step] = Abbild.checksum(_sim)
		_sums.erase(_step - CHECK * 100)
	return cmds


func _advance_client(delta: float) -> int:
	# Mit etwas Vorrat laufen, bei Rueckstand schneller aufholen.
	_acc += delta * (1.0 + 0.1 * clampf(_queue.size() - BUFFER, -2, 40))
	var n := 0
	var t0 := Time.get_ticks_msec()
	while not _queue.is_empty() and Time.get_ticks_msec() - t0 < 30:
		if _sim.running():
			if _acc < Sim.DT: break
			_acc -= Sim.DT
		_sim.step(_queue.pop_front())
		_step += 1
		n += 1
		if _step % CHECK == 0: _put(1, ["pruef", _step, Abbild.checksum(_sim)])
	_acc = minf(_acc, Sim.DT)
	alpha = clampf(_acc / Sim.DT, 0.0, 1.0)
	return n


# --- Adressen ----------------------------------------------------------------

## Adressen im eigenen Netz, zum Weitergeben an Mitspieler im selben Haushalt
static func local_addresses() -> Array[String]:
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32): out.append(a)
	return out
