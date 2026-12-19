extends OmniLight3D

## The socket controls whether the lamp exists. The sun controls how much
## light reaches its surroundings. Never turn off navigation lights inside.
var strength:float
var sheltered:bool

static func install(socket:Node3D,district:Node3D,zone:String,quality:String,id:String,where:Vector3,tint:Color,energy:float) -> void:
	var light:OmniLight3D
	if socket!=null:
		var flame:=new()
		flame.fit(zone,energy)
		light=flame
	else:
		light=OmniLight3D.new()
		var hearth:=id=="ForgeLight"
		var shop:=id.ends_with("_ShopGlow")
		var wide:=quality=="quality" or zone=="record_hall" or id in ["UndercroftNavigationFill","UndercroftHalvernFill"]
		light.light_energy=energy*(.51 if hearth else .73 if shop else 1.)
		light.omni_range=4.35 if hearth or shop else (14. if wide else 8.)
		light.light_specular=.26 if hearth else .62
	light.name=id
	light.position=where
	light.light_color=tint
	light.shadow_enabled=false
	if socket!=null:socket.add_child(light)
	else:district.add_child(light,true)

func fit(zone:String,energy:float) -> void:
	strength=energy
	sheltered=zone in ["record_hall","undercroft"]
	omni_range=5.6 if sheltered else 5.15
	light_specular=.25
	warmth(0.)

func warmth(night:float) -> void:
	light_energy=strength*(.64 if sheltered else lerpf(.105,.877,night))
