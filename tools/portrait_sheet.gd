extends SceneTree
## Contact sheet of the procedural portraits, for checking them by eye:
##   godot --headless --path . -s res://tools/portrait_sheet.gd
## Rows are the 12 nation x era combinations (korea 0..3, china 0..3, japan 0..3); the ten
## columns are different seeds: six officials (the sixth aged 70), two women, two martial.
## Optional arguments after `--`, mainly for a closer look at a few rows:
##   nation=<name>  era=<0..3>  cols=<first column>-<last column>  scale=<n>  seed=<n>  out=<path>

const NATIONS: Array[String] = ["korea", "china", "japan"]
const GAP := 6


func _init() -> void:
	var scale: int = 3
	var nation: String = ""
	var era: int = -1
	var col0: int = 0
	var col1: int = 9
	var first: int = 1000
	var out: String = "res://.shots/portraits.png"
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"scale": scale = maxi(1, int(kv[1]))
			"nation": nation = kv[1]
			"era": era = int(kv[1])
			"seed": first = int(kv[1])
			"out": out = kv[1]
			"cols":
				col0 = clampi(int(kv[1].get_slice("-", 0)), 0, 9)
				col1 = clampi(int(kv[1].get_slice("-", 1)), col0, 9)
	var rows: Array[Vector2i] = []            # (nation index, era)
	for n in range(NATIONS.size()):
		for e in range(4):
			if (nation == "" or nation == NATIONS[n]) and (era < 0 or era == e):
				rows.append(Vector2i(n, e))
	var cols: int = col1 - col0 + 1
	var cw: int = Portrait.W * scale
	var ch: int = Portrait.H * scale
	var sheet: Image = Image.create(GAP + cols * (cw + GAP), GAP + rows.size() * (ch + GAP), false, Image.FORMAT_RGBA8)
	sheet.fill(Color8(38, 40, 46))
	var t0: int = Time.get_ticks_msec()
	for r in range(rows.size()):
		for c in range(col0, col1 + 1):
			var opts: Dictionary = {}
			if c == 5:
				opts["age"] = 70
			elif c == 6 or c == 7:
				opts["female"] = true
			elif c >= 8:
				opts["martial"] = true
			var seed_value: int = first + (rows[r].x * 4 + rows[r].y) * 37 + c * 101
			var img: Image = Portrait.make(seed_value, NATIONS[rows[r].x], rows[r].y, opts)
			img.resize(cw, ch, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(img, Rect2i(0, 0, cw, ch), Vector2i(GAP + (c - col0) * (cw + GAP), GAP + r * (ch + GAP)))
	var ms: int = Time.get_ticks_msec() - t0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	var err: Error = sheet.save_png(out)
	print("portrait sheet: %d portraits in %d ms -> %s (%s)" % [rows.size() * cols, ms, out, error_string(err)])
	quit(0 if err == OK else 1)
