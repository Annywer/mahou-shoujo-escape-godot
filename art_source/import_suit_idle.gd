extends SceneTree

func _initialize() -> void:
	for side in ["Front","Back"]:
		var values = FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0].path_join(side + ".bin")).to_float32_array()
		var n = 64 * 384 * 4
		assert(values.size()==n+421*4)
		var encoded = PackedByteArray()
		encoded.resize(n)
		for i in n:
			var v = roundi(values[i] * (4.0 if i < 64*320*4 else 12.0)) + 128
			assert(v >= 0 and v < 256)
			encoded[i]=v
		var tex = ImageTexture.create_from_image(Image.create_from_data(64,384,false,Image.FORMAT_RGBA8,encoded))
		var track = PackedVector4Array()
		for i in range(n,values.size(),4):
			track.append(Vector4(values[i],values[i+1],values[i+2],values[i+3]))
		if side=="Front": tex.set_meta("idle",track)
		var e = ResourceSaver.save(tex, "res://factory/art/suit_"+side.to_lower()+"_field.res",ResourceSaver.FLAG_COMPRESS)
		assert(e == OK)
		print(side, " suit idle baked")
	quit()
