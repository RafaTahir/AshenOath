extends Node3D

# A plain session owns itself. Construction hosts override this to point
# back to the same session, even while a destination is off the tree.
func session_root() -> Node:
	return self
