# Portrait plates

The twelve Godot Image resources contain eight 160 × 192 portraits each. The artwork was generated for Naru with OpenAI image generation, then cropped, resampled and colour-quantized for the game. These are fictional interpretations of historical dress. No game screenshot or third-party portrait is embedded.

Each resource is a four-column, two-row lossless RGB atlas. Columns run left to right, starting at the top. Plate numbers are persisted in officer records so keep the order stable when revising art. The first row contains four civil portraits, the second two women and two ceremonial portraits.

The game loads the packed images directly. The original paired-period 4 × 4 sheets are only needed to repack the art. Use the Godot console from the repository root.

```powershell
godot --headless --path . -s res://tools/pack_portraits.gd -- C:/path/to/korea_0.png korea 0
godot --headless --path . -s res://tools/portrait_sheet.gd -- out=C:/path/to/sheet.png
godot --headless --path . -s res://tests/portrait_test.gd
```

The final argument to the packer is 0 for the first two periods or 2 for the last two. The contact sheet groups Korea, China and Japan in chronological order. Supply an optional seed=4242 to preview fabric variants and ageing.
