class_name PhotoAlbum
## Photos taken with the photo camera (scripts/ui/photo_mode.gd): full-size PNGs
## in user://photos/ (on Windows: %APPDATA%/Godot/app_userdata/Pelicarn/photos),
## newest last by name. Static helpers only; nothing here is shared in co-op.

const DIR := "user://photos"


## Saves a photo; returns its path ("" if it could not be written).
static func save(img: Image) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var t := Time.get_datetime_dict_from_system()
	var base := "pelicarn_%04d-%02d-%02d_%02d%02d%02d" % [t.year, t.month, t.day, t.hour, t.minute, t.second]
	var path := "%s/%s.png" % [DIR, base]
	var n := 2
	while FileAccess.file_exists(path):
		path = "%s/%s_%d.png" % [DIR, base, n]
		n += 1
	return path if img.save_png(path) == OK else ""


## Every photo, oldest first.
static func list() -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(DIR)
	if d == null:
		return out
	var names := Array(d.get_files())
	names.sort()
	for f in names:
		if str(f).ends_with(".png"):
			out.append("%s/%s" % [DIR, f])
	return out


static func count() -> int:
	return list().size()


static func newest() -> String:
	var all := list()
	return all[-1] if not all.is_empty() else ""


## A small JPEG of a photo, cropped to 16:9 (for a cabin frame).
static func thumbnail_jpg(img: Image, size: Vector2i) -> PackedByteArray:
	var im := img.duplicate() as Image
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGB8)
	var want := float(size.x) / float(size.y)
	var w := im.get_width()
	var h := im.get_height()
	if float(w) / float(h) > want:
		var cw := int(h * want)
		im = im.get_region(Rect2i((w - cw) / 2, 0, cw, h))
	else:
		var ch := int(w / want)
		im = im.get_region(Rect2i(0, (h - ch) / 2, w, ch))
	im.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	return im.save_jpg_to_buffer(0.8)
