extends SceneTree
## Russian agreement and the boundary between user-facing text and save data.
const Count=preload("res://valley/counts.gd")
const Duel=preload("res://valley/duel.gd")
var checks:=0
var errors:=0

func expect(ok: bool,detail: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(detail)

func _initialize() -> void:
	endings()
	expect(Count.percent(.999999)==99 and Count.percent(1.)==100,"Show a one-head shortage below full coverage")
	expect(Count.percent(5./9.)==56 and Count.percent(0.)==0,"Consistent rounding for both herds")
	print("Language: %d checks, %d failed"%[checks,errors])
	quit(1 if errors else 0)

func endings() -> void:
	const FIRST:=[2,0,1,1,1,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2]
	for i in 2000:
		var expected: int=FIRST[i%100] if i%100<20 else FIRST[i%10]
		expect(Count.index(i)==expected and Count.index(-i)==expected,"Case for "+str(i))
	for sample in [[Count.PEOPLE,0,"0 жителей"],[Count.PEOPLE,101,"101 житель"],
			[Count.PEOPLE,111,"111 жителей"],[Count.PEOPLE,212,"212 жителей"],
			[Count.PEOPLE,1022,"1022 жителя"],[Count.TROOPS,1,"1 боец"],
			[Count.TROOPS,22,"22 бойца"],[Count.TROOPS,114,"114 бойцов"],
			[Count.TROOPS_OBJECT,21,"21 бойца"],[Count.TROOPS_OBJECT,22,"22 бойца"],
			[Count.TROOPS_OBJECT,7,"7 бойцов"],[Count.HERD,21,"21 голова"],
			[Count.HERD,24,"24 головы"],[Count.HERD_OBJECT,21,"21 голову"],
			[Count.HERD_OBJECT,22,"22 головы"],[Count.HERD,-111,"-111 голов"],
			[Count.WARRIORS,301,"301 воин"],[Count.WARRIORS,303,"303 воина"],
			[Count.SEASONS,2,"2 сезона"],[Count.SEASONS,11,"11 сезонов"]]:
		expect(Count.say(sample[1],sample[0])==sample[2],sample[2])
	expect(Count.say(3021,Count.HERD,"3 021")=="3 021 голова","Grouped numbers")
	expect(Count.say(-114,Count.HERD,"−114")=="−114 голов","Negative balance")
	expect(Count.say(24,Count.HERD,"+24")=="+24 головы","Sign of seasonal forecast")
	for sample in [[1,"1 бойца"],[2,"2 бойцов"],[3,"3 бойцов"],[4,"4 бойцов"],
			[13,"13 бойцов"],[21,"21 бойца"],[22,"22 бойца"],[104,"104 бойца"]]:
		expect(Count.recalled(sample[0])==sample[1],"Recall "+sample[1])
	var rider:={"ready":122}
	expect(Duel.health(rider,120)=="Ранен   ·   ещё 2 сезона","Two seasons")
	expect(Duel.health(rider,121)=="Ранен   ·   ещё 1 сезон","One season")
	expect(Duel.health(rider,122)=="","Back in service")
