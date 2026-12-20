extends RefCounted

# Resolving a live owner must not import the construction API. Its
# bindings lead back to the story scripts that ask for the owner.
const BoundHost = preload("res://scripts/core/session_node.gd")

static func resolve(host: Node) -> Node:
	if host is BoundHost:
		return host.session_root()
	return host
