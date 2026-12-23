extends Node

const GOLD := Color("e7be73")
const MILK := Color("fff0cd")
const TEXT := Color("f1e7cf")
const MUTED := Color("b7c1b8")
const GREEN := Color("8fd6aa")
const RED := Color("ff9275")
const DARK := Color("102526")
const DEEP := Color("0c1d20")
const LINE := Color("735f3f")
const DIM := Color("404e46")
const BUTTON := Color("233b3a")
var serif: Font
var bold: Font
var sans: Font
var strong: Font
var skin := Theme.new()
const Sounds=preload("res://ui/sounds.gd")
var sounds: Sounds

func system_face(names: PackedStringArray,weight: int) -> SystemFont:
	var face:=SystemFont.new()
	face.font_names=names
	face.font_weight=weight
	return face

func set_typefaces() -> void:
	var titles:=PackedStringArray(["Georgia","Cambria","Times New Roman"])
	var body:=PackedStringArray(["Segoe UI","Arial"])
	serif=system_face(titles,400)
	bold=system_face(titles,700)
	sans=system_face(body,400)
	strong=system_face(body,600)

func init_style(audio: Sounds=null) -> void:
	sounds=audio if audio else Sounds.new()
	add_child(sounds)
	set_typefaces()
	skin.default_font = sans
	skin.default_font_size = 17
	skin.set_color("font_color","TooltipLabel",MILK)
	skin.set_stylebox("panel","TooltipPanel",box(DEEP,LINE,3,10))

func box(fill: Color, stroke: Color=Color.TRANSPARENT, radius: int=0, pad: int=0) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.set_corner_radius_all(radius)
	if stroke.a>0:
		result.set_border_width_all(1)
		result.border_color = stroke
	if pad:
		result.content_margin_left = pad
		result.content_margin_right = pad
		result.content_margin_top = pad
		result.content_margin_bottom = pad
	return result

func place(c: Control, parent: Node, x: float,y: float,w: float,h: float) -> void:
	parent.add_child(c)
	c.position = Vector2(x,y)
	c.size = Vector2(w,h)

func panel(parent: Node,x: float,y: float,w: float,h: float,fill: Color,stroke:=Color.TRANSPARENT,radius:=0) -> Panel:
	var c := Panel.new()
	c.add_theme_stylebox_override("panel",box(fill,stroke,radius))
	place(c,parent,x,y,w,h)
	return c

func stripe(parent: Node,x: float,y: float,w: float,h: float,col: Color) -> ColorRect:
	var c := ColorRect.new()
	c.color = col
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(c,parent,x,y,w,h)
	return c

func ornament(parent: Node,x: float,y: float,w: float) -> void:
	stripe(parent,x,y,w*0.5-10,1,LINE)
	stripe(parent,x+w*0.5+10,y,w*0.5-10,1,LINE)
	for i in [-1,0,1]:
		var s := 6 if i==0 else 3
		var d := ColorRect.new()
		d.color = GOLD
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(d,parent,x+w/2+i*8,y-s*0.7,s,s)
		d.rotation = PI/4

func shortcut_hint(txt: String) -> String:
	return txt

func label(parent: Node,txt: String,x: float,y: float,w: float,h: float,fs:=17,col:=TEXT,font: Font=null,align:=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = shortcut_hint(txt)
	l.clip_text = true
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.add_theme_font_override("font",font if font else sans)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(l,parent,x,y,w,h)
	return l

func art(parent: Node,tex: Texture2D,x: float,y: float,w: float,h: float,col:=Color.WHITE) -> TextureRect:
	var c := TextureRect.new()
	c.texture = tex
	c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	c.modulate = col
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	place(c,parent,x,y,w,h)
	return c

func icon(parent: Node,id: String,x: float,y: float,s: float,col:=GOLD) -> TextureRect:
	return art(parent,Icons.get_icon(id),x,y,s,s,col)

func button(parent: Node,title: String,x: float,y: float,w: float,h: float,callback: Callable,glyph: String="",style: String="",tip: String="",disabled: bool=false) -> Button:
	var c := Button.new()
	c.text = shortcut_hint(title)
	c.name = "Action"
	c.set_meta("title",title if title else glyph)
	c.clip_text = true
	c.focus_mode = Control.FOCUS_ALL
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.tooltip_text = shortcut_hint(tip)
	c.disabled = disabled
	if disabled: c.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	var col := MILK
	var fill := BUTTON
	var edge := LINE
	match style:
		"gold":
			fill=Color("e5b564")
			col=Color("251e11")
			edge=Color("ffdc93")
		"war":
			fill=Color("60332c")
			edge=Color("ad624b")
		"active":
			fill=Color("225551")
			edge=GOLD
		"flat":
			fill=DEEP
			edge=DIM
		"bare":
			fill=Color.TRANSPARENT
			edge=Color.TRANSPARENT
	c.add_theme_font_override("font",bold if style=="gold" else strong)
	c.add_theme_font_size_override("font_size",20 if style=="gold" else 17)
	c.add_theme_color_override("font_color",col)
	c.add_theme_color_override("font_hover_color",col)
	c.add_theme_color_override("font_pressed_color",col)
	c.add_theme_color_override("font_focus_color",col)
	c.add_theme_color_override("font_disabled_color",Color("8e9c94"))
	for mode in ["normal","hover","pressed","disabled","focus"]:
		var v := box(fill,edge,4)
		if glyph!="" and title!="":
			v.content_margin_left=12
			v.content_margin_right=12
		match mode:
			"hover":
				v.bg_color = fill.lightened(0.14) if fill.a else BUTTON
				v.border_color = GOLD
			"pressed":
				v.bg_color = fill.darkened(0.2)
			"disabled":
				v.bg_color = Color("192e2e")
				v.border_color = DIM
			"focus":
				v = box(Color.TRANSPARENT,Color("fff0bf"),4)
				v.set_border_width_all(2)
		c.add_theme_stylebox_override(mode,v)
	if glyph!="":
		c.icon = Icons.get_icon(glyph)
		c.add_theme_constant_override("icon_max_width",24 if style=="gold" else 21)
		c.add_theme_constant_override("h_separation",10 if title else 0)
		c.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER if title=="" else HORIZONTAL_ALIGNMENT_LEFT
		if title: c.alignment=HORIZONTAL_ALIGNMENT_CENTER
		c.add_theme_color_override("icon_normal_color",col if style=="gold" else GOLD)
		c.add_theme_color_override("icon_hover_color",col)
		c.add_theme_color_override("icon_focus_color",col)
		c.add_theme_color_override("icon_pressed_color",col)
	c.button_down.connect(sounds.play.bind("tap"))
	c.pressed.connect(callback)
	place(c,parent,x,y,w,h)
	return c

func num(n: int) -> String:
	var s := str(absi(n))
	var i := s.length()-3
	while i>0:
		s = s.insert(i," ")
		i-=3
	return ("−" if n<0 else "")+s

func signed_num(n: int) -> String:
	return ("+" if n>=0 else "")+num(n)

func scroll_box(parent: Node,x: float,y: float,w: float,h: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	place(scroll,parent,x,y,w,h)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",7)
	scroll.add_child(list)
	return list
