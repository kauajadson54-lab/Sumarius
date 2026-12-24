extends RefCounted
## Construtores procedurais simples (caixas, cilindros, esferas, cones)
## para montar o mundo aberto sem assets externos.

static func material(cor: Color, emissao: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 0.85
	if emissao > 0.0:
		m.emission_enabled = true
		m.emission = cor
		m.emission_energy_multiplier = emissao
	return m

static func caixa(pai: Node3D, pos: Vector3, tamanho: Vector3, cor: Color, colisao: bool = false, emissao: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = tamanho
	mesh.material = material(cor, emissao)
	mi.mesh = mesh
	mi.position = pos
	pai.add_child(mi)
	if colisao:
		var corpo := StaticBody3D.new()
		var forma := CollisionShape3D.new()
		var caixa_forma := BoxShape3D.new()
		caixa_forma.size = tamanho
		forma.shape = caixa_forma
		corpo.position = pos
		corpo.add_child(forma)
		pai.add_child(corpo)
	return mi

static func cilindro(pai: Node3D, pos: Vector3, raio: float, altura: float, cor: Color, colisao: bool = false, emissao: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = raio
	mesh.bottom_radius = raio
	mesh.height = altura
	mesh.radial_segments = 14
	mesh.material = material(cor, emissao)
	mi.mesh = mesh
	mi.position = pos
	pai.add_child(mi)
	if colisao:
		var corpo := StaticBody3D.new()
		var forma := CollisionShape3D.new()
		var cil := CylinderShape3D.new()
		cil.radius = raio
		cil.height = altura
		forma.shape = cil
		corpo.position = pos
		corpo.add_child(forma)
		pai.add_child(corpo)
	return mi

static func cone(pai: Node3D, pos: Vector3, raio: float, altura: float, cor: Color, emissao: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.02
	mesh.bottom_radius = raio
	mesh.height = altura
	mesh.radial_segments = 12
	mesh.material = material(cor, emissao)
	mi.mesh = mesh
	mi.position = pos
	pai.add_child(mi)
	return mi

static func esfera(pai: Node3D, pos: Vector3, raio: float, cor: Color, emissao: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = raio
	mesh.height = raio * 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	mesh.material = material(cor, emissao)
	mi.mesh = mesh
	mi.position = pos
	pai.add_child(mi)
	return mi

static func rotulo(pai: Node3D, pos: Vector3, texto: String, cor: Color = Color.WHITE, tamanho: int = 96) -> Label3D:
	var l := Label3D.new()
	l.text = texto
	l.font_size = tamanho
	l.modulate = cor
	l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	pai.add_child(l)
	return l

static func arvore(pai: Node3D, pos: Vector3, escala: float = 1.0) -> void:
	cilindro(pai, pos + Vector3(0, 1.2 * escala, 0), 0.28 * escala, 2.4 * escala, Color(0.35, 0.23, 0.14), true)
	cone(pai, pos + Vector3(0, 3.6 * escala, 0), 1.7 * escala, 3.4 * escala, Color(0.13, 0.38, 0.2))
	cone(pai, pos + Vector3(0, 5.2 * escala, 0), 1.2 * escala, 2.6 * escala, Color(0.17, 0.48, 0.25))

static func torre(pai: Node3D, pos: Vector3, altura: float, cor_pedra: Color, cor_telhado: Color) -> void:
	cilindro(pai, pos + Vector3(0, altura * 0.5, 0), 3.2, altura, cor_pedra, true)
	cone(pai, pos + Vector3(0, altura + 2.2, 0), 4.0, 4.6, cor_telhado)
	esfera(pai, pos + Vector3(0, altura + 4.8, 0), 0.45, Color(1, 0.85, 0.4), 1.6)
	for i in 4:
		var ang := float(i) * PI * 0.5 + 0.4
		var janela := Vector3(sin(ang) * 3.25, altura * 0.68, cos(ang) * 3.25)
		caixa(pai, pos + janela, Vector3(0.7, 1.2, 0.15), Color(1, 0.8, 0.45), false, 1.8)

static func castelo(pai: Node3D, centro: Vector3, cor_pedra: Color, cor_telhado: Color, escala: float = 1.0) -> void:
	var s := escala
	caixa(pai, centro + Vector3(0, 4.5 * s, 0), Vector3(16, 9, 12) * s, cor_pedra, true)
	cone(pai, centro + Vector3(0, 11.5 * s, 0), 9.5 * s, 5.0 * s, cor_telhado)
	for dx in [-8.5, 8.5]:
		for dz in [-6.5, 6.5]:
			torre(pai, centro + Vector3(dx, 0, dz) * s, 13.0 * s, cor_pedra, cor_telhado)
	# Porta e janelas acesas
	caixa(pai, centro + Vector3(0, 2.2 * s, 6.1 * s), Vector3(3, 4.4, 0.3) * s, Color(0.25, 0.16, 0.1))
	for i in 5:
		caixa(pai, centro + Vector3(-6.0 + float(i) * 3.0, 6.5, 6.1) * s, Vector3(1.1, 1.7, 0.2) * s, Color(1, 0.82, 0.45), false, 1.8)

static func portao(pai: Node3D, pos: Vector3, cor: Color) -> MeshInstance3D:
	# Devolve a viga superior (muda de cor ao conquistar a área).
	caixa(pai, pos + Vector3(-3.4, 3.0, 0), Vector3(1.1, 6.0, 1.1), Color(0.45, 0.45, 0.5), true)
	caixa(pai, pos + Vector3(3.4, 3.0, 0), Vector3(1.1, 6.0, 1.1), Color(0.45, 0.45, 0.5), true)
	var viga := caixa(pai, pos + Vector3(0, 6.4, 0), Vector3(8.2, 1.1, 1.2), cor, false, 0.7)
	esfera(pai, pos + Vector3(0, 7.6, 0), 0.7, cor, 2.0)
	return viga

static func luz(pai: Node3D, pos: Vector3, cor: Color, energia: float = 1.4, alcance: float = 14.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = cor
	l.light_energy = energia
	l.omni_range = alcance
	pai.add_child(l)
	return l
