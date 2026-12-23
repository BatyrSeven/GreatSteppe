extends RefCounted
## Ship the same Cyrillic metrics on every machine. The four original
## ParaType files are unmodified. Symbols are a separate fallback face.
const MARKS=preload("res://valley/fonts/SteppeMarks.ttf")
const SERIF=preload("res://valley/fonts/PT_Serif-Web-Regular.ttf")
const BOLD=preload("res://valley/fonts/PT_Serif-Web-Bold.ttf")
const SANS=preload("res://valley/fonts/PT_Sans-Web-Regular.ttf")
const STRONG=preload("res://valley/fonts/PT_Sans-Web-Bold.ttf")

static func _static_init() -> void:
	for face: FontFile in [SERIF,BOLD,SANS,STRONG]:
		face.fallbacks=[MARKS]
