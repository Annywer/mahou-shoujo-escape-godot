extends SceneTree

# -- <model portrait.png> <bound variation.png> <output.png>
# The lower half of this atlas is unused. Store just the two replacement regions
# there, on the same texel grid as the animated leg so they share its UVs.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var atlas := Image.load_from_file(args[0])
	var variant := Image.load_from_file(args[1])
	assert(atlas.get_size() == Vector2i(2048,4096) and variant.get_size() == Vector2i(1432,2152))
	assert(atlas.get_used_rect().end.y < 2208)
	atlas.convert(Image.FORMAT_RGBA8)
	for y in range(16, 360):
		for x in range(968, 1312):
			var at := Vector2i(x+8,y+8)
			var color := variant.get_pixel(x,y)
			var base := atlas.get_pixelv(at)
			# Keep the rig's alpha along the silhouette. The submitted drawing has white paper.
			if color.r > 0.94 and color.g > 0.94 and color.b > 0.94:
				color = base
			elif base.a < 1.0 and base.a > 0.0:
				color = (color - Color.WHITE * (1.0 - base.a)) / base.a
			color.a = base.a
			atlas.set_pixelv(at + Vector2i(0,2208), color)
	quit(atlas.save_png(args[2]))
