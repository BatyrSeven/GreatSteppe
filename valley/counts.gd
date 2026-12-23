extends RefCounted
## Russian noun endings for whole numbers. Keep the underlying counts numeric
## so the same messages can be constructed from a save in another locale.
const PEOPLE:=["житель","жителя","жителей"]
const HERD:=["голова","головы","голов"]
const HERD_OBJECT:=["голову","головы","голов"]
const TROOPS:=["боец","бойца","бойцов"]
const TROOPS_OBJECT:=["бойца","бойца","бойцов"]
const WARRIORS:=["воин","воина","воинов"]
const SEASONS:=["сезон","сезона","сезонов"]

# Near the limit the rounded number must still agree with the warning tint.
static func percent(fraction: float) -> int:
	return mini(99,roundi(fraction*100.)) if fraction<1. else 100

static func index(n: int) -> int:
	var pair:=absi(n%100)
	if pair>=11 and pair<=14: return 2
	var last:=pair%10
	if last==1: return 0
	return 1 if last in [2,3,4] else 2

static func say(n: int,forms: Array,display: String="") -> String:
	return (display if display else str(n))+" "+forms[index(n)]

## Animate accusative. "Отозвал двух бойцов", but "отозвал двадцать два бойца".
## https://gramota.ru/spravka/vopros/295320
static func recalled(n: int) -> String:
	return str(n)+" бойцов" if n in [2,3,4] else say(n,TROOPS_OBJECT)
