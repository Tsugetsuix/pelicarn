extends Node
## Test helper for tests/net_test.gd: lets the test processes tell each other
## "I got this far" (with a little data). Lives at /root/NetTestSync in every
## process so its RPCs find each other.

## name -> Array of [sender peer id, data]
var flags: Dictionary = {}


@rpc("any_peer", "call_remote", "reliable")
func flag(flag_name: String, data: Variant) -> void:
	if not flags.has(flag_name):
		flags[flag_name] = []
	(flags[flag_name] as Array).append([multiplayer.get_remote_sender_id(), data])


## Tells every other process.
func send(flag_name: String, data: Variant = null) -> void:
	flag.rpc(flag_name, data)


func count(flag_name: String) -> int:
	return (flags.get(flag_name, []) as Array).size()


## [sender, data] pairs received for this flag.
func received(flag_name: String) -> Array:
	return flags.get(flag_name, [])
