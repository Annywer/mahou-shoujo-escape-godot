# Run with Godot --script res://art_source/bake_room_sprites.gd after importing the GLBs.
extends SceneTree

func _initialize() -> void:
	bake.call_deferred()

func bake() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
	var targets := {}
	for id in plan.furniture_sizes:
		var dims: Array = plan.furniture_sizes[id]
		targets["furniture/"+id] = Vector2i(dims[0],dims[1])*4
	targets.merge({"rack":Vector2i(102,50),"divider":Vector2i(104,42),"cart":Vector2i(108,56),"service":Vector2i(108,64)})
	var view := preload("res://factory/exhibit_view.gd").new()
	root.add_child(view)
	view.size = Vector2(620,620)
	await process_frame
	for key: String in targets:
		var asset := load("res://pixel_top/models/"+key.get_file()+".glb") as PackedScene
		assert(asset)
		view.show_model(asset,false,true)
		await process_frame
		await RenderingServer.frame_post_draw
		var render := view.viewport.get_texture().get_image()
		var bounds := render.get_used_rect()
		assert(bounds.has_area() and bounds.position.x > 0 and bounds.position.y > 0)
		var dims: Vector2i = targets[key]
		var face := render.get_region(bounds)
		face.resize(dims.x-2,dims.y-2,Image.INTERPOLATE_NEAREST)
		# The outline is part of the silhouette. It never extends past the footprint.
		var sprite := Image.create_empty(dims.x,dims.y,false,Image.FORMAT_RGBA8)
		for x in face.get_width():
			for y in face.get_height():
				if face.get_pixel(x,y).a > .5:
					sprite.fill_rect(Rect2i(x,y,3,3),Color("#1c2b36"))
		sprite.blend_rect(face,Rect2i(Vector2i.ZERO,face.get_size()),Vector2i.ONE)
		var err := sprite.save_png("res://pixel_top/"+key+".png")
		assert(err == OK)
	print("Overhead sprites rendered: ",targets.size())
	quit()
