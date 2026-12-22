extends "res://valley/model_kit.gd"
## Original riding and foot miniatures. +X is the direction of travel.
const BOOT:=Color("3c2520")
const GOLD:=Color("f2bf64")
const SKIN:=Color("ce8859")
const COAT:=Color("006f72")
const RUST:=Color("b44624")

func person(mounted: bool,foe: bool) -> void:
	var coat:=RUST if foe else COAT
	var hip:=Vector3(.02,1.34 if mounted else .71,0)
	turn(hip-Vector3.UP*.155,.46,.31,.189,coat)
	turn(hip+Vector3.UP*.207,.072,.226,.23,GOLD)
	turn(hip+Vector3.UP*.266,.33,.203,.244,coat)
	turn(hip+Vector3.UP*.57,.072,.256,.19,BOOT)
	oval(hip+Vector3(.027,.765,0),Vector3(.177,.215,.176),SKIN)
	oval(hip+Vector3(.08,.689,0),Vector3(.162,.137,.161),BOOT)
	turn(hip+Vector3.UP*.855,.11,.233,.234,BOOT)
	turn(hip+Vector3.UP*.957,.189,.194,.019,coat)
	oval(hip+Vector3.UP*1.149,Vector3.ONE*.043,GOLD)
	for s: int in [-1,1]:
		var arm:=hip+Vector3(.034,.50,s*.204)
		var hand:=hip+Vector3(.34,.259,s*.163)
		beam(arm,hand,.148,coat)
		oval(hand,Vector3.ONE*.086,SKIN,8,5)
		var knee:=hip+Vector3(.201 if mounted else .026,-.296,s*(.354 if mounted else .13))
		var leg:=hip+Vector3(.046,-.635,knee.z)
		beam(hip+Vector3(0,0,s*.16),knee,.155,coat)
		beam(knee,leg,.136,BOOT)
		box(leg,Vector3(.255,.139,.161),BOOT)

func figure(mounted: bool,foe: bool,variant: int) -> ArrayMesh:
	person(mounted,foe)
	if mounted: horse(variant,COAT)
	return mesh()

func horse(variant: int,cloth: Color) -> void:
	var hide_color: Color=[Color("934622"),Color("6b3926"),Color("cda86e")][variant%3]
	oval(Vector3(0,1.02,0),Vector3(.814,.385,.315),hide_color,16,9)
	for s: int in [-1,1]:
		oval(Vector3(.531*s,.963,0),Vector3(.304,.37,.335),hide_color)
		var cover:=Vector3(-.131,1.102,.274*s)
		box(cover,Vector3(.799,.543,.134),cloth.darkened(.24))
		box(cover-Vector3.UP*.217,Vector3(.813,.048,.145),GOLD)
		beam(Vector3(.341,1.604,.176*s),Vector3(1.205,1.57,.136*s),.029,BOOT)
		oval(Vector3(.927,1.951,.104*s),Vector3(.072,.164,.038),hide_color,8,5,.21)
		oval(Vector3(1.083,1.807,.159*s),Vector3.ONE*.034,BOOT,7,5)
	oval(Vector3(.72,1.422,0),Vector3(.244,.544,.245),hide_color,12,8,-.485)
	oval(Vector3(.61,1.594,0),Vector3(.169,.47,.138),BOOT,10,7,-.67)
	oval(Vector3(1.105,1.694,0),Vector3(.343,.209,.182),hide_color,12,7,-.55)
	oval(Vector3(1.323,1.529,0),Vector3(.129,.115,.137),BOOT)
	oval(Vector3(-.883,.813,0),Vector3(.135,.485,.103),BOOT,10,7,-.41)
