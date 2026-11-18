extends Node

## Shared spreadsheet-style grid reference system (column letters, row
## numbers) — lets gameplay/devtools code refer to world positions the same
## way you'd eyeball them on the devtools grid overlay (e.g. "K24"), instead
## of raw pixels. "0 0" is the origin cell; see cell_to_label for negatives.

const TILE_SIZE := 32.0  # Top-Down's cell size (see TopdownWorld.CELL_SIZE)
const COL_OFFSET := 0  # engine cell x -> 1-based spreadsheet column index
const ROW_OFFSET := 0  # engine cell y -> spreadsheet row number


## "0 0" is the origin; columns go A, B, C... east and -A, -B, -C... the other
## way, rows are plain (signed) numbers: "A5", "-B-1", "0 3". A column of 0 has no
## letter, so its label puts a space before the row.
func cell_to_label(cx: int, cy: int) -> String:
	var col := cx + COL_OFFSET
	var row := cy + ROW_OFFSET
	if col == 0:
		return "0 %d" % row
	return ("-" if col < 0 else "") + _column_letters(absi(col)) + str(row)


## Parses a ref like "K24", "-B-1" or "0 3" (see cell_to_label) into engine cell coordinates.
func ref_to_cell(ref: String) -> Vector2i:
	var text := ref.strip_edges().replace(" ", "")
	var col_negative := text.begins_with("-")
	if col_negative:
		text = text.substr(1)
	var col_str := ""
	while text != "" and not (text[0].is_valid_int() or text[0] == "-"):
		col_str += text[0]
		text = text.substr(1)

	var col_num := 0
	for c in col_str.to_upper():
		col_num = col_num * 26 + (c.unicode_at(0) - 64)
	if col_negative:
		col_num = -col_num
	# A column of 0 is written "0" ahead of the row ("0 3" -> text "03").
	if col_str == "" and text.begins_with("0") and text.length() > 1:
		text = text.substr(1)

	return Vector2i(col_num - COL_OFFSET, text.to_int() - ROW_OFFSET)


func ref_to_world(ref: String) -> Vector2:
	return Vector2(ref_to_cell(ref)) * TILE_SIZE


## World-space rect spanning both named cells (order doesn't matter).
func rect_from_refs(from_ref: String, to_ref: String) -> Rect2:
	var a := ref_to_cell(from_ref)
	var b := ref_to_cell(to_ref)
	var min_cell := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	var max_cell := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y))
	var top_left := Vector2(min_cell) * TILE_SIZE
	var bottom_right := Vector2(max_cell + Vector2i.ONE) * TILE_SIZE
	return Rect2(top_left, bottom_right - top_left)


## Excel-style bijective base-26 column naming (1 -> "A", 26 -> "Z", 27 -> "AA"...).
func _column_letters(n: int) -> String:
	var s := ""
	while n > 0:
		var rem := (n - 1) % 26
		s = char(65 + rem) + s
		n = (n - 1) / 26
	return s
