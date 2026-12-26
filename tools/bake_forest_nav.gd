extends SceneTree

func _initialize():
	var output=OS.get_cmdline_user_args()[0]
	for key in ["forest_night","pine_pass"]:
		var source=FileAccess.get_file_as_string("res://examples/"+key+".json")
		var map=preload("res://map_data.gd").new()
		map.set_meta("forest_rocks",true)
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
