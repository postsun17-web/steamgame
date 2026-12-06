# Portrait plates

Each of the twelve settings has two Godot Image resources with eight 160 × 192 portraits apiece. The 192 fictional sitters were generated for Naru with OpenAI image generation, cropped, resampled and colour-quantized for the game. No game screenshot or third-party portrait is embedded.

Each lossless RGB atlas has four columns and two rows in reading order. The original atlas holds officer IDs 0–7 and the matching _extra atlas holds IDs 8–15. Keep this order stable for saved games. Within each atlas the second row starts with two women and ends with two ceremonial portraits. Keep the corresponding eye, brow and mouth landmarks in src/view/face_*.gd synchronized with any art changes. Expressions are applied at runtime.

The game loads packed images directly. Only repacking requires the original paired-period 4 × 4 sheets. Run from the repository root. Use 0 for the first two periods or 2 for the last two. Omit the final extra argument only when rebuilding the original atlases from the original sheets.

```powershell
godot --headless --path . -s res://tools/pack_portraits.gd -- C:/path/to/extra/korea_0.png korea 0 extra
godot --headless --path . -s res://tools/portrait_sheet.gd -- cols=8-15 out=C:/path/to/sheet.png
godot --headless --path . -s res://tests/portrait_test.gd
godot --headless --path . -s res://tests/expression_test.gd
```

Omit cols to show all sixteen sitters per setting. Supply seed=4242 to preview fabric, complexion and ageing variations.
