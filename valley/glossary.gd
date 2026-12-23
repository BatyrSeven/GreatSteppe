extends Control
## Tiny links are drawn over the glyph bounds reported by Godot itself. Text
## stays selectable by assistive tools and keeps its normal wrapping at 4K.
const Terms=preload("res://valley/terms.gd")
const BOOK=Terms.BOOK
var library:=Terms.new()
var game: Node
var subject: Control
var word:=""
var popup: Panel
var pinned:=false
var reading:=false
var hovered:=false
var focus_before: Control
var layer: Control
var article: Panel
var saved_modes: Dictionary={}

func setup(root: Node) -> void:
	game=root
	name="Glossary"
	theme=game.skin
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(forget)
	set_process(false)

func card(parent: Control,seen: Dictionary={}) -> void:
	if not game.march.politics.active: return
	for item: Node in parent.get_children():
		if not item is Control or item is BaseButton or not item.visible: continue
		if item is Label:
			if item.mouse_filter==MOUSE_FILTER_IGNORE: annotate(item,seen)
		else: card(item,seen)

func annotate(label: Label,seen: Dictionary={}) -> void:
	if not game.march.politics.active: return
	var terms:=library.matches(label.text,seen)
	if not terms: return
	label.resized.connect(reflow.bind(label,terms),CONNECT_DEFERRED)
	reflow.call_deferred(label,terms)

func reflow(label: Label,terms: Array) -> void:
	if not is_instance_valid(label) or not label.is_inside_tree() or label.is_queued_for_deletion(): return
	if label.get_meta("gloss_size",Vector2.ZERO)==label.size: return
	label.set_meta("gloss_size",label.size)
	for child: Control in label.get_children():
		if child.has_meta("term"):
			label.remove_child(child)
			child.queue_free()
	for term: Array in terms:
		var bounds:=Rect2()
		var start:=true
		for i in range(term[1],term[2]):
			if label.text[i]==" ": continue
			var rect:=Rect2(label.get_character_bounds(i))
			if not rect.has_area(): continue
			if not start and absf(rect.get_center().y-bounds.get_center().y)>rect.size.y*.55:
				link(label,term[0],bounds)
				start=true
			bounds=rect if start else bounds.merge(rect)
			start=false
		if not start: link(label,term[0],bounds)

func link(label: Label,id: String,area: Rect2) -> void:
	var b:=Button.new()
	b.name="Word_"+id
	b.set_meta("term",id)
	b.flat=true
	b.accessibility_name=BOOK[id][0]
	b.accessibility_description=BOOK[id][2]
	b.focus_mode=FOCUS_ALL
	b.mouse_default_cursor_shape=CURSOR_HELP
	for style: String in ["normal","hover","pressed","focus","hover_pressed"]:
		b.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	game.place(b,label,area.position.x,area.position.y,area.size.x,area.size.y)
	b.mouse_entered.connect(preview.bind(b,true))
	b.mouse_exited.connect(leave.bind(b,true))
	b.focus_entered.connect(preview.bind(b,false))
	b.focus_exited.connect(leave.bind(b,false))
	b.pressed.connect(pin.bind(b))
	b.draw.connect(underline.bind(b))

func underline(b: Button) -> void:
	var hot:=b==subject or b.has_focus()
	if hot: b.draw_rect(Rect2(Vector2.ZERO,b.size),Color(game.GOLD,.14))
	b.draw_line(Vector2(0,b.size.y-2),Vector2(b.size.x,b.size.y-2),game.GOLD if hot else Color(game.GOLD,.76),2. if hot else 1.)

func preview(b: Button,mouse: bool) -> void:
	if pinned or reading: return
	if b!=subject: dismiss()
	subject=b
	hovered=mouse
	word=b.get_meta("term")
	b.queue_redraw()
	draw_hint()
	set_process(true)

func leave(b: Button,mouse: bool) -> void:
	if not pinned and not reading and b==subject and hovered==mouse: dismiss()

func draw_hint() -> void:
	clear_hint()
	if not is_instance_valid(subject): return
	var origin:=subject.get_global_rect()
	var w:=465
	var h:=257 if pinned else 226
	var x:=clampf(origin.get_center().x-w*.5,10,size.x-w-10)
	var y:=origin.position.y-h-9 if origin.position.y>h+18 else origin.end.y+9
	# Prefer the margin in a petition. Keep the amounts and choice buttons in view.
	if origin.position.x>w+26 and origin.position.x<size.x*.65:
		x=origin.position.x-w-12
		y=clampf(origin.position.y-h*.4,10,size.y-h-10)
	popup=game.panel(self,roundf(x),roundf(y),w,h,game.DEEP,game.GOLD,6)
	popup.name="Definition"
	if not pinned: popup.mouse_filter=MOUSE_FILTER_IGNORE
	game.label(popup,BOOK[word][0],18,9,w-40,34,22,game.GOLD,game.bold)
	copy(popup,BOOK[word][2],18,51,w-36,52,18,game.MILK)
	copy(popup,advice(word),18,108,w-36,82,17,game.TEXT)
	if pinned:
		game.button(popup,"Книга похода   ·   F1",17,h-57,261,42,read,"book","active").name="FullEntry"
		game.button(popup,"Закрыть",290,h-57,156,42,dismiss,"close","flat","Esc")
	else:
		game.label(popup,"Закрепить   ·   Щелчок или Enter         Подробнее   ·   F1",18,h-39,w-36,31,15,game.GOLD,game.strong)

