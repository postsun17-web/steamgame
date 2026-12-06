extends SceneTree
## Original artwork by default. Pass seed=<n> for the in-game variation pass.
##   godot --headless --path . -s res://tools/portrait_sheet.gd
## Twelve periods, sixteen sitters each. Optionally filter by country, era or columns.
## Optional arguments after `--`, mainly for a closer look at a few rows:
##   nation=<name>  era=<0..3>  cols=<first column>-<last column>  scale=<n>  seed=<n>  out=<path>

const NATIONS: Array[String] = ["korea", "china", "japan"]
const GAP := 6


func _init() -> void:
	var scale: int = 1
	var nation: String = ""
	var era: int = -1
	var col0: int = 0
	var col1: int = Portrait.COUNT-1
	var first: int = -1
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
				col0 = clampi(int(kv[1].get_slice("-", 0)), 0, Portrait.COUNT-1)
				col1 = clampi(int(kv[1].get_slice("-", 1)), col0, Portrait.COUNT-1)
	var rows: Array[Vector2i] = []            # (nation index, era)
	for n in range(NATIONS.size()):
		for e in range(4):
			if (nation == "" or nation == NATIONS[n]) and (era < 0 or era == e):
				rows.append(Vector2i(n, e))
	var cols: int = col1 - col0 + 1
	var cw: int = Portrait.W * scale
	var ch: int = Portrait.H * scale
	var sheet: Image = Image.create(GAP + cols * (cw + GAP), GAP + rows.size() * (ch + GAP), false, Image.FORMAT_RGB8)
	sheet.fill(Color8(38, 40, 46))
	var t0: int = Time.get_ticks_msec()
	for r in range(rows.size()):
		for c in range(col0, col1 + 1):
			var img := Portrait.original(NATIONS[rows[r].x],rows[r].y,c)
			if first >= 0:
				var opts := {"plate":c,"age":[24,36,50,69,25,45,29,55][c%8],"female":c%8 in [4,5],"martial":c in [6,7]}
				img = Portrait.make(first+c+37*r,NATIONS[rows[r].x],rows[r].y,opts)
			img.resize(cw, ch, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(img, Rect2i(0, 0, cw, ch), Vector2i(GAP + (c - col0) * (cw + GAP), GAP + r * (ch + GAP)))
	var ms: int = Time.get_ticks_msec() - t0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	var err: Error = sheet.save_png(out)
	print("portrait sheet: %d portraits in %d ms -> %s (%s)" % [rows.size() * cols, ms, out, error_string(err)])
	quit(0 if err == OK else 1)
