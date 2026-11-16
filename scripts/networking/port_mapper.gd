class_name PortMapper
extends Node
## Asks the home router (UPnP) to forward the game port so friends outside the LAN can join
## without a VPN. UPnP discovery blocks, so it runs on a worker thread. Many routers (and
## every carrier-grade-NAT connection) refuse; the caller then falls back to the VPN / manual
## port-forward instructions.

signal finished(ok: bool, external_ip: String, message: String)

var _thread: Thread
var _upnp: UPNP
var _port := 0
var _stopping := false
var _mapped := false


func map_port(port: int) -> void:
	if _thread != null:
		return
	_port = port
	_stopping = false
	_mapped = false
	_thread = Thread.new()
	_thread.start(_work)


## Pure: the message shown to the player for each UPNP result code.
static func describe(result: int) -> String:
	match result:
		UPNP.UPNP_RESULT_SUCCESS: return "Router forwarded the port automatically."
		UPNP.UPNP_RESULT_NO_GATEWAY, UPNP.UPNP_RESULT_NO_DEVICES: return "No UPnP router found."
		UPNP.UPNP_RESULT_NOT_AUTHORIZED: return "The router refused the port mapping."
		UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING: return "The port is already mapped to another device."
		_: return "UPnP failed (code %d)." % result


func _work() -> void:
	var upnp := UPNP.new()
	var res := upnp.discover(1500)
	var ok := false
	var ip := ""
	var msg := describe(res)
	if res == UPNP.UPNP_RESULT_SUCCESS and upnp.get_gateway() and upnp.get_gateway().is_valid_gateway():
		res = upnp.add_port_mapping(_port, _port, "MafiaX", "UDP")
		msg = describe(res)
		if res == UPNP.UPNP_RESULT_SUCCESS:
			ok = true
			_mapped = true
			ip = upnp.query_external_address()
	_upnp = upnp
	_done.call_deferred(ok, ip, msg)


func _done(ok: bool, ip: String, msg: String) -> void:
	_join_worker()
	if not _stopping:
		finished.emit(ok, ip, msg)


func _join_worker() -> void:
	if _thread != null:
		if _thread.is_started():
			_thread.wait_to_finish()
		_thread = null


## Removes the mapping again (call when the host closes the room).
func unmap() -> void:
	_stopping = true
	_join_worker()
	if _mapped and _upnp and _port != 0:
		_upnp.delete_port_mapping(_port, "UDP")
	_mapped = false
	_upnp = null


func _exit_tree() -> void:
	unmap()
