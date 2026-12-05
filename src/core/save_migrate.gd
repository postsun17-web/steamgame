class_name SaveMigrate
extends RefCounted
## Brings a save dictionary written by an older build up to the current layout.
## Each step upgrades exactly one version so old saves keep working after updates.


static func upgrade(d: Dictionary) -> Dictionary:
	var v: int = d.get("version", 1)
	# Example for the next format change:
	# if v == 1:
	#     d["new_field"] = default_value
	#     v = 2
	d["version"] = v
	return d
