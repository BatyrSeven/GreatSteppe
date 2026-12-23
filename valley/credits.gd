extends RefCounted
## Credits double as a listening room. All playback goes through the same
## score player and mix settings as the campaign.
const SONGS:={
	&"shu":"Над Шу",
	&"grassland":"Первая трава",
	&"spice":"Торги у переправы",
	&"willows":"Тень ивы",
	&"winter_star":"Зимняя звезда",
	&"high_summer":"Летний выпас",
	&"watch":"Сигнальные огни"}
var buttons: Dictionary={}
var header: Label
var track_time: Label
var position: ColorRect
var previous:=&""

static func duration(seconds: float) -> String:
	return "%d:%02d"%[floori(seconds/60.),floori(seconds)%60]

func open(menu: Control) -> void:
	var game: Node=menu.game
	var score: Node=game.soundscape.score
	menu.frame(1050,700,"ОБ ИГРЕ     /     "+ProjectSettings.get_setting("application/config/version",""),"Великая степь")
	var p: Panel=menu.panel
	var text: Label=game.label(p,"Весной 1465 года к берегам Шу приходят новые семьи. За перевалом ждут купцы, на равнине ищут пастбища соседние роды. Какой станет степь, решит ваш поход.",32,114,464,137,20,game.MILK,game.serif)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	game.label(p,"Авторская историческая стратегия",32,260,475,29,18,game.GOLD,game.strong)
	text=game.label(p,"География и события переосмыслены для игры. Код, тексты, графика, движения и звук созданы с участием OpenAI Codex. Иллюстрации и портреты созданы с помощью генератора изображений OpenAI.",32,292,467,133,17,game.TEXT)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	game.label(p,"Звук и инструменты",32,432,467,30,18,game.GOLD,game.strong)
	game.label(p,"BigSoundBank  ·  Joseph Sardin",32,473,472,27,17,game.TEXT)
	game.label(p,"VSCO 2 CE, VCSL  ·  Sam Gossner, Simon Dalzell",32,502,480,27,17,game.TEXT)
	game.label(p,"Исходные записи  ·  CC0 1.0",32,533,467,26,16,game.MUTED)
	game.label(p,"PT Serif и PT Sans  ·  ParaType  ·  OFL 1.1",32,570,467,26,16,game.TEXT)
	game.stripe(p,524,121,1,467,game.LINE)
	game.label(p,"Музыка Великой степи",554,113,464,38,24,game.GOLD,game.bold)
	buttons.clear()
	var i:=0
	for k: StringName in SONGS:
		var b: Button=game.button(p,"",552,165+54*i,464,47,score.listen.bind(k),"","flat","Слушать «"+SONGS[k]+"»")
		b.name=String(k)
		b.accessibility_name=b.tooltip_text
		game.label(b,"%02d"%(i+1),14,0,33,47,16,game.GOLD,game.strong)
		game.label(b,SONGS[k],58,0,321,47,18,game.TEXT,game.strong)
		game.label(b,duration(score.ALBUM[k].get_length()),377,0,68,47,16,game.MUTED,null,HORIZONTAL_ALIGNMENT_RIGHT)
		buttons[k]=b
		i+=1
	game.stripe(p,554,559,458,3,game.DIM)
	position=game.stripe(p,554,559,0,3,game.GOLD)
	header=game.label(p,"",554,568,389,33,16,game.GOLD,game.strong)
	track_time=game.label(p,"",940,568,72,33,16,game.MUTED,null,HORIZONTAL_ALIGNMENT_RIGHT)
	game.ornament(p,24,614,1002)
	game.label(p,"Godot Engine    /    Blender",31,625,703,26,16,game.MILK,game.strong)
	game.label(p,"Авторы и лицензии в папке игры    ·    CREDITS.txt    ·    Godot-licenses.txt",31,651,713,26,15,game.MUTED)
	game.button(p,"Назад",807,632,210,46,menu.back,"","active","Esc").grab_focus()
	previous=&"init"
	tick(game)

func tick(game: Node) -> void:
	var score: Node=game.soundscape.score
	var cue: StringName=score.request if score.request else score.current
	if cue!=previous:
		previous=cue
		for k: StringName in buttons: game.mark(buttons[k],k==cue)
	var muted: bool=game.preferences.data.Mix==0 or game.preferences.data.Music==0
	var active: bool=cue and score.player.playing and not score.request
	var seconds: float=score.player.get_playback_position() if active else .0
	var length: float=score.ALBUM[cue].get_length() if cue else 1.
	header.text="Выберите мелодию" if not cue else ("Переход   ·   " if score.request else "Звучит   ·   ")+SONGS[cue]
	if muted: header.text="Музыка отключена в настройках"
	track_time.text=duration(seconds) if active else ""
	position.size.x=clampf(seconds/length,.0,1.)*458.
