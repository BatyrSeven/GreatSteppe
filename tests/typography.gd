extends RefCounted
## Check actual rendered controls in the running game. The GPU scenarios
## load this sibling script from disk even when the resources come from a PCK.
const TOLERANCE:=1.25
var tag: String
var inspected:=0
var problems:=0
var seen: Dictionary={}
var covered: Dictionary={}

func glyphs(item: Control) -> void:
	var font:=item.get_theme_font("font")
	if not covered.has(font): covered[font]={}
	var glyph: Dictionary=covered[font]
	var text: String=item.text
	if item is Label and item.uppercase: text=text.to_upper()
	for i in text.length():
		var code:=text.unicode_at(i)
		if code<32: continue
		if not glyph.has(code): glyph[code]=font.has_char(code)
		if not glyph[code]:
			issue("missing sign",item,"U+%04X in %s"%[code,font.resource_path.get_file()])

func issue(reason: String,control: Control,info: String) -> void:
	var txt: String=control.text.replace("\n"," / ")
	var key:=reason+"  "+txt+"  "+info
	problems+=1
	if not seen.has(key):
		seen[key]=true
		print("TYPE! ",tag," ",reason," [",txt,"] ",info," ",control.get_path())

func unwrapped(node: Control) -> float:
	var font: Font=node.get_theme_font("font")
	var px:=node.get_theme_font_size("font_size")
	var widest:=0.
	var caption: String=node.text
	if node is Label and node.uppercase: caption=caption.to_upper()
	for line: String in caption.split("\n"):
		var width:=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		widest=maxf(widest,width)
	return widest

func inspect(game: Node,screen: String) -> bool:
	tag=screen
	var amount:=0
	var before:=problems
	var bounds:=game.get_viewport().get_visible_rect()
	var spans: Dictionary={}
	for kind: String in ["Label","Button"]:
		for item: Control in game.find_children("*",kind,true,false):
			if not item.is_visible_in_tree() or item.is_queued_for_deletion() or not item.text: continue
			amount+=1
			glyphs(item)
			var shape:=item.get_global_rect()
			var fit:=shape.size.x
			var width:=0.
			if item is Label:
				if item.autowrap_mode==TextServer.AUTOWRAP_OFF:
					width=unwrapped(item)
				if item.get_visible_line_count()<item.get_line_count():
					issue("lines",item,"%d > %d, size %s"%[item.get_line_count(),item.get_visible_line_count(),str(item.size)])
			else:
				fit-=item.get_theme_stylebox("disabled" if item.disabled else "normal").get_minimum_size().x
				if item.icon:
					if item.icon_alignment==HORIZONTAL_ALIGNMENT_CENTER and item.vertical_icon_alignment==VERTICAL_ALIGNMENT_CENTER:
						issue("icon-over-text",item,"centered glyph hides text")
					var limit:=item.get_theme_constant("icon_max_width")
					fit-=(minf(limit,item.icon.get_width()) if limit else item.icon.get_width())+item.get_theme_constant("h_separation")
				width=unwrapped(item)
			if width>fit+TOLERANCE:
				issue("width",item,"%d > %d at %d"%[ceili(width),floori(fit),item.get_theme_font_size("font_size")])
			var ancestor:=item.get_parent()
			while ancestor and ancestor!=game and not ancestor is ScrollContainer: ancestor=ancestor.get_parent()
			if not ancestor is ScrollContainer and not bounds.grow(2.).encloses(shape):
				issue("offscreen",item,str(shape))
			if item is Label and width>0. and item.get_line_count()==1:
				var line:=shape
				line.size.x=minf(shape.size.x,width)
				if item.horizontal_alignment==HORIZONTAL_ALIGNMENT_RIGHT: line.position.x=shape.end.x-line.size.x
				if item.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER: line.position.x=shape.get_center().x-line.size.x*.5
				line.size.y=item.get_theme_font_size("font_size")
				if item.vertical_alignment==VERTICAL_ALIGNMENT_CENTER: line.position.y=shape.get_center().y-line.size.y*.5
				var group: Array=spans.get(item.get_parent(),[])
				for prior: Array in group:
					var overlap:=line.intersection(prior[0])
					if overlap.size.x>1. and overlap.size.y>2.: issue("overlap",item,"with "+prior[1])
				group.append([line,item.text])
				spans[item.get_parent()]=group
	inspected+=amount
	print("Type ",screen," checked ",amount," issues ",problems-before)
	return problems==before
