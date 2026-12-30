extends Node
## Loads every modelled mesh by name and gives it the shared painted material.
var meshes := {}
var scenes := {}
var painted: ShaderMaterial
var foliage := {}
var noise: Texture2D

func _enter_tree() -> void:
	noise = load("res://assets/tex/noise.png")
	painted = ShaderMaterial.new()
	painted.shader = load("res://shaders/painted.gdshader")
	painted.set_shader_parameter("detail_tex", tex_array(["plaster", "wood", "roof", "rock", "paving", "sand"]))
	painted.set_shader_parameter("noise_tex", noise)
	for set_name in ["weapons", "gear", "arch", "props", "nature", "landmarks"]:
		var path := "res://assets/models/%s.glb" % set_name
		if not ResourceLoader.exists(path): continue
		var root: Node = load(path).instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = n.mesh
			for i in m.get_surface_count():
				var mat_name: String = m.surface_get_material(i).resource_name if m.surface_get_material(i) else "painted"
				m.surface_set_material(i, material_for(mat_name))
			meshes[String(n.name)] = m
		root.free()

func material_for(id: String) -> Material:
	if not id.begins_with("leaf"): return painted
	if not foliage.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/foliage.gdshader")
		m.set_shader_parameter("leaf_tex", load("res://assets/tex/%s.png" % id))
		m.set_shader_parameter("noise_tex", noise)
		foliage[id] = m
	return foliage[id]

func tex_array(names: Array) -> Texture2DArray:
	var imgs: Array[Image] = []
	for n in names:
		var im: Image = load("res://assets/tex/%s.png" % n).get_image()
		if im.is_compressed(): im.decompress()
		im.convert(Image.FORMAT_RGB8)
		im.generate_mipmaps()
		imgs.append(im)
	var t := Texture2DArray.new()
	t.create_from_images(imgs)
	return t

func mesh(id: String) -> Mesh:
	if not meshes.has(id): push_error("Missing mesh: " + id)
	return meshes.get(id)

func inst(id: String, tint := Color.WHITE, tint_b := Color.WHITE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh(id)
	if tint != Color.WHITE: m.set_instance_shader_parameter("tint_a", tint)
	if tint_b != Color.WHITE: m.set_instance_shader_parameter("tint_b", tint_b)
	return m
