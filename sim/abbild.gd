class_name Abbild
extends RefCounted
## Packt den ganzen Spielstand in ein Dictionary und stellt ihn wieder her. Damit steigen
## Spieler wieder ein, und ein PC, der abweicht, bekommt den Stand des Hosts.

# Aus der Konfiguration ableitbar, reine Optik oder nur ein Zwischenspeicher
const SKIP := ["cfg", "types", "type_keys", "sources", "stream", "boss_type", "special", "commands", "astar", "wege", "_range_cells",
	"shots", "own_shots", "chains", "fx", "shocks", "gains", "dealt", "hits", "hero_shots", "booms", "blasts", "all_hits", "show_hits"]


static func save(sim: Sim) -> PackedByteArray:
	return var_to_bytes({"cfg": sim.cfg, "spieler": sim.heroes.list.size(), "stand": _pack(sim)}).compress(FileAccess.COMPRESSION_DEFLATE)


static func restore(data: PackedByteArray) -> Sim:
	var d: Dictionary = bytes_to_var(data.decompress_dynamic(64 << 20, FileAccess.COMPRESSION_DEFLATE))
	var sim := Sim.new(d.cfg, 1, d.spieler)
	_unpack(sim, d.stand)
	for i in range(1, sim.base.list.size()): sim.heroes.astar.fill_solid_region(sim.base.list[i].rect, sim.base.list[i].stands())
	sim.heroes.astar.fill_solid_region(sim.base.list[0].rect, sim.base.list[0].stands())
	return sim


static func _fields(o: Object) -> Array[String]:
	var out: Array[String] = []
	for p in o.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not p.name in SKIP: out.append(p.name)
	return out


static func _pack(o: Object) -> Dictionary:
	if o is RandomNumberGenerator: return {"seed": o.seed, "state": o.state}
	var out := {}
	for f in _fields(o):
		var v: Variant = o.get(f)
		if v is Object: out[f] = _pack(v)
		elif v is Array and not v.is_empty() and v[0] is Object: out[f] = v.map(_pack)
		else: out[f] = v
	return out


static func _unpack(o: Object, d: Dictionary) -> void:
	if o is RandomNumberGenerator:
		o.seed = d.seed
		o.state = d.state
		return
	for f in _fields(o):
		var v: Variant = o.get(f)
		if v is Object: _unpack(v, d[f])
		elif v is Array and not v.is_empty() and v[0] is Object:
			for i in v.size(): _unpack(v[i], d[f][i])
		elif v is Array: v.assign(d[f])
		else: o.set(f, d[f])


## Kurze Pruefsumme. Weicht sie ab, sind zwei PCs auseinandergelaufen.
static func checksum(sim: Sim) -> int:
	var all := [sim.ticks, sim.rng.state, sim.count, sim.e_cx, sim.e_cy, sim.e_hp, sim.units.x, sim.units.y, sim.units.hp, sim.units.truppe.bombs.size(), sim.units.truppe.wells.size(), sim.units.truppe.fields.size(), sim.speeds, sim.e_chill_end, sim.parts.size(), sim.act, sim.stage, sim.producing, sim.waiting, sim.focus, sim.e_jump, sim.minis.coming, sim.opening, sim.sweeping, sim.base.list[0].state, sim.base.list[EnemyBase.SECOND].state, sim.base.shells.size(), sim.fight.wait, sim.fight.windup, sim.e_stop, sim.e_burn_end, sim.tuerme.shells.size(), sim.tuerme.fields.size(), sim.minis.wave, sim.minis.state.size(), sim.minis.dark.size(), sim.minis.clouds.size(), sim.e_under, sim.queue.marks, sim.anchored, sim.leaks, sim.maze_waves, sim.minis.called, sim.selecting, sim.e_weak_end, sim.heroes.kunst.balls.size(), sim.heroes.kunst.nukes.size(), sim.heroes.kunst.waves.size(), sim.heroes.kunst.domes.size(), sim.heroes.kunst.barriers.size(), sim.heroes.kunst.drops.size(), sim.heroes.kunst.fires.size(), sim.heroes.kunst.storms.size()]
	for h in sim.heroes.list: all.append_array([h.pos, h.hp, h.xp, h.level, h.port, h.dock, h.state, h.ult, h.cd_ult, h.art, h.wahl, h.fest, h.bombs, h.mag, h.hop, h.blade, h.drone, h.buff, h.absorb])
	for a in sim.eco.list: all.append_array([a.gold, a.debt, a.bought, a.kerne, a.levels, a.synergien, a.held, a.vote, a.stock, a.stock_wait, a.orders])
	return hash(all)