func advice(id: String) -> String:
	var m: RefCounted=game.march
	if id=="biy" and game.orders.open_book and game.orders.chronicle.page==1 and game.orders.chronicle.selected<0 and m.petitions.current.get("id")=="blades":
		var choice: Dictionary=m.Petitions.choice("blades","judge")
		var effect: String=m.Petitions.summary(m.petitions.amounts(m,choice))
		return "Если поручить бию спор о жеребце, он решит дело без участия хана.\n"+effect
	return Terms.guidance(m,id)

func copy(parent: Control,value: String,x: int,y: int,w: int,h: int,fs: int,col: Color) -> void:
	var t: Label=game.label(parent,value,x,y,w,h,fs,col)
	t.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	t.vertical_alignment=VERTICAL_ALIGNMENT_TOP

func clear_hint() -> void:
	if is_instance_valid(popup):
		remove_child(popup)
		popup.queue_free()
		popup=null

func pin(b: Button) -> void:
	if pinned and subject==b:
		dismiss()
		return
	preview(b,false)
	pinned=true
	draw_hint()

func _process(_dt: float) -> void:
	if reading: return
	if not is_instance_valid(subject) or not subject.is_visible_in_tree():
		dismiss()
		return
	var ancestor:=subject.get_parent()
	while ancestor and ancestor!=game:
		if ancestor is ScrollContainer and not ancestor.get_global_rect().has_point(subject.get_global_rect().get_center()):
			dismiss()
			return
		ancestor=ancestor.get_parent()

func dismiss() -> void:
	set_process(false)
	pinned=false
	hovered=false
	word=""
	clear_hint()
	if is_instance_valid(subject): subject.queue_redraw()
	subject=null

func forget() -> void:
	if reading: close_book()
	dismiss()

func read(id: String="") -> void:
	if not reading:
		focus_before=get_viewport().gui_get_focus_owner()
		clear_hint()
		reading=true
		for child: Control in get_parent().find_children("*","Control",true,false):
			if child==self or is_ancestor_of(child): continue
			if child.focus_behavior_recursive==FOCUS_BEHAVIOR_ENABLED or child.get_parent()==get_parent():
				saved_modes[child]=child.focus_behavior_recursive
				child.focus_behavior_recursive=FOCUS_BEHAVIOR_DISABLED
		layer=game.panel(self,0,0,size.x,size.y,Color("041318cc"))
		article=game.panel(layer,roundf((size.x-1030)*.5),roundf((size.y-635)*.5),1030,635,game.DEEP,game.GOLD,6)
		article.name="Lexicon"
	else:
		for child: Node in article.get_children():
			article.remove_child(child)
			child.queue_free()
	if id.is_empty(): id=word if word else "khan"
	game.sounds.play("page")
	game.art(article,game.BADGE,27,16,55,55)
	game.label(article,"Книга похода    /    Словарь",102,13,733,61,28,game.MILK,game.bold)
	game.button(article,"Вернуться",795,21,206,46,close_book,"close","active","Esc").name="BackToChoice"
	game.ornament(article,25,89,980)
	var list: VBoxContainer=game.scroll_box(article,22,113,283,493)
	var selected: Button
	for key: String in BOOK:
		var b: Button=game.button(list,BOOK[key][0],0,0,0,0,read.bind(key),"","active" if key==id else "flat")
		b.name="Entry_"+key
		b.custom_minimum_size=Vector2(249,42)
		if key==id: selected=b
	list.get_parent().call_deferred("ensure_control_visible",selected)
	selected.grab_focus()
	game.stripe(article,322,116,1,482,game.LINE)
	game.label(article,BOOK[id][0],348,112,644,61,30,game.MILK,game.bold)
	copy(article,BOOK[id][2],350,184,643,75,21,game.TEXT)
	game.label(article,"В этом походе",350,265,640,38,20,game.GOLD,game.strong)
	copy(article,advice(id),350,313,638,105,20,game.MILK)
	copy(article,BOOK[id][4],350,430,638,158,19,game.TEXT)

func close_book() -> void:
	if not reading: return
	remove_child(layer)
	layer.queue_free()
	for obj in saved_modes:
		if is_instance_valid(obj): obj.focus_behavior_recursive=saved_modes[obj]
	saved_modes.clear()
	reading=false
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree() and focus_before.get_focus_mode_with_override()!=FOCUS_NONE:
		focus_before.grab_focus()
	focus_before=null
	if pinned and is_instance_valid(subject): draw_hint()
	else: dismiss()

func consume(event: InputEvent) -> bool:
	if not reading and not is_instance_valid(popup): return false
	if event is InputEventKey and event.pressed:
		var key: Key=game.preferences.command(event)
		if key==KEY_F1:
			if not event.echo:
				if reading: close_book()
				else: read()
			return true
		if key==KEY_ESCAPE and (reading or pinned):
			if not event.echo:
				if reading: close_book()
				else: dismiss()
			return true
		if reading: return key not in [KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]
		if pinned and key==KEY_TAB: dismiss()
	if reading: return false
	if event is InputEventMouseButton and event.pressed and pinned:
		if not popup.get_global_rect().has_point(event.position):
			dismiss()
			return true
	return false
