extends SceneTree
## CPU cost of complete season simulation. Excludes graphics, IO and new game.
const March=preload("res://valley/march.gd")
var m:=March.new()

func _initialize() -> void:
	var field:=March.Surface.new()
	if not field.load_fields():
		quit(1)
		return
	m.start(field.navigation,field.trail)
	var elapsed: Array[int]=[]
	var checksums: Array=[]
	for run in range(-1,6):
		m.campaign(4127)
		m.rivals.start(March.Neighbours.TRADER,March.Neighbours.ENVOY)
		m.accords.act(m,"trade")
		for season in 16:
			var before:=Time.get_ticks_usec()
			m.end_season()
			var cost:=Time.get_ticks_usec()-before
			if run>=0: elapsed.append(cost)
			if m.ending or m.season!=season+1 or m.realm.defeated:
				quit(1)
				return
		checksums.append(hash([m.realm.population,m.realm.livestock,m.realm.gold,m.forces,m.logbook]))
		if checksums[-1]!=checksums[0]:
			quit(1)
			return
	elapsed.sort()
	var data:={"samples":elapsed.size(),"unit":"us","min":elapsed.front(),"median":elapsed[elapsed.size()>>1],
		"p95":elapsed[ceili(elapsed.size()*.95)-1],"max":elapsed.back(),"outcome":checksums[0]}
	print("Turns ",JSON.stringify(data))
	quit()
