class_name EventRow
extends Control
## One line of the match chronology.

const ICON_FOR := {
	"GOAL": "ball", "PEN_GOAL": "ball", "OWN_GOAL": "og", "PEN_MISS": "miss", "YELLOW": "yellow",
	"SECOND_YELLOW": "second_yellow", "RED": "red", "INJURY": "injury", "KNOCK": "knock", "SUB": "sub_on",
}

var ev: Dictionary
var col: Color
var text: String
var score: String


func _init(e: Dictionary, c: Color) -> void:
	ev = e
	col = c
	custom_minimum_size = Vector2(0, Ui.h(13))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	text = describe(e)
	var s: Array = e["score"]
	if e["type"] in ["GOAL", "PEN_GOAL", "OWN_GOAL"]:
		score = "%d-%d" % [s[0], s[1]]


static func minute_text(e: Dictionary) -> String:
	if int(e["x"]) > 0:
		return "%d+%d'" % [e["min"], e["x"]]
	return "%d'" % e["min"]


static func describe(e: Dictionary) -> String:
	match e["type"]:
		"GOAL":
			return e["name"] + ("  (%s)" % e["name2"] if e["name2"] != "" else "")
		"PEN_GOAL":
			return e["name"] + "  (PEN)"
		"OWN_GOAL":
			return e["name"] + "  (O.G.)"
		"PEN_MISS":
			return "PENALTY %s - %s" % [e["info"], e["name"]]
		"YELLOW":
			return e["name"]
		"SECOND_YELLOW":
			return e["name"] + "  2ND YELLOW"
		"RED":
			return e["name"] + "  SENT OFF"
		"INJURY":
			return "%s - %s" % [e["name"], e["info"]]
		"KNOCK":
			return "%s - KNOCK, PLAYS ON" % e["name"]
		"SUB":
			return "ON %s  OFF %s" % [e["name2"], e["name"]]
	return ""


func _draw() -> void:
	var w := size.x
	var h := size.y
	Retro.bevel(self, Rect2(0, 0, 4, h), col)
	Retro.bevel(self, Rect2(6, 0, 40, h), Pal.PANEL_DARK)
	Retro.text_in(self, Rect2(6, 0, 40, h), minute_text(ev), Color.WHITE, Retro.RIGHT, 8, true, 3)
	Retro.icon(self, Vector2(50, floorf((h - 7) / 2.0)), ICON_FOR.get(ev["type"], ""))
	var goal := score != ""
	Retro.text_in(self, Rect2(60, 0, w - 60 - 30, h), text, Pal.YELLOW if goal else Color.WHITE)
	if goal:
		Retro.bevel(self, Rect2(w - 30, 0, 30, h), Pal.GREEN)
		Retro.text_in(self, Rect2(w - 30, 0, 30, h), score, Color.WHITE, Retro.CENTER, 8, true, 0)
