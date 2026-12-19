class_name MaizePatterns
## Shapes and words drawn in maize. '#' is a maize; the first row is the top.

## The studio's own words, then the originals.
## Featured words for this version: half of all maize words are one of these.
const FEATURED := ["GOLFO", "GOLFA"]
const FEATURED_CHANCE := 0.0  # 0 = every word equally likely
const WORDS := ["AXOL", "ME LA SUDA", "BUZZY", "SWEET AS", "GOLFO", "GOLFA", "OLE!", "VIVA", "YUM", "HOLA", "WOW", "POP", "MAIZE", "GO!", "ZAP"]

const FONT := {
	"A": [" ### ", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"],
	"E": ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#####"],
	"G": [" ####", "#    ", "#    ", "#  ##", "#   #", "#   #", " ### "],
	"H": ["#   #", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"],
	"I": ["#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "#####"],
	"L": ["#    ", "#    ", "#    ", "#    ", "#    ", "#    ", "#####"],
	"M": ["#   #", "## ##", "# # #", "# # #", "#   #", "#   #", "#   #"],
	"O": [" ### ", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "],
	"P": ["#### ", "#   #", "#   #", "#### ", "#    ", "#    ", "#    "],
	"U": ["#   #", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "],
	"V": ["#   #", "#   #", "#   #", "#   #", "#   #", " # # ", "  #  "],
	"W": ["#   #", "#   #", "#   #", "# # #", "# # #", "## ##", "#   #"],
	"X": ["#   #", "#   #", " # # ", "  #  ", " # # ", "#   #", "#   #"],
	"Y": ["#   #", "#   #", " # # ", "  #  ", "  #  ", "  #  ", "  #  "],
	"Z": ["#####", "    #", "   # ", "  #  ", " #   ", "#    ", "#####"],
	"!": ["#", "#", "#", "#", "#", " ", "#"],
	"B": ["#### ", "#   #", "#   #", "#### ", "#   #", "#   #", "#### "],
	"D": ["#### ", "#   #", "#   #", "#   #", "#   #", "#   #", "#### "],
	"F": ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#    "],
	"S": [" ####", "#    ", "#    ", " ### ", "    #", "    #", "#### "],
	"T": ["#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  "],
	" ": ["  ", "  ", "  ", "  ", "  ", "  ", "  "],
}

const SHAPES := [
	["SMILEY", ["  #####  ", " #     # ", "#  # #  #", "#       #", "# #   # #", "#  ###  #", " #     # ", "  #####  "]],
	["HEART", [" ## ## ", "#######", "#######", " ##### ", "  ###  ", "   #   "]],
	["STAR", ["    #    ", "   ###   ", "#########", " ####### ", "  #####  ", " ### ### ", "##     ##"]],
	["PYRAMID", ["   ###   ", "   # #   ", "  #####  ", " ####### ", "#########"]],
	["ARROW", ["   #   ", "  ###  ", " ##### ", "#######", "  ###  ", "  ###  ", "  ###  "]],
	["DIAMOND", ["   #   ", "  # #  ", " # # # ", "# # # #", " # # # ", "  # #  ", "   #   "]],
	["SKULL", [" ##### ", "#######", "#  #  #", "#######", " ## ## ", " # # # "]],
]


static func random_word() -> String:
	if randf() < FEATURED_CHANCE:
		return FEATURED.pick_random()
	return WORDS.pick_random()


## A pattern is a dictionary: {name, rows}.
static func word(text: String) -> Dictionary:
	var rows := ["", "", "", "", "", "", ""]
	var glyphs := []
	for c in text:
		if FONT.has(c):
			glyphs.append(FONT[c])
	for i in glyphs.size():
		for r in 7:
			rows[r] += glyphs[i][r] + (" " if i < glyphs.size() - 1 else "")
	return {"name": text, "rows": rows}


static func shape() -> Dictionary:
	var s: Array = SHAPES.pick_random()
	return {"name": s[0], "rows": s[1]}


static func block(columns: int, row_count: int) -> Dictionary:
	var rows := []
	for i in row_count:
		rows.append("#".repeat(columns))
	return {"name": "BLOCK", "rows": rows}


static func width_of(p: Dictionary) -> int:
	var w := 0
	for line in p["rows"]:
		w = maxi(w, (line as String).length())
	return w


static func height_of(p: Dictionary) -> int:
	return (p["rows"] as Array).size()


## Grid cells that hold a maize, as Vector2i(column, row-from-top).
static func cells(p: Dictionary) -> Array:
	var result := []
	var rows: Array = p["rows"]
	for r in rows.size():
		var line: String = rows[r]
		for c in line.length():
			if line[c] == "#":
				result.append(Vector2i(c, r))
	return result
