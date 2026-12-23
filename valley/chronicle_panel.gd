extends RefCounted
## Browsing a visitor, earlier decisions and the journal never consumes a turn.
const March=preload("res://valley/march.gd")
const Art=preload("res://valley/paintings.gd")
const Stories=March.Petitions
const Markets=March.Frontier.Markets
const W:=1040
const H:=700
const LEFT:=354
const COL:=658
var host: Control
var game: Node
var sim: March
var panel: Panel
const Legacy=preload("res://valley/legacy_panel.gd")
var legacy: Legacy
var accolade:=0
var page:=0
var selected:=-1
var scroll: ScrollContainer
var offset:=0

## Translate in the view. Historical choices remain their stable id and site.
static func phrase(id: String,part: String,site: int) -> String:
	var key:=id+"."+part
	var line:=String(TranslationServer.translate(Stories.ru[key],"story."+key))
	if not line.contains("{site}"): return line
	return line.replace("{site}",String(TranslationServer.translate(Markets.name_of(site))))

func _init(o: Control) -> void:
	host=o
	game=host.game
	sim=host.sim
	legacy=Legacy.new(o)

func result(id: int) -> void:
	accolade=id
	show(3)

func show(tab: int) -> void:
	if page==3 and tab!=3: sim.ambitions.continue_reign()
	host.open_book=true
	host.shade.show()
	game.window_focus(host.shade,true)
	host.cancel_aim()
	game.view.drag=0
	game.view.velocity=Vector2.ZERO
	panel=host.journal
	selected=-1 if sim.petitions.current or not sim.petitions.history else 0
	offset=0
	page=tab
	render()

func render() -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	if page==3:
		legacy.finish(accolade)
		game.glossary.card(panel)
		return
	game.art(panel,game.BADGE,20,15,54,54)
	game.label(panel,"Летопись",85,15,215,34,26,game.MILK,game.bold)
	game.label(panel,sim.date(),86,45,206,25,16,game.GOLD,game.strong)
	game.button(panel,"Записи",349,21,170,45,show.bind(0),"book","active" if page==0 else "flat")
	game.button(panel,"Просители",528,21,177,45,show.bind(1),"people","active" if page==1 else "flat","Решения   ·   F8")
	game.button(panel,"Цели",714,21,158,45,show.bind(2),"flag","active" if page==2 else "flat","Цели похода   ·   J")
	game.button(panel,"",970,21,46,45,host.book,"close","flat","К карте   ·   Esc").grab_focus()
	game.ornament(panel,20,83,W-40)
	game.stripe(panel,24,617,W-48,1,game.DIM)
	game.button(panel,"К карте",798,635,218,44,host.book,"map","active","Закрыть   ·   Esc")
	if page==0: events()
	elif page==2: legacy.cards()
	else: visitors()
	if page: game.glossary.card(panel)

func events() -> void:
	var rows: VBoxContainer=game.scroll_box(panel,30,105,982,493)
	var season:=""
	for i in range(sim.logbook.size()-1,-1,-1):
		var parts:=sim.logbook[i].split("   ·   ",true,1)
		if parts.size()==2 and parts[0]!=season:
			season=parts[0]
			var date:=Label.new()
			date.text=season.to_upper()
			date.add_theme_font_size_override("font_size",16)
			date.add_theme_font_override("font",game.strong)
			date.add_theme_color_override("font_color",game.GOLD)
			date.custom_minimum_size.y=36
			date.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
			rows.add_child(date)
		var item:=Label.new()
		item.text=parts[-1]
		item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		item.add_theme_font_override("font",game.sans)
		item.add_theme_font_size_override("font_size",18)
		item.add_theme_color_override("font_color",game.MILK if i==sim.logbook.size()-1 else game.TEXT)
		rows.add_child(item)
		game.glossary.annotate(item)
	game.button(panel,"Заново",24,635,155,44,host.confirm.bind("reset"),"load","flat","Вернуться к весне 1465 года")
	game.label(panel,"Последние события похода",205,635,540,44,16,game.MUTED)

func select(index: int) -> void:
	if is_instance_valid(scroll): offset=scroll.scroll_vertical
	selected=index
	render()

func heading(parent: Control,words: String,x: int,y: int,w: int) -> void:
	game.label(parent,String(TranslationServer.translate(words)).to_upper(),x,y,w,27,15,game.GOLD,game.strong)

func paragraph(parent: Control,words: String,x: int,y: int,w: int,h: int,fs:=19) -> void:
	var label: Label=game.label(parent,words,x,y,w,h,fs,game.TEXT)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	label.add_theme_constant_override("line_spacing",4)
	label.set_meta("check_wrap",true)

