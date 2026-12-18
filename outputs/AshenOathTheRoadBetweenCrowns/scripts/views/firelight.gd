extends OmniLight3D

## The socket controls whether the lamp exists. The sun controls how much
## light reaches its surroundings. Never turn off navigation lights inside.
var strength:float
var sheltered:bool

func fit(zone:String,energy:float) -> void:
	strength=energy
	sheltered=zone in ["record_hall","undercroft"]
	omni_range=5.6 if sheltered else 5.15
	light_specular=.25
	warmth(0.)

func warmth(night:float) -> void:
	light_energy=strength*(.64 if sheltered else lerpf(.105,.877,night))
