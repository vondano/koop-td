class_name Router
extends RefCounted
## Bittet den Router per UPnP, den Port zum Host weiterzuleiten. Laeuft in einem eigenen
## Thread, weil die Suche einige Sekunden dauern kann.

signal done(address: String)        # Internetadresse, "" = hat nicht geklappt

var _thread: Thread
var _upnp: UPNP
var _port := 0


func open(port: int) -> void:
	if _thread: return
	_port = port
	_thread = Thread.new()
	_thread.start(_work)


func _work() -> void:
	var u := UPNP.new()
	var out := ""
	if u.discover(2500) == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
		if u.add_port_mapping(_port, _port, "KoopTD", "UDP") == UPNP.UPNP_RESULT_SUCCESS:
			_upnp = u
			out = u.query_external_address()
	done.emit.call_deferred(out)


## Bei manchen Anschluessen teilen sich viele Kunden eine Adresse, dann hilft auch die Freigabe nicht.
static func reachable(ip: String) -> bool:
	if ip == "" or ip.begins_with("10.") or ip.begins_with("192.168."): return false
	var b := int(ip.get_slice(".", 1))
	return not (ip.begins_with("100.") and b in range(64, 128) or ip.begins_with("172.") and b in range(16, 32))


func close() -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	if _upnp: _upnp.delete_port_mapping(_port, "UDP")
	_upnp = null