func visitors() -> void:
	var p:=sim.petitions
	var v: Dictionary=p.current if selected<0 else p.history[selected]
	var scene: int=Art.PICTURES[v.id] if v else Art.COUNCIL
	game.art(panel,Art.STORIES[scene],24,103,300,132).name="Illustration"
	game.stripe(panel,24,234,300,2,game.GOLD)
	var due: String="Новых просьб нет"
	if p.current:
		due="Сейчас   ·   "+phrase(p.current.id,"title",p.current.site)
	elif p.follow: due="Ждём вестей   ·   "+sim.calendar(p.follow.due)
	var jump: Button=game.button(panel,due,24,250,300,46,select.bind(-1),"","active" if selected==-1 else "flat",due,not p.current)
	jump.add_theme_font_size_override("font_size",15)
	heading(panel,"Ваши решения",25,314,300)
	var choices: VBoxContainer=game.scroll_box(panel,24,351,300,249)
	scroll=choices.get_parent()
	for i in p.history.size():
		var log: Dictionary=p.history[i]
		var title:=phrase(log.id,"title",log.site)
		var b: Button=game.button(choices,"",0,0,280,60,select.bind(i),"","active" if selected==i else "flat",title)
		b.custom_minimum_size.y=60
		b.set_meta("entry",i)
		game.label(b,title,12,4,252,29,16,game.MILK,game.strong)
		game.label(b,sim.calendar(log.season),12,29,250,25,15,game.MUTED)
	if offset: scroll.set_deferred("scroll_vertical",offset)
	if not p.history: paragraph(panel,"Здесь появятся ваши ответы и их последствия.",26,357,265,100,17)
	game.stripe(panel,338,105,1,495,game.DIM)
	if not v:
		game.label(panel,"Дела решены" if sim.politics.local else "У входа в ставку тихо",LEFT,133,COL,51,31,game.MILK,game.bold)
		paragraph(panel,"Купцы, вожди и пастухи приходят сюда со своими заботами. Иногда весть о принятом решении возвращается через несколько сезонов.",LEFT,215,COL-32,140)
		game.label(panel,"О новых просьбах сообщит знак у летописи.",24,635,742,44,17,game.MUTED)
		return
	var id: String=v.id
	var site: int=v.site
	var where:=Markets.name_of(site)
	if v.has("plot") and v.plot>=0: where=March.Homes.Grazing.names[v.plot]
	heading(panel,String(TranslationServer.translate(where))+"    /    "+sim.calendar(v.get("opened",v.get("season",0))),LEFT,107,COL)
	game.label(panel,phrase(id,"title",site),LEFT,141,COL,50,32,game.MILK,game.bold)
	game.label(panel,phrase(id,"voice",site),LEFT,196,COL,32,19,game.GOLD,game.strong)
	paragraph(panel,phrase(id,"body",site),LEFT,243,COL-12,147,20)
	if selected<0:
		heading(panel,"Слово главы" if sim.politics.local else "Слово хана",LEFT,393,COL)
		for i in Stories.nodes[id].choices.size(): option(v,Stories.nodes[id].choices[i],429+86*i)
		var limit: String="До конца сезона «%s»"%sim.calendar(v.expires)
		game.label(panel,limit+"   ·   Можно пропустить без штрафа",24,635,756,44,17,game.MUTED)
	else:
		var key: String=v.choice
		game.stripe(panel,LEFT,391,COL,1,game.LINE)
		game.label(panel,phrase(id,key+".choice",site),LEFT,409,COL,37,21,game.GOLD,game.strong)
		paragraph(panel,phrase(id,key+".reply",site),LEFT,457,COL-12,99,19)
		game.label(panel,Stories.summary(v.applied),LEFT,557,COL,39,18,game.GREEN,game.strong)
		var after: String="Решение записано в летописи."
		if selected==0 and p.follow: after="Следующая весть   ·   "+sim.calendar(p.follow.due)
		game.label(panel,after,24,635,740,44,18,game.MUTED,game.strong)

func option(v: Dictionary,c: Dictionary,y: int) -> void:
	var error:=sim.petitions.problem(sim,c)
	var title:=phrase(v.id,c.id+".choice",v.site)
	var cost:=Stories.summary(sim.petitions.amounts(sim,c))
	var action:=answer.bind(v.id,v.opened,c.id)
	var b: Button=game.button(panel,"",LEFT,y,COL,77,action,"","",error if error else title,not error.is_empty())
	b.set_meta("response",c.id)
	b.accessibility_name=title+"   "+cost
	if c.next: cost+="   ·   Вести  —  "+sim.calendar(sim.season+int(c.delay))
	if error:
		game.label(b,title,18,2,COL-36,26,18,game.MUTED,game.strong)
		game.label(b,cost,18,27,COL-36,23,16,game.MUTED)
		game.label(b,error,18,49,COL-36,24,16,game.RED,game.strong)
	else:
		game.label(b,title,18,5,COL-36,34,19,game.MILK,game.strong)
		game.label(b,cost,18,39,COL-36,30,16,game.GOLD)

func answer(id: String,turn: int,key: String) -> void:
	if sim.petitions.answer(sim,id,turn,key):
		game.sounds.play("accord")
		host.updated()
		offset=0
		selected=0
	render()
