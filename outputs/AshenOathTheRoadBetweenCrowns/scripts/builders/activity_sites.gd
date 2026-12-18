extends RefCounted

## A recovery anchor is a landing place for a capsule. It cannot double as
## the fallback for scenery, or a restored game can strand the player on a
## vendor's counter. Use surveyed, dry sites on the correct bank. The area
## owns its stock, fixtures, collision and prompt as one placement.
const FIXED := {
	"greyfen": {
		"stock:mira_apothecary":Vector3(-3.61,0.,.61),
		"stock:nessa_kitchen":Vector3(-2.41,0.,9.53),
		"kitchen":Vector3(-3.09,0.,8.15),
		"stock:tor_forge":Vector3(9.3,0.,-2.6),
		"work:everyday_rook_outing":Vector3(-4.64,0.,10.07),
		"meet":Vector3(-5.34,0.,14.52),
		"stone":Vector3(-3.04,0.,10.55),
		"trail:0":Vector3(-3.64,0.,11.9),
		"trail:1":Vector3(-3.69,0.,10.04),
		"trail:2":Vector3(-3.68,0.,8.19),
		"lr_gathering":Vector3(-4.62,0.,10.93),
		"aftermath_work":Vector3(9.2,0.,-.96),
	},
	"wychwood":{"work:everyday_mira_outing":Vector3(-4.56,0.,8.73)},
	"ruins":{"meet":Vector3(1.2,0.,5.42)},
	"vargan_approach":{"stone":Vector3(-3.,0.,11.63)}
}

static func anchor(zone:String,id:String,validated:Vector3) -> Vector3:
	var places:Dictionary=FIXED.get(zone,{})
	return places.get(id,validated)
