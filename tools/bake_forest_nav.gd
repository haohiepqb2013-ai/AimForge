extends SceneTree

func _initialize():
	var output=OS.get_cmdline_user_args()[0]
	var library=preload("res://map_library.gd")
	var keys=OS.get_cmdline_user_args().slice(1)
	if keys.is_empty():keys=["forest_night","pine_pass","depot_east"]
	for key in keys:
		var source=library.mission_source(key)
		var map=preload("res://map_data.gd").new()
		if key in ["forest_night","pine_pass"]:map.set_meta("forest_rocks",true)
		if key=="forest_night":map.set_meta("west_container",true)
		var error=map.validate(source)
		if error!="":
			push_error(error)
			quit(1)
			return
		var graph=map.terrain.graph
		var ids=graph.get_point_ids()
		var points=PackedVector3Array()
		var connections=PackedInt32Array()
		for id in ids:
			points.append(graph.get_point_position(id))
			for other in graph.get_point_connections(id):
				if other>id:connections.append_array(PackedInt32Array([id,other]))
		var file=FileAccess.open_compressed(output.path_join(key+".afnav"),FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
		if not file:
			quit(2)
			return
		file.store_var(["AFNAV1",source.sha256_text(),ids,points,connections])
		file.close()
		print("BAKED ",key," points=",ids.size()," edges=",connections.size()/2)
	quit()
