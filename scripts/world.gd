extends RefCounted
## Construtores procedurais do Sumarius (OpenGL ES 3.0 / Compatibility).
## Materiais PBR com texturas de alta resolução geradas por código
## (assets/textures/, 2048px + normal maps), personagem humano articulado
## e refinado, inimigos, chefe, construções e vegetação em MultiMesh.

static var _cache_materiais := {}
## Luzes de lanterna registradas para o ciclo dia/noite acender à noite.
static var luzes_lanterna: Array = []

# ============================================================ MATERIAIS / TEXTURAS
static func material(cor: Color, emissao: float = 0.0, rugosidade: float = 0.85, metalico: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugosidade
	m.metallic = metalico
	if emissao > 0.0:
		m.emission_enabled = true
		m.emission = Color(cor.r, cor.g, cor.b)
		m.emission_energy_multiplier = emissao
	if cor.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static func _textura_ruido(cor_a: Color, cor_b: Color, frequencia: float, semente: int) -> NoiseTexture2D:
	var ruido := FastNoiseLite.new()
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = frequencia
	ruido.fractal_octaves = 4
	ruido.seed = semente
	var gradiente := Gradient.new()
	gradiente.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradiente.colors = PackedColorArray([cor_a, cor_a.lerp(cor_b, 0.55), cor_b])
	var textura := NoiseTexture2D.new()
	textura.width = 256
	textura.height = 256
	textura.seamless = true
	textura.noise = ruido
	textura.color_ramp = gradiente
	return textura

static func _material_texturizado(chave: String, cor_a: Color, cor_b: Color, frequencia: float, semente: int, escala_uv: float, rugosidade: float) -> StandardMaterial3D:
	if _cache_materiais.has(chave):
		return _cache_materiais[chave]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _textura_ruido(cor_a, cor_b, frequencia, semente)
	m.uv1_scale = Vector3(escala_uv, escala_uv, escala_uv)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = rugosidade
	_cache_materiais[chave] = m
	return m

## Material PBR a partir das texturas de alta resolução de assets/textures/.
## Se o asset não existir (ex.: clone parcial), cai para ruído procedural.
static func _material_asset(chave: String, arquivo: String, tinta: Color, escala_uv: float, rugosidade: float, arquivo_normal: String = "", metalico: float = 0.0) -> StandardMaterial3D:
	if _cache_materiais.has(chave):
		return _cache_materiais[chave]
	var caminho := "res://assets/textures/" + arquivo
	if not ResourceLoader.exists(caminho):
		return _material_texturizado(chave, tinta.darkened(0.35), tinta.lightened(0.25), 0.12, 41, escala_uv, rugosidade)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(caminho)
	m.albedo_color = tinta
	m.uv1_scale = Vector3(escala_uv, escala_uv, escala_uv)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = rugosidade
	m.metallic = metalico
	if arquivo_normal != "":
		var caminho_normal := "res://assets/textures/" + arquivo_normal
		if ResourceLoader.exists(caminho_normal):
			m.normal_enabled = true
			m.normal_texture = load(caminho_normal)
			m.normal_scale = 0.85
	_cache_materiais[chave] = m
	return m

static func _tinta(cor: Color, forca: float = 0.45) -> Color:
	# A textura já tem cor própria; a tinta só diferencia regiões/tons.
	return Color.WHITE.lerp(cor, forca).lightened(0.18)

static func mat_pedra(cor: Color = Color(0.62, 0.6, 0.56)) -> StandardMaterial3D:
	return _material_asset("pedra_" + cor.to_html(), "pedra_castelo.png", _tinta(cor), 2.2, 0.92, "pedra_castelo_n.png")

static func mat_tijolo(cor: Color = Color(0.72, 0.36, 0.26)) -> StandardMaterial3D:
	return _material_asset("tijolo_" + cor.to_html(), "tijolo.png", _tinta(cor, 0.3), 2.4, 0.9, "tijolo_n.png")

static func mat_marmore(cor: Color = Color(0.94, 0.92, 0.88)) -> StandardMaterial3D:
	return _material_asset("marmore_" + cor.to_html(), "marmore.png", _tinta(cor, 0.25), 1.8, 0.32, "marmore_n.png")

static func mat_madeira(cor: Color = Color(0.45, 0.3, 0.17)) -> StandardMaterial3D:
	return _material_asset("madeira_" + cor.to_html(), "madeira.png", _tinta(cor, 0.4), 1.6, 0.8, "madeira_n.png")

static func mat_casca(cor: Color = Color(0.42, 0.3, 0.2)) -> StandardMaterial3D:
	return _material_asset("casca_" + cor.to_html(), "casca_arvore.png", _tinta(cor, 0.35), 1.4, 0.95, "casca_arvore_n.png")

static func mat_telha(cor: Color = Color(0.55, 0.27, 0.16)) -> StandardMaterial3D:
	return _material_asset("telha_" + cor.to_html(), "telha.png", _tinta(cor, 0.5), 3.0, 0.88, "telha_n.png")

static func mat_palha() -> StandardMaterial3D:
	return _material_asset("palha", "palha.png", Color.WHITE, 2.6, 0.95)

static func mat_grama() -> StandardMaterial3D:
	return _material_asset("grama", "grama.png", Color.WHITE, 60.0, 0.95, "grama_n.png")

static func mat_caminho() -> StandardMaterial3D:
	return _material_asset("caminho", "caminho_terra.png", Color.WHITE, 7.0, 0.94)

static func mat_areia() -> StandardMaterial3D:
	return _material_asset("areia", "areia.png", Color.WHITE, 9.0, 0.96)

static func mat_neve() -> StandardMaterial3D:
	return _material_asset("neve", "neve.png", Color.WHITE, 10.0, 0.55)

static func mat_rocha(cor: Color = Color(0.46, 0.47, 0.5)) -> StandardMaterial3D:
	return _material_asset("rocha_" + cor.to_html(), "rocha_montanha.png", _tinta(cor, 0.35), 3.2, 0.94, "rocha_montanha_n.png")

static func mat_folhagem(cor: Color) -> StandardMaterial3D:
	return _material_asset("folha_" + cor.to_html(), "folhagem.png", _tinta(cor, 0.55), 2.6, 0.9)

static func mat_tecido(cor: Color) -> StandardMaterial3D:
	return _material_asset("tecido_" + cor.to_html(), "tecido_tunica.png", _tinta(cor, 0.72), 1.6, 0.82)

static func mat_couro(cor: Color = Color(0.42, 0.27, 0.16)) -> StandardMaterial3D:
	return _material_asset("couro_" + cor.to_html(), "couro.png", _tinta(cor, 0.4), 1.5, 0.72, "couro_n.png")

static func mat_metal(cor: Color = Color(0.55, 0.57, 0.62)) -> StandardMaterial3D:
	return _material_asset("metal_" + cor.to_html(), "metal_forja.png", _tinta(cor, 0.35), 1.8, 0.38, "metal_forja_n.png", 0.85)

static func mat_lava() -> StandardMaterial3D:
	if _cache_materiais.has("lava"):
		return _cache_materiais["lava"]
	var m := _material_asset("lava_base", "lava.png", Color.WHITE, 3.0, 0.6)
	m.emission_enabled = true
	m.emission = Color(1, 0.45, 0.12)
	m.emission_energy_multiplier = 1.6
	if ResourceLoader.exists("res://assets/textures/lava.png"):
		m.emission_texture = load("res://assets/textures/lava.png")
	_cache_materiais["lava"] = m
	return m

static func mat_pele(cor: Color) -> StandardMaterial3D:
	return _material_asset("pele_" + cor.to_html(), "pele.png", _tinta(cor, 0.55), 1.2, 0.55)

static func mat_cristal(cor: Color = Color(0.62, 0.45, 1)) -> StandardMaterial3D:
	var m := _material_asset("cristal_" + cor.to_html(), "cristal.png", _tinta(cor, 0.5), 1.4, 0.18)
	m.emission_enabled = true
	m.emission = cor
	m.emission_energy_multiplier = 0.85
	return m

static func mat_pergaminho() -> StandardMaterial3D:
	return _material_asset("pergaminho", "pergaminho.png", Color.WHITE, 1.0, 0.9)

static func mat_agua() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _textura_ruido(Color(0.05, 0.25, 0.45, 0.82), Color(0.25, 0.6, 0.85, 0.82), 0.08, 123)
	m.uv1_scale = Vector3(6, 6, 6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.12
	m.metallic = 0.35
	m.metallic_specular = 0.9
	return m

## Água com shader: ondas senoidais, espuma nas cristas e brilho especular.
static func mat_agua_shader(cor_profunda: Color = Color(0.04, 0.22, 0.42), cor_rasa: Color = Color(0.3, 0.65, 0.85)) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_alpha_prepass, specular_schlick_ggx;
uniform vec4 cor_profunda : source_color = vec4(0.04, 0.22, 0.42, 0.88);
uniform vec4 cor_rasa : source_color = vec4(0.3, 0.65, 0.85, 0.88);
uniform float velocidade = 1.0;
void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.55 + TIME * 1.7 * velocidade) * 0.06
		+ cos(VERTEX.z * 0.7 + TIME * 1.3 * velocidade) * 0.06;
}
void fragment() {
	float onda = sin(UV.x * 90.0 + TIME * 2.2 * velocidade) * sin(UV.y * 80.0 - TIME * 1.8 * velocidade);
	float onda2 = sin((UV.x + UV.y) * 140.0 - TIME * 3.1 * velocidade);
	float mistura = clamp(0.5 + onda * 0.35 + onda2 * 0.18, 0.0, 1.0);
	vec3 cor = mix(cor_profunda.rgb, cor_rasa.rgb, mistura);
	float espuma = smoothstep(0.86, 0.99, onda * 0.5 + onda2 * 0.5 + 0.5);
	cor = mix(cor, vec3(0.95, 0.99, 1.0), espuma * 0.55);
	ALBEDO = cor;
	ALPHA = 0.88;
	ROUGHNESS = 0.08;
	METALLIC = 0.25;
	SPECULAR = 0.9;
	NORMAL_MAP = vec3(onda * 0.12, onda2 * 0.12, 1.0);
	EMISSION = cor_rasa.rgb * 0.06;
}
"""
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("cor_profunda", cor_profunda)
	m.set_shader_parameter("cor_rasa", cor_rasa)
	return m

## Aura mágica com fresnel (contorno brilhante ao redor do personagem).
static func mat_aura_shader(cor: Color) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec4 cor_aura : source_color = vec4(1.0, 0.85, 0.45, 1.0);
void fragment() {
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.4);
	float pulso = 0.75 + 0.25 * sin(TIME * 3.0 + UV.y * 12.0);
	ALBEDO = cor_aura.rgb;
	ALPHA = fresnel * 0.55 * pulso;
	EMISSION = cor_aura.rgb * fresnel * 1.6;
}
"""
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("cor_aura", cor)
	return m

# ============================================================ PRIMITIVAS
static func _instancia(pai: Node3D, mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	pai.add_child(mi)
	return mi

static func _colisao_caixa(pai: Node3D, pos: Vector3, tamanho: Vector3) -> void:
	var corpo := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caixa_forma := BoxShape3D.new()
	caixa_forma.size = tamanho
	forma.shape = caixa_forma
	corpo.position = pos
	corpo.add_child(forma)
	pai.add_child(corpo)

static func caixa(pai: Node3D, pos: Vector3, tamanho: Vector3, cor: Color, colisao: bool = false, emissao: float = 0.0, mat: Material = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = tamanho
	mesh.material = mat if mat != null else material(cor, emissao)
	var mi := _instancia(pai, mesh, pos)
	if colisao:
		_colisao_caixa(pai, pos, tamanho)
	return mi

static func cilindro(pai: Node3D, pos: Vector3, raio: float, altura: float, cor: Color, colisao: bool = false, emissao: float = 0.0, mat: Material = null, raio_topo: float = -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = raio if raio_topo < 0.0 else raio_topo
	mesh.bottom_radius = raio
	mesh.height = altura
	mesh.radial_segments = 18
	mesh.material = mat if mat != null else material(cor, emissao)
	var mi := _instancia(pai, mesh, pos)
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

static func cone(pai: Node3D, pos: Vector3, raio: float, altura: float, cor: Color, emissao: float = 0.0, mat: Material = null, segmentos: int = 18) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.02
	mesh.bottom_radius = raio
	mesh.height = altura
	mesh.radial_segments = segmentos
	mesh.material = mat if mat != null else material(cor, emissao)
	return _instancia(pai, mesh, pos)

static func esfera(pai: Node3D, pos: Vector3, raio: float, cor: Color, emissao: float = 0.0, mat: Material = null) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = raio
	mesh.height = raio * 2.0
	mesh.radial_segments = 20
	mesh.rings = 12
	mesh.material = mat if mat != null else material(cor, emissao, 0.65)
	return _instancia(pai, mesh, pos)

static func capsula(pai: Node3D, pos: Vector3, raio: float, altura: float, cor: Color, mat: Material = null) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = raio
	mesh.height = altura
	mesh.radial_segments = 14
	mesh.material = mat if mat != null else material(cor, 0.0, 0.7)
	return _instancia(pai, mesh, pos)

static func torus(pai: Node3D, pos: Vector3, raio_interno: float, raio_externo: float, cor: Color, emissao: float = 0.0, mat: Material = null) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = raio_interno
	mesh.outer_radius = raio_externo
	mesh.rings = 20
	mesh.ring_segments = 10
	mesh.material = mat if mat != null else material(cor, emissao, 0.45, 0.35)
	var mi := _instancia(pai, mesh, pos)
	mi.rotation_degrees = Vector3(90, 0, 0)
	return mi

static func no(pai: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	pai.add_child(n)
	return n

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

static func luz(pai: Node3D, pos: Vector3, cor: Color, energia: float = 1.4, alcance: float = 14.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = cor
	l.light_energy = energia
	l.omni_range = alcance
	pai.add_child(l)
	return l

static func particulas(pai: Node3D, pos: Vector3, cor: Color, quantidade: int = 24, raio: float = 1.2, velocidade: float = 1.6, vida: float = 1.6, tamanho: float = 0.07, unico: bool = false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = quantidade
	p.lifetime = vida
	p.one_shot = unico
	p.explosiveness = 0.9 if unico else 0.0
	p.randomness = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = raio
	p.direction = Vector3(0, 1, 0)
	p.spread = 55.0
	p.gravity = Vector3(0, 0.55, 0)
	p.initial_velocity_min = velocidade * 0.4
	p.initial_velocity_max = velocidade
	p.damping_min = 0.4
	p.damping_max = 1.0
	p.scale_amount_min = tamanho * 0.6
	p.scale_amount_max = tamanho * 1.5
	p.color = cor
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 6
	mesh.material = material(cor, 2.2, 0.4)
	p.mesh = mesh
	pai.add_child(p)
	if unico:
		p.emitting = true
	return p

# ============================================================ PERSONAGEM HUMANO
## Modelo humano articulado (~1,9 un. antes da escala). Devolve as partes
## para animação procedural: ombros, cotovelos, quadris, cabeça e capa.
static func humano(pai: Node3D, cor_tunica: Color, cor_capa: Color, cor_cabelo: Color = Color(0.23, 0.14, 0.08), pele: Color = Color(0.93, 0.72, 0.55)) -> Dictionary:
	var raiz := no(pai, Vector3.ZERO)
	var mat_pele := mat_pele(pele)
	var mat_tunica := mat_tecido(cor_tunica)
	var mat_capa := mat_tecido(cor_capa)
	var mat_cabelo := material(cor_cabelo, 0.0, 0.75)
	var mat_ouro := mat_metal(Color(0.95, 0.75, 0.3))
	var mat_couro := mat_couro(Color(0.36, 0.23, 0.13))
	# --- Pernas (quadril -> coxa -> canela -> bota) ---
	var pernas := {}
	for lado in [-1.0, 1.0]:
		var quadril := no(raiz, Vector3(0.17 * lado, 0.98, 0))
		capsula(quadril, Vector3(0, -0.22, 0), 0.13, 0.52, Color(0.22, 0.2, 0.28), mat_tecido(Color(0.22, 0.2, 0.28)))
		var joelho := no(quadril, Vector3(0, -0.46, 0))
		capsula(joelho, Vector3(0, -0.2, 0), 0.105, 0.46, Color(0.3, 0.2, 0.13), mat_couro)
		caixa(joelho, Vector3(0, -0.46, 0.09), Vector3(0.17, 0.11, 0.34), Color(0.24, 0.15, 0.09), false, 0, mat_couro)
		caixa(joelho, Vector3(0, -0.4, 0.02), Vector3(0.19, 0.07, 0.22), Color(0.95, 0.75, 0.3), false, 0, mat_ouro)
		pernas["dir" if lado > 0.0 else "esq"] = quadril
		pernas[("joelho_dir" if lado > 0.0 else "joelho_esq")] = joelho
	# --- Tronco: túnica, cinto, faixa, gola e emblema ---
	var tronco := no(raiz, Vector3(0, 0.98, 0))
	var saia := cilindro(tronco, Vector3(0, 0.1, 0), 0.36, 0.42, cor_tunica, false, 0, mat_tunica, 0.27)
	saia.scale = Vector3(1, 1, 0.82)
	var peito := capsula(tronco, Vector3(0, 0.48, 0), 0.3, 0.78, cor_tunica, mat_tunica)
	peito.scale = Vector3(1.18, 1, 0.8)
	torus(tronco, Vector3(0, 0.3, 0), 0.27, 0.34, Color(0.32, 0.2, 0.11), 0, mat_couro)
	caixa(tronco, Vector3(0, 0.3, 0.27), Vector3(0.16, 0.13, 0.05), Color(0.95, 0.75, 0.3), false, 0.2, mat_ouro)
	# Roupas em camadas: camisa clara no peito, colete aberto e bolsas no cinto
	var camisa := caixa(tronco, Vector3(0, 0.62, 0.21), Vector3(0.3, 0.52, 0.1), Color(0.93, 0.89, 0.8), false, 0, mat_tecido(Color(0.93, 0.89, 0.8)))
	camisa.rotation_degrees = Vector3(4, 0, 0)
	for lado_colete in [-1.0, 1.0]:
		var aba := caixa(tronco, Vector3(0.21 * lado_colete, 0.55, 0.2), Vector3(0.2, 0.62, 0.07), cor_capa, false, 0, mat_capa)
		aba.rotation_degrees = Vector3(3, -14 * lado_colete, 5 * lado_colete)
		caixa(tronco, Vector3(0.3 * lado_colete, 0.22, 0.16), Vector3(0.17, 0.22, 0.12), Color(0.4, 0.27, 0.15), false, 0, mat_couro)
		caixa(tronco, Vector3(0.3 * lado_colete, 0.35, 0.17), Vector3(0.19, 0.07, 0.13), Color(0.3, 0.19, 0.1), false, 0, mat_couro)
		esfera(tronco, Vector3(0.3 * lado_colete, 0.3, 0.24), 0.035, Color(0.95, 0.75, 0.3), 0.3, mat_ouro)
	# Frasco de poção pendurado no cinto
	cilindro(tronco, Vector3(-0.34, 0.12, 0.08), 0.055, 0.16, Color(0.4, 0.9, 0.55), false, 1.1)
	cilindro(tronco, Vector3(-0.34, 0.23, 0.08), 0.03, 0.07, Color(0.5, 0.36, 0.2), false, 0, mat_couro)
	var faixa := caixa(tronco, Vector3(0, 0.52, 0.22), Vector3(0.16, 0.72, 0.06), cor_capa, false, 0, mat_capa)
	faixa.rotation_degrees = Vector3(0, 0, 32)
	torus(tronco, Vector3(0, 0.82, 0), 0.16, 0.24, cor_capa, 0, mat_capa)
	esfera(tronco, Vector3(0, 0.66, 0.26), 0.085, Color(0.55, 0.85, 1), 1.8)
	torus(tronco, Vector3(0, 0.66, 0.25), 0.07, 0.105, Color(0.95, 0.75, 0.3), 0.2, mat_ouro).rotation_degrees = Vector3(0, 0, 0)
	# --- Capa atrás (pivô nos ombros, balança ao andar) ---
	var capa := no(raiz, Vector3(0, 1.78, -0.24))
	var pano := caixa(capa, Vector3(0, -0.62, -0.1), Vector3(0.72, 1.3, 0.07), cor_capa, false, 0, mat_capa)
	pano.rotation_degrees = Vector3(7, 0, 0)
	# Forro da capa em tom contrastante + broches nos ombros
	var forro := caixa(capa, Vector3(0, -0.64, -0.05), Vector3(0.64, 1.22, 0.03), cor_capa.lightened(0.45), false, 0, mat_tecido(cor_capa.lightened(0.45)))
	forro.rotation_degrees = Vector3(7, 0, 0)
	caixa(capa, Vector3(0, -1.24, -0.18), Vector3(0.74, 0.1, 0.08), Color(0.95, 0.75, 0.3), false, 0.15, mat_ouro)
	for lado_broche in [-1.0, 1.0]:
		esfera(raiz, Vector3(0.3 * lado_broche, 1.76, 0.24), 0.07, Color(0.95, 0.75, 0.3), 0.4, mat_ouro)
		esfera(raiz, Vector3(0.3 * lado_broche, 1.76, 0.3), 0.04, Color(0.75, 0.35, 0.9), 1.4)
	# --- Braços (ombro -> braço -> cotovelo -> antebraço -> mão) ---
	var bracos := {}
	for lado in [-1.0, 1.0]:
		var ombro := no(raiz, Vector3(0.42 * lado, 1.68, 0))
		esfera(ombro, Vector3(0.03 * lado, 0.02, 0), 0.17, cor_tunica, 0, mat_tunica)
		torus(ombro, Vector3(0.05 * lado, -0.06, 0), 0.1, 0.155, Color(0.95, 0.75, 0.3), 0.15, mat_ouro)
		capsula(ombro, Vector3(0.04 * lado, -0.24, 0), 0.115, 0.44, cor_tunica, mat_tunica)
		var cotovelo := no(ombro, Vector3(0.05 * lado, -0.46, 0))
		capsula(cotovelo, Vector3(0, -0.19, 0), 0.095, 0.4, pele, mat_pele)
		# Punho de couro + mão com dedos articulados
		torus(cotovelo, Vector3(0, -0.34, 0), 0.075, 0.115, Color(0.36, 0.23, 0.13), 0, mat_couro)
		var mao := esfera(cotovelo, Vector3(0, -0.44, 0.02), 0.1, pele, 0, mat_pele)
		mao.scale = Vector3(0.92, 1.15, 0.6)
		for dedo in 4:
			var fx := -0.055 + float(dedo) * 0.037
			var comprimento := 0.13 - absf(float(dedo) - 1.5) * 0.018
			var falange := capsula(cotovelo, Vector3(fx, -0.44 - comprimento * 0.55, 0.045), 0.017, comprimento, pele, mat_pele)
			falange.rotation_degrees = Vector3(24, 0, (float(dedo) - 1.5) * 5.0)
		var polegar := capsula(cotovelo, Vector3(0.095 * lado, -0.47, 0.06), 0.02, 0.11, pele, mat_pele)
		polegar.rotation_degrees = Vector3(18, 0, 38 * lado)
		bracos["dir" if lado > 0.0 else "esq"] = ombro
		bracos[("cotovelo_dir" if lado > 0.0 else "cotovelo_esq")] = cotovelo
	# Varinha na mão direita + brilho na ponta
	var mao_dir: Node3D = bracos["cotovelo_dir"]
	var varinha := cilindro(mao_dir, Vector3(0, -0.52, 0.22), 0.028, 0.62, Color(0.35, 0.22, 0.12), false, 0, mat_madeira(Color(0.35, 0.22, 0.12)), 0.012)
	varinha.rotation_degrees = Vector3(68, 0, 0)
	# Cabo entalhado da varinha: anéis dourados, empunhadura de couro e gema
	var cabo := cilindro(mao_dir, Vector3(0, -0.46, 0.1), 0.042, 0.2, Color(0.3, 0.18, 0.1), false, 0, mat_couro)
	cabo.rotation_degrees = Vector3(68, 0, 0)
	for i_anel in 3:
		var anel := torus(mao_dir, Vector3(0, -0.5 + float(i_anel) * 0.035, 0.14 + float(i_anel) * 0.085), 0.03, 0.045, Color(0.95, 0.75, 0.3), 0.35, mat_ouro)
		anel.rotation_degrees = Vector3(22, 0, 0)
	esfera(mao_dir, Vector3(0, -0.43, 0.03), 0.045, Color(0.55, 0.85, 1), 1.8)
	var ponta := no(mao_dir, Vector3(0, -0.63, 0.5))
	esfera(ponta, Vector3.ZERO, 0.055, Color(1, 0.9, 0.55), 2.8)
	particulas(ponta, Vector3.ZERO, Color(1, 0.85, 0.45), 10, 0.08, 0.35, 0.9, 0.03)
	# --- Cabeça com rosto, cabelo e diadema ---
	var cabeca := no(raiz, Vector3(0, 1.86, 0))
	cilindro(cabeca, Vector3(0, -0.08, 0), 0.11, 0.22, pele, false, 0, mat_pele)
	var cranio := esfera(cabeca, Vector3(0, 0.16, 0), 0.24, pele, 0, mat_pele)
	cranio.scale = Vector3(0.92, 1.12, 0.98)
	esfera(cabeca, Vector3(-0.22, 0.14, 0), 0.065, pele, 0, mat_pele)
	esfera(cabeca, Vector3(0.22, 0.14, 0), 0.065, pele, 0, mat_pele)
	for lado in [-1.0, 1.0]:
		esfera(cabeca, Vector3(0.09 * lado, 0.2, 0.205), 0.045, Color(0.98, 0.98, 0.98), 0, material(Color(0.98, 0.98, 0.98), 0, 0.25))
		esfera(cabeca, Vector3(0.09 * lado, 0.2, 0.24), 0.026, Color(0.16, 0.3, 0.55), 0.4)
		esfera(cabeca, Vector3(0.09 * lado, 0.2, 0.262), 0.013, Color(0.05, 0.04, 0.05))
		var sobrancelha := caixa(cabeca, Vector3(0.09 * lado, 0.285, 0.215), Vector3(0.11, 0.025, 0.03), cor_cabelo, false, 0, mat_cabelo)
		sobrancelha.rotation_degrees = Vector3(0, 0, -8 * lado)
		# Cílios e brilho nos olhos
		var cilios := caixa(cabeca, Vector3(0.09 * lado, 0.248, 0.238), Vector3(0.1, 0.016, 0.02), Color(0.08, 0.06, 0.06))
		cilios.rotation_degrees = Vector3(-12, 0, -6 * lado)
		esfera(cabeca, Vector3(0.09 * lado + 0.014, 0.215, 0.272), 0.008, Color.WHITE, 1.6)
		# Orelha com detalhe interno
		esfera(cabeca, Vector3(0.235 * lado, 0.14, 0.01), 0.038, pele.darkened(0.12), 0, mat_pele)
		var bochecha := esfera(cabeca, Vector3(0.14 * lado, 0.08, 0.18), 0.055, Color(0.95, 0.6, 0.5), 0, material(Color(0.95, 0.6, 0.5, 0.55), 0, 0.7))
		bochecha.scale = Vector3(1, 0.7, 0.5)
	var nariz := cone(cabeca, Vector3(0, 0.12, 0.26), 0.04, 0.12, pele, 0, mat_pele)
	nariz.rotation_degrees = Vector3(95, 0, 0)
	caixa(cabeca, Vector3(0, 0.0, 0.215), Vector3(0.11, 0.028, 0.03), Color(0.62, 0.3, 0.28))
	var cabelo_topo := esfera(cabeca, Vector3(0, 0.3, -0.05), 0.255, cor_cabelo, 0, mat_cabelo)
	cabelo_topo.scale = Vector3(0.98, 0.92, 1.02)
	caixa(cabeca, Vector3(0, 0.36, 0.14), Vector3(0.4, 0.12, 0.18), cor_cabelo, false, 0, mat_cabelo).rotation_degrees = Vector3(-14, 0, 0)
	for lado in [-1.0, 1.0]:
		capsula(cabeca, Vector3(0.23 * lado, 0.02, -0.04), 0.075, 0.42, cor_cabelo, mat_cabelo)
	capsula(cabeca, Vector3(0, -0.02, -0.2), 0.16, 0.55, cor_cabelo, mat_cabelo)
	# Mechas de cabelo com volume e pontas irregulares
	var rng_cabelo := RandomNumberGenerator.new()
	rng_cabelo.seed = int(cor_cabelo.r * 997.0 + cor_tunica.g * 613.0) + 77
	for i_mecha in 14:
		var ang_mecha := rng_cabelo.randf_range(-2.6, 2.6)
		var pos_mecha := Vector3(sin(ang_mecha) * 0.21, rng_cabelo.randf_range(0.08, 0.34), cos(ang_mecha) * 0.2 - 0.04)
		if pos_mecha.z > 0.13 and pos_mecha.y < 0.26:
			pos_mecha.z = 0.13
		var mecha := capsula(cabeca, pos_mecha, rng_cabelo.randf_range(0.035, 0.055), rng_cabelo.randf_range(0.24, 0.44), cor_cabelo.lightened(rng_cabelo.randf_range(0.0, 0.18)), mat_cabelo)
		mecha.rotation_degrees = Vector3(rng_cabelo.randf_range(-16, 16), 0, rng_cabelo.randf_range(-20, 20))
	var diadema := torus(cabeca, Vector3(0, 0.34, 0.02), 0.2, 0.245, Color(0.95, 0.75, 0.3), 0.3, mat_ouro)
	diadema.rotation_degrees = Vector3(78, 0, 0)
	esfera(cabeca, Vector3(0, 0.38, 0.24), 0.045, Color(0.4, 0.8, 1), 2.0)
	return {
		"raiz": raiz, "tronco": tronco, "peito": peito, "cabeca": cabeca, "capa": capa,
		"ombro_dir": bracos["dir"], "ombro_esq": bracos["esq"],
		"cotovelo_dir": bracos["cotovelo_dir"], "cotovelo_esq": bracos["cotovelo_esq"],
		"perna_dir": pernas["dir"], "perna_esq": pernas["esq"],
		"joelho_dir": pernas["joelho_dir"], "joelho_esq": pernas["joelho_esq"],
		"ponta_varinha": ponta,
	}

# ============================================================ INIMIGOS (modelos)
static func mago_sombrio(pai: Node3D) -> Dictionary:
	var raiz := no(pai, Vector3.ZERO)
	var mat_robe := mat_tecido(Color(0.16, 0.1, 0.28))
	cone(raiz, Vector3(0, 1.15, 0), 0.85, 2.3, Color(0.16, 0.1, 0.28), 0, mat_robe)
	torus(raiz, Vector3(0, 1.55, 0), 0.34, 0.42, Color(0.55, 0.3, 0.9), 0.7)
	esfera(raiz, Vector3(0, 2.55, 0), 0.42, Color(0.1, 0.08, 0.14))
	cone(raiz, Vector3(0, 3.05, -0.08), 0.58, 1.15, Color(0.2, 0.12, 0.36), 0, mat_robe)
	esfera(raiz, Vector3(-0.16, 2.6, 0.36), 0.075, Color(0.75, 0.35, 1), 3.0)
	esfera(raiz, Vector3(0.16, 2.6, 0.36), 0.075, Color(0.75, 0.35, 1), 3.0)
	# Máscara ritualística, manto rasgado em tiras e garras
	var mascara := caixa(raiz, Vector3(0, 2.42, 0.34), Vector3(0.44, 0.52, 0.14), Color(0.82, 0.8, 0.76), false, 0, mat_marmore())
	mascara.rotation_degrees = Vector3(6, 0, 0)
	caixa(raiz, Vector3(0, 2.3, 0.43), Vector3(0.2, 0.05, 0.04), Color(0.15, 0.1, 0.2), false, 0.8)
	for i_tira in 7:
		var ang_tira := float(i_tira) / 7.0 * TAU
		var tira := cone(raiz, Vector3(sin(ang_tira) * 0.72, 0.42, cos(ang_tira) * 0.72), 0.17, 0.95, Color(0.13, 0.08, 0.24), 0, mat_robe)
		tira.rotation_degrees = Vector3(cos(ang_tira) * 14.0, 0, -sin(ang_tira) * 14.0)
	torus(raiz, Vector3(0, 2.95, 0.02), 0.3, 0.4, Color(0.6, 0.35, 0.95), 1.0)
	var braco := no(raiz, Vector3(0.62, 2.05, 0.1))
	capsula(braco, Vector3(0.12, -0.3, 0.1), 0.13, 0.75, Color(0.16, 0.1, 0.28), mat_robe).rotation_degrees = Vector3(-25, 0, -18)
	cilindro(braco, Vector3(0.3, 0.1, 0.35), 0.05, 2.5, Color(0.25, 0.16, 0.1), false, 0, mat_madeira(Color(0.25, 0.16, 0.1)))
	esfera(braco, Vector3(0.3, 1.45, 0.35), 0.2, Color(0.7, 0.35, 1), 2.8)
	particulas(braco, Vector3(0.3, 1.45, 0.35), Color(0.7, 0.4, 1), 12, 0.22, 0.5, 1.1, 0.045)
	capsula(raiz, Vector3(-0.68, 1.75, 0.05), 0.13, 0.8, Color(0.16, 0.1, 0.28), mat_robe).rotation_degrees = Vector3(0, 0, 22)
	particulas(raiz, Vector3(0, 0.5, 0), Color(0.5, 0.3, 0.9), 14, 0.8, 0.7, 1.6, 0.05)
	return {"raiz": raiz, "braco": braco}

static func golem(pai: Node3D) -> Dictionary:
	var raiz := no(pai, Vector3.ZERO)
	var pedra := mat_pedra(Color(0.45, 0.46, 0.48))
	for lado in [-1.0, 1.0]:
		caixa(raiz, Vector3(0.45 * lado, 0.55, 0), Vector3(0.55, 1.1, 0.6), Color(0.45, 0.46, 0.48), false, 0, pedra)
		caixa(raiz, Vector3(0.45 * lado, 0.12, 0.12), Vector3(0.65, 0.24, 0.9), Color(0.4, 0.4, 0.42), false, 0, pedra)
	var tronco := caixa(raiz, Vector3(0, 1.95, 0), Vector3(1.7, 1.6, 1.05), Color(0.5, 0.5, 0.52), false, 0, pedra)
	tronco.rotation_degrees = Vector3(3, 0, 0)
	esfera(raiz, Vector3(0, 2.05, 0.56), 0.3, Color(1, 0.5, 0.15), 2.6)
	torus(raiz, Vector3(0, 2.05, 0.55), 0.3, 0.4, Color(0.35, 0.35, 0.38), 0, pedra).rotation_degrees = Vector3(0, 0, 0)
	caixa(raiz, Vector3(0, 3.05, 0), Vector3(0.72, 0.62, 0.68), Color(0.48, 0.48, 0.5), false, 0, pedra)
	esfera(raiz, Vector3(-0.17, 3.12, 0.35), 0.08, Color(1, 0.6, 0.2), 3.0)
	esfera(raiz, Vector3(0.17, 3.12, 0.35), 0.08, Color(1, 0.6, 0.2), 3.0)
	caixa(raiz, Vector3(0, 2.88, 0.35), Vector3(0.4, 0.07, 0.05), Color(0.2, 0.18, 0.18))
	var bracos := {}
	for lado in [-1.0, 1.0]:
		var ombro := no(raiz, Vector3(1.0 * lado, 2.55, 0))
		esfera(ombro, Vector3.ZERO, 0.42, Color(0.47, 0.47, 0.49), 0, pedra)
		caixa(ombro, Vector3(0.14 * lado, -0.75, 0), Vector3(0.5, 1.25, 0.55), Color(0.45, 0.45, 0.47), false, 0, pedra)
		caixa(ombro, Vector3(0.18 * lado, -1.6, 0.05), Vector3(0.68, 0.6, 0.7), Color(0.42, 0.42, 0.44), false, 0, pedra)
		bracos["dir" if lado > 0.0 else "esq"] = ombro
	for i in 5:
		var musgo := esfera(raiz, Vector3(-0.6 + float(i) * 0.3, 2.78, -0.3 + float(i % 2) * 0.5), 0.2, Color(0.25, 0.5, 0.25), 0, mat_folhagem(Color(0.25, 0.5, 0.25)))
		musgo.scale = Vector3(1, 0.55, 1)
	# Pedras irregulares, cristais nas costas e fissuras incandescentes
	var rng_golem := RandomNumberGenerator.new()
	rng_golem.seed = 31337
	for i_pedra in 9:
		var pedra_solta := caixa(raiz, Vector3(rng_golem.randf_range(-0.8, 0.8), rng_golem.randf_range(1.3, 2.7), rng_golem.randf_range(-0.55, 0.45)), Vector3.ONE * rng_golem.randf_range(0.22, 0.45), Color(0.44, 0.45, 0.47), false, 0, mat_rocha())
		pedra_solta.rotation_degrees = Vector3(rng_golem.randf_range(0, 50), rng_golem.randf_range(0, 50), rng_golem.randf_range(0, 50))
	for i_cristal in 4:
		var cristal := cone(raiz, Vector3(-0.45 + float(i_cristal) * 0.3, 2.95, -0.42), 0.13, rng_golem.randf_range(0.55, 0.95), Color(1, 0.55, 0.2), 0, mat_cristal(Color(1, 0.55, 0.2)), 6)
		cristal.rotation_degrees = Vector3(-24, 0, rng_golem.randf_range(-14, 14))
	for i_fissura in 5:
		var fissura := caixa(raiz, Vector3(rng_golem.randf_range(-0.65, 0.65), rng_golem.randf_range(1.45, 2.55), 0.54), Vector3(0.05, rng_golem.randf_range(0.35, 0.8), 0.03), Color(1, 0.5, 0.15), false, 2.4)
		fissura.rotation_degrees = Vector3(0, 0, rng_golem.randf_range(-45, 45))
	return {"raiz": raiz, "braco_dir": bracos["dir"], "braco_esq": bracos["esq"]}

static func espectro(pai: Node3D) -> Dictionary:
	var raiz := no(pai, Vector3.ZERO)
	var mat_fantasma := material(Color(0.65, 0.9, 1, 0.5), 0.9, 0.3)
	var corpo := cilindro(raiz, Vector3(0, 1.5, 0), 0.16, 1.9, Color(0.65, 0.9, 1, 0.5), false, 0, mat_fantasma, 0.62)
	corpo.scale = Vector3(1, 1, 0.85)
	esfera(raiz, Vector3(0, 2.75, 0), 0.46, Color(0.75, 0.95, 1, 0.55), 0, mat_fantasma)
	esfera(raiz, Vector3(-0.17, 2.82, 0.4), 0.085, Color(0.4, 0.95, 1), 3.2)
	esfera(raiz, Vector3(0.17, 2.82, 0.4), 0.085, Color(0.4, 0.95, 1), 3.2)
	caixa(raiz, Vector3(0, 2.55, 0.42), Vector3(0.16, 0.22, 0.05), Color(0.1, 0.3, 0.45), false, 0.8)
	for lado in [-1.0, 1.0]:
		var braco := capsula(raiz, Vector3(0.72 * lado, 2.05, 0.15), 0.11, 0.95, Color(0.65, 0.9, 1, 0.5), mat_fantasma)
		braco.rotation_degrees = Vector3(-38, 0, 42 * lado)
	particulas(raiz, Vector3(0, 1.6, 0), Color(0.55, 0.9, 1), 18, 0.65, 0.6, 1.4, 0.05)
	luz(raiz, Vector3(0, 2.2, 0), Color(0.5, 0.85, 1), 0.9, 8.0)
	# Véu translúcido esvoaçante e cauda em fitas
	var veu := cone(raiz, Vector3(0, 2.2, -0.18), 0.85, 2.3, Color(0.7, 0.92, 1, 0.28), 0, material(Color(0.7, 0.92, 1, 0.28), 0.7, 0.3))
	veu.rotation_degrees = Vector3(10, 0, 0)
	for i_fita in 5:
		var fita := cone(raiz, Vector3(-0.4 + float(i_fita) * 0.2, 0.55, -0.1), 0.11, 1.1, Color(0.65, 0.9, 1, 0.4), 0, mat_fantasma)
		fita.rotation_degrees = Vector3(180 + sin(float(i_fita) * 2.1) * 12.0, 0, cos(float(i_fita) * 1.7) * 14.0)
	return {"raiz": raiz}

## Lobo Sombrio: quadrúpede rápido de olhos vermelhos e presas.
static func lobo_sombrio(pai: Node3D) -> Dictionary:
	var raiz := no(pai, Vector3.ZERO)
	var mat_pelo := mat_tecido(Color(0.16, 0.15, 0.2))
	var corpo := capsula(raiz, Vector3(0, 1.05, 0), 0.42, 1.7, Color(0.16, 0.15, 0.2), mat_pelo)
	corpo.rotation_degrees = Vector3(90, 0, 0)
	corpo.scale = Vector3(0.92, 1, 1.05)
	esfera(raiz, Vector3(0, 1.28, 0.62), 0.4, Color(0.19, 0.17, 0.24), 0, mat_pelo)
	var cabeca := no(raiz, Vector3(0, 1.42, 1.05))
	esfera(cabeca, Vector3.ZERO, 0.34, Color(0.18, 0.16, 0.22), 0, mat_pelo)
	var focinho := cone(cabeca, Vector3(0, -0.08, 0.42), 0.19, 0.55, Color(0.14, 0.12, 0.18), 0, mat_pelo)
	focinho.rotation_degrees = Vector3(96, 0, 0)
	esfera(cabeca, Vector3(0, -0.04, 0.68), 0.075, Color(0.08, 0.06, 0.08))
	for lado in [-1.0, 1.0]:
		esfera(cabeca, Vector3(0.15 * lado, 0.12, 0.27), 0.06, Color(1, 0.25, 0.2), 3.0)
		var orelha := cone(cabeca, Vector3(0.2 * lado, 0.38, -0.05), 0.13, 0.42, Color(0.15, 0.13, 0.19), 0, mat_pelo)
		orelha.rotation_degrees = Vector3(-8, 0, -14 * lado)
		var presa := cone(cabeca, Vector3(0.11 * lado, -0.3, 0.5), 0.035, 0.2, Color(0.95, 0.93, 0.85))
		presa.rotation_degrees = Vector3(180, 0, 0)
	# Espinhos de cristal nas costas e cauda
	for i_espinho in 5:
		var espinho := cone(raiz, Vector3(0, 1.52, 0.55 - float(i_espinho) * 0.32), 0.09, 0.42 - float(i_espinho) * 0.04, Color(0.62, 0.4, 1), 0, mat_cristal(Color(0.62, 0.4, 1)), 6)
		espinho.rotation_degrees = Vector3(-18, 0, 0)
	var cauda := capsula(raiz, Vector3(0, 1.25, -1.05), 0.13, 0.95, Color(0.16, 0.15, 0.2), mat_pelo)
	cauda.rotation_degrees = Vector3(52, 0, 0)
	var patas := {}
	for frente in [1.0, -1.0]:
		for lado in [-1.0, 1.0]:
			var pata := no(raiz, Vector3(0.3 * lado, 0.92, 0.58 * frente))
			capsula(pata, Vector3(0, -0.34, 0), 0.12, 0.72, Color(0.17, 0.15, 0.21), mat_pelo)
			caixa(pata, Vector3(0, -0.82, 0.09), Vector3(0.2, 0.13, 0.34), Color(0.13, 0.11, 0.16), false, 0, mat_pelo)
			for garra in 3:
				cone(pata, Vector3(-0.06 + float(garra) * 0.06, -0.86, 0.3), 0.025, 0.14, Color(0.9, 0.88, 0.8)).rotation_degrees = Vector3(96, 0, 0)
			patas[("f" if frente > 0.0 else "t") + ("d" if lado > 0.0 else "e")] = pata
	particulas(raiz, Vector3(0, 1.1, 0), Color(0.45, 0.3, 0.85), 10, 0.7, 0.5, 1.3, 0.04)
	return {"raiz": raiz, "cabeca": cabeca, "patas": patas}

## Cultista arqueiro: humanoide encapuzado com arco e flechas mágicas.
static func cultista(pai: Node3D) -> Dictionary:
	var partes := humano(pai, Color(0.32, 0.2, 0.16), Color(0.2, 0.12, 0.1), Color(0.1, 0.08, 0.07), Color(0.82, 0.62, 0.48))
	var raiz := partes["raiz"] as Node3D
	raiz.scale = Vector3.ONE * 1.3
	# Capuz pontudo e máscara de osso
	cone(raiz, Vector3(0, 2.32, -0.06), 0.42, 0.85, Color(0.24, 0.14, 0.12), 0, mat_tecido(Color(0.24, 0.14, 0.12)))
	caixa(raiz, Vector3(0, 1.98, 0.27), Vector3(0.34, 0.42, 0.1), Color(0.88, 0.84, 0.74), false, 0, mat_marmore())
	esfera(raiz, Vector3(-0.09, 2.04, 0.33), 0.045, Color(1, 0.5, 0.2), 2.6)
	esfera(raiz, Vector3(0.09, 2.04, 0.33), 0.045, Color(1, 0.5, 0.2), 2.6)
	# Aljava nas costas com flechas
	cilindro(raiz, Vector3(0.24, 1.5, -0.34), 0.11, 0.72, Color(0.36, 0.23, 0.13), false, 0, mat_couro()).rotation_degrees = Vector3(0, 0, 18)
	for i_flecha in 4:
		cilindro(raiz, Vector3(0.16 + float(i_flecha) * 0.06, 1.95, -0.36), 0.016, 0.55, Color(0.55, 0.4, 0.24), false, 0, mat_madeira(Color(0.55, 0.4, 0.24)))
		cone(raiz, Vector3(0.16 + float(i_flecha) * 0.06, 2.26, -0.36), 0.045, 0.14, Color(0.9, 0.35, 0.3), 0.5)
	# Arco na mão esquerda
	var mao_esq := partes["cotovelo_esq"] as Node3D
	var arco := torus(mao_esq, Vector3(0, -0.52, 0.3), 0.42, 0.48, Color(0.4, 0.26, 0.14), 0, mat_madeira(Color(0.4, 0.26, 0.14)))
	arco.rotation_degrees = Vector3(0, 90, 0)
	caixa(mao_esq, Vector3(0, -0.52, 0.3), Vector3(0.02, 0.92, 0.02), Color(0.9, 0.9, 0.88))
	return partes

## CHEFE: Dragão Ancestral das Ruínas — corpo, pescoço, asas, chifres e cauda.
static func chefe_dragao(pai: Node3D) -> Dictionary:
	var raiz := no(pai, Vector3.ZERO)
	var mat_escama := mat_couro(Color(0.32, 0.16, 0.2))
	var mat_barriga := mat_tecido(Color(0.72, 0.58, 0.4))
	var corpo := capsula(raiz, Vector3(0, 3.1, 0), 1.55, 6.4, Color(0.32, 0.16, 0.2), mat_escama)
	corpo.rotation_degrees = Vector3(90, 0, 0)
	corpo.scale = Vector3(0.95, 1, 1.1)
	var barriga := capsula(raiz, Vector3(0, 2.35, 0.5), 1.15, 5.2, Color(0.72, 0.58, 0.4), mat_barriga)
	barriga.rotation_degrees = Vector3(90, 0, 0)
	# Placas dorsais e espinhos de cristal
	for i_placa in 8:
		var placa := cone(raiz, Vector3(0, 4.85 - absf(float(i_placa) - 3.5) * 0.14, 2.6 - float(i_placa) * 0.78), 0.34, 1.15, Color(0.85, 0.4, 0.18), 0, mat_cristal(Color(0.9, 0.42, 0.16)), 6)
		placa.rotation_degrees = Vector3(-22, 0, 0)
	# Pescoço segmentado e cabeça
	var pescoco := no(raiz, Vector3(0, 3.9, 3.1))
	for i_seg in 4:
		esfera(pescoco, Vector3(0, float(i_seg) * 0.62, float(i_seg) * 0.5), 0.95 - float(i_seg) * 0.14, Color(0.34, 0.17, 0.21), 0, mat_escama)
	var cabeca := no(pescoco, Vector3(0, 2.75, 2.35))
	esfera(cabeca, Vector3.ZERO, 0.95, Color(0.36, 0.18, 0.22), 0, mat_escama).scale = Vector3(0.9, 0.85, 1.15)
	var focinho := caixa(cabeca, Vector3(0, -0.28, 1.25), Vector3(1.05, 0.62, 1.7), Color(0.34, 0.17, 0.21), false, 0, mat_escama)
	focinho.rotation_degrees = Vector3(4, 0, 0)
	caixa(cabeca, Vector3(0, -0.72, 1.05), Vector3(0.9, 0.3, 1.45), Color(0.5, 0.3, 0.3), false, 0, mat_escama)
	for i_dente in 6:
		for lado_dente in [-1.0, 1.0]:
			cone(cabeca, Vector3(0.42 * lado_dente, -0.66, 0.55 + float(i_dente) * 0.28), 0.07, 0.34, Color(0.96, 0.94, 0.86)).rotation_degrees = Vector3(180, 0, 0)
	esfera(cabeca, Vector3(0, -0.45, 1.55), 0.3, Color(1, 0.5, 0.15), 2.6)
	for lado in [-1.0, 1.0]:
		esfera(cabeca, Vector3(0.52 * lado, 0.38, 0.62), 0.17, Color(1, 0.72, 0.2), 3.2)
		esfera(cabeca, Vector3(0.58 * lado, 0.38, 0.74), 0.08, Color(0.1, 0.05, 0.05))
		var chifre := cone(cabeca, Vector3(0.55 * lado, 0.85, -0.45), 0.2, 1.7, Color(0.85, 0.8, 0.7), 0, mat_marmore(), 8)
		chifre.rotation_degrees = Vector3(-58, 0, -22 * lado)
		var barbatana := caixa(cabeca, Vector3(0.85 * lado, 0.1, -0.35), Vector3(0.08, 0.85, 0.95), Color(0.62, 0.25, 0.2, 0.85), false, 0.4)
		barbatana.rotation_degrees = Vector3(0, 0, 28 * lado)
		esfera(cabeca, Vector3(0.28 * lado, -0.12, 2.02), 0.11, Color(0.2, 0.1, 0.1))
	particulas(cabeca, Vector3(0, -0.4, 2.1), Color(1, 0.55, 0.2), 20, 0.35, 1.1, 1.2, 0.09)
	# Asas membranosas articuladas
	var asas := {}
	for lado in [-1.0, 1.0]:
		var asa := no(raiz, Vector3(1.25 * lado, 4.5, 0.7))
		var braco_asa := cilindro(asa, Vector3(2.3 * lado, 0.75, 0), 0.24, 5.2, Color(0.3, 0.15, 0.19), false, 0, mat_escama, 0.13)
		braco_asa.rotation_degrees = Vector3(0, 0, 74 * lado)
		for i_membrana in 3:
			var membrana := caixa(asa, Vector3((1.7 + float(i_membrana) * 1.45) * lado, 0.55 - float(i_membrana) * 0.32, -1.25 - float(i_membrana) * 0.35), Vector3(2.9, 0.07, 3.1 - float(i_membrana) * 0.55), Color(0.58, 0.22, 0.18, 0.88), false, 0.25)
			membrana.rotation_degrees = Vector3(0, -16 * lado, 9 * lado)
		for i_garra_asa in 3:
			cone(asa, Vector3((3.4 + float(i_garra_asa) * 0.9) * lado, 1.45 - float(i_garra_asa) * 0.28, 0.35), 0.11, 0.75, Color(0.85, 0.8, 0.7), 0, mat_marmore(), 7).rotation_degrees = Vector3(0, 0, -64 * lado)
		asas["dir" if lado > 0.0 else "esq"] = asa
	# Pernas com garras e cauda segmentada com lâmina de cristal
	var patas := {}
	for frente in [1.0, -1.0]:
		for lado in [-1.0, 1.0]:
			var pata := no(raiz, Vector3(1.15 * lado, 2.4, 1.9 * frente))
			capsula(pata, Vector3(0.18 * lado, -0.85, 0), 0.5, 1.9, Color(0.33, 0.17, 0.21), mat_escama)
			caixa(pata, Vector3(0.22 * lado, -1.95, 0.35), Vector3(0.85, 0.45, 1.35), Color(0.3, 0.15, 0.19), false, 0, mat_escama)
			for garra in 3:
				cone(pata, Vector3((0.22 + (float(garra) - 1.0) * 0.3) * lado, -2.05, 1.15), 0.1, 0.55, Color(0.9, 0.87, 0.78), 0, mat_marmore(), 7).rotation_degrees = Vector3(94, 0, 0)
			patas[("f" if frente > 0.0 else "t") + ("d" if lado > 0.0 else "e")] = pata
	var cauda := no(raiz, Vector3(0, 3.2, -3.2))
	for i_cauda in 6:
		esfera(cauda, Vector3(sin(float(i_cauda) * 0.55) * 0.55, -float(i_cauda) * 0.16, -float(i_cauda) * 0.95), 0.82 - float(i_cauda) * 0.11, Color(0.33, 0.17, 0.21), 0, mat_escama)
	var lamina := cone(cauda, Vector3(sin(3.3) * 0.55, -1.0, -6.1), 0.42, 1.7, Color(0.9, 0.42, 0.16), 0, mat_cristal(Color(0.9, 0.42, 0.16)), 6)
	lamina.rotation_degrees = Vector3(-96, 0, 0)
	luz(raiz, Vector3(0, 4.2, 2.5), Color(1, 0.5, 0.2), 1.6, 20.0)
	return {"raiz": raiz, "cabeca": cabeca, "pescoco": pescoco, "asa_dir": asas["dir"], "asa_esq": asas["esq"], "patas": patas, "cauda": cauda}

# ============================================================ NATUREZA / CONSTRUÇÕES
static func arvore(pai: Node3D, pos: Vector3, escala: float = 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 131.0 + pos.z * 17.0) + 5000
	var tronco := cilindro(pai, pos + Vector3(0, 1.5 * escala, 0), 0.3 * escala, 3.0 * escala, Color(0.4, 0.27, 0.16), true, 0, mat_casca(Color(0.42, 0.3, 0.2)), 0.2 * escala)
	tronco.rotation_degrees = Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
	for i in 2:
		var galho := cilindro(pai, pos + Vector3((0.7 if i == 0 else -0.7) * escala, 3.1 * escala, 0), 0.11 * escala, 1.7 * escala, Color(0.4, 0.27, 0.16), false, 0, mat_casca(Color(0.42, 0.3, 0.2)), 0.05 * escala)
		galho.rotation_degrees = Vector3(0, 0, 52 if i == 0 else -52)
	var verdes := [Color(0.14, 0.4, 0.18), Color(0.2, 0.52, 0.22), Color(0.28, 0.58, 0.24), Color(0.16, 0.45, 0.3)]
	for i in 4:
		var desloc := Vector3(rng.randf_range(-1.1, 1.1), 3.9 + rng.randf_range(0, 1.5), rng.randf_range(-1.1, 1.1)) * escala
		if i == 0:
			desloc = Vector3(0, 4.6 * escala, 0)
		var copa := esfera(pai, pos + desloc, rng.randf_range(1.25, 1.75) * escala, verdes[i % verdes.size()], 0, mat_folhagem(verdes[i % verdes.size()]))
		copa.scale = Vector3(1, 0.85, 1)
	if rng.randf() < 0.35:
		for i in 5:
			esfera(pai, pos + Vector3(rng.randf_range(-1.4, 1.4), rng.randf_range(3.2, 5.0), rng.randf_range(-1.4, 1.4)) * escala, 0.13 * escala, Color(0.9, 0.25, 0.2), 0.35)

static func vegetacao_espalhada(pai: Node3D) -> Node3D:
	var raiz := no(pai, Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = 98765
	# Grama alta (MultiMesh: 1 draw call)
	var mesh_grama := CylinderMesh.new()
	mesh_grama.top_radius = 0.02
	mesh_grama.bottom_radius = 0.16
	mesh_grama.height = 0.75
	mesh_grama.radial_segments = 6
	mesh_grama.material = mat_folhagem(Color(0.3, 0.62, 0.26))
	_multimesh(raiz, mesh_grama, 900, rng, 0.35, 0.8, 1.6)
	# Flores mágicas brilhantes
	var mesh_flor := SphereMesh.new()
	mesh_flor.radius = 0.14
	mesh_flor.height = 0.28
	mesh_flor.radial_segments = 8
	mesh_flor.rings = 6
	mesh_flor.material = material(Color(0.95, 0.55, 0.85), 0.9, 0.5)
	_multimesh(raiz, mesh_flor, 220, rng, 0.32, 0.7, 1.3)
	# Pedras
	var mesh_pedra := SphereMesh.new()
	mesh_pedra.radius = 0.55
	mesh_pedra.height = 1.1
	mesh_pedra.radial_segments = 10
	mesh_pedra.rings = 7
	mesh_pedra.material = mat_pedra(Color(0.5, 0.5, 0.52))
	_multimesh(raiz, mesh_pedra, 130, rng, 0.12, 0.5, 1.8)
	return raiz

static func _multimesh(pai: Node3D, mesh: Mesh, quantidade: int, rng: RandomNumberGenerator, altura_base: float, escala_min: float, escala_max: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = quantidade
	var colocados := 0
	var tentativas := 0
	while colocados < quantidade and tentativas < quantidade * 6:
		tentativas += 1
		var x := rng.randf_range(-282.0, 282.0)
		var z := rng.randf_range(-282.0, 282.0)
		if absf(x) < 7.0 or absf(z) < 7.0:
			continue
		if Vector2(x + 70.0, z - 70.0).length() < 29.0:
			continue
		var escala := rng.randf_range(escala_min, escala_max)
		var base := Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(escala, escala * rng.randf_range(0.8, 1.25), escala))
		mm.set_instance_transform(colocados, Transform3D(base, Vector3(x, altura_base * escala, z)))
		colocados += 1
	mm.instance_count = colocados
	var instancia := MultiMeshInstance3D.new()
	instancia.multimesh = mm
	pai.add_child(instancia)

static func nuvem(pai: Node3D, pos: Vector3, escala: float) -> Node3D:
	var raiz := no(pai, pos)
	var mat := material(Color(1, 1, 1, 0.82), 0.0, 1.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 7.0 + pos.z * 13.0) + 300
	for i in 5:
		var bolha := esfera(raiz, Vector3((float(i) - 2.0) * 3.4 * escala, rng.randf_range(-0.5, 0.8) * escala, rng.randf_range(-1.6, 1.6) * escala), rng.randf_range(2.4, 3.8) * escala, Color(1, 1, 1, 0.82), 0, mat)
		bolha.scale = Vector3(1.25, 0.55, 1)
	return raiz

static func lanterna(pai: Node3D, pos: Vector3, com_luz: bool = false, cor: Color = Color(1, 0.78, 0.42)) -> void:
	cilindro(pai, pos + Vector3(0, 1.7, 0), 0.09, 3.4, Color(0.2, 0.18, 0.2), true, 0, material(Color(0.2, 0.18, 0.2), 0, 0.5, 0.6))
	caixa(pai, pos + Vector3(0, 3.55, 0), Vector3(0.55, 0.7, 0.55), Color(0.25, 0.22, 0.25))
	esfera(pai, pos + Vector3(0, 3.55, 0), 0.24, cor, 2.6)
	cone(pai, pos + Vector3(0, 4.1, 0), 0.5, 0.45, Color(0.3, 0.2, 0.14), 0, mat_telha(Color(0.3, 0.2, 0.14)))
	if com_luz:
		luzes_lanterna.append(luz(pai, pos + Vector3(0, 3.55, 0), cor, 1.5, 17.0))

static func torre(pai: Node3D, pos: Vector3, altura: float, cor_pedra: Color, cor_telhado: Color) -> void:
	cilindro(pai, pos + Vector3(0, altura * 0.5, 0), 3.2, altura, cor_pedra, true, 0, mat_pedra(cor_pedra), 2.85)
	cilindro(pai, pos + Vector3(0, altura + 0.35, 0), 3.55, 0.7, cor_pedra.darkened(0.15), false, 0, mat_pedra(cor_pedra.darkened(0.15)))
	for i in 8:
		var ang := float(i) / 8.0 * TAU
		caixa(pai, pos + Vector3(sin(ang) * 3.35, altura + 1.0, cos(ang) * 3.35), Vector3(0.75, 0.7, 0.5), cor_pedra, false, 0, mat_pedra(cor_pedra))
	cone(pai, pos + Vector3(0, altura + 3.1, 0), 4.05, 4.8, cor_telhado, 0, mat_telha(cor_telhado))
	esfera(pai, pos + Vector3(0, altura + 5.7, 0), 0.42, Color(1, 0.85, 0.4), 1.8, material(Color(1, 0.85, 0.4), 1.8, 0.3, 0.7))
	cilindro(pai, pos + Vector3(0, altura + 6.3, 0), 0.05, 1.5, Color(0.3, 0.3, 0.32))
	var bandeira := caixa(pai, pos + Vector3(0.55, altura + 6.65, 0), Vector3(1.1, 0.55, 0.06), cor_telhado, false, 0, mat_tecido(cor_telhado))
	bandeira.rotation_degrees = Vector3(0, 18, 0)
	for i in 4:
		var ang := float(i) * PI * 0.5 + 0.4
		var janela := Vector3(sin(ang) * 3.05, altura * 0.68, cos(ang) * 3.05)
		caixa(pai, pos + janela, Vector3(0.95, 1.5, 0.18), Color(0.25, 0.18, 0.12), false, 0, mat_madeira(Color(0.25, 0.18, 0.12))).look_at_from_position(pos + janela, pos + janela * 2.0 - Vector3(0, janela.y, 0), Vector3.UP)
		caixa(pai, pos + janela * 1.02, Vector3(0.68, 1.22, 0.2), Color(1, 0.8, 0.45), false, 2.0)

static func castelo(pai: Node3D, centro: Vector3, cor_pedra: Color, cor_telhado: Color, escala: float = 1.0) -> void:
	var s := escala
	caixa(pai, centro + Vector3(0, 0.6 * s, 0), Vector3(19, 1.2, 15) * s, cor_pedra.darkened(0.2), true, 0, mat_pedra(cor_pedra.darkened(0.2)))
	caixa(pai, centro + Vector3(0, 4.9 * s, 0), Vector3(16, 8.6, 12) * s, cor_pedra, true, 0, mat_pedra(cor_pedra))
	# Ameias no topo das muralhas
	for i in 9:
		caixa(pai, centro + Vector3(-8.0 + float(i) * 2.0, 9.6, 5.9) * s, Vector3(1.1, 0.85, 0.55) * s, cor_pedra, false, 0, mat_pedra(cor_pedra))
		caixa(pai, centro + Vector3(-8.0 + float(i) * 2.0, 9.6, -5.9) * s, Vector3(1.1, 0.85, 0.55) * s, cor_pedra, false, 0, mat_pedra(cor_pedra))
	var telhado := cone(pai, centro + Vector3(0, 12.1 * s, 0), 10.2 * s, 5.4 * s, cor_telhado, 0, mat_telha(cor_telhado), 4)
	telhado.rotation_degrees = Vector3(0, 45, 0)
	telhado.scale = Vector3(1.18, 1, 0.92)
	for dx in [-8.5, 8.5]:
		for dz in [-6.5, 6.5]:
			torre(pai, centro + Vector3(dx, 0, dz) * s, 13.0 * s, cor_pedra, cor_telhado)
	# Porta em arco, escadaria, estandartes e janelas acesas com moldura
	caixa(pai, centro + Vector3(0, 2.4 * s, 6.05 * s), Vector3(3.6, 4.8, 0.35) * s, Color(0.3, 0.2, 0.12), false, 0, mat_madeira(Color(0.3, 0.2, 0.12)))
	cilindro(pai, centro + Vector3(0, 4.8 * s, 6.05 * s), 1.8 * s, 0.35 * s, Color(0.3, 0.2, 0.12), false, 0, mat_madeira(Color(0.3, 0.2, 0.12))).rotation_degrees = Vector3(90, 0, 0)
	esfera(pai, centro + Vector3(-1.1 * s, 2.4 * s, 6.3 * s), 0.14 * s, Color(0.95, 0.75, 0.3), 0.4, material(Color(0.95, 0.75, 0.3), 0.4, 0.3, 0.8))
	esfera(pai, centro + Vector3(1.1 * s, 2.4 * s, 6.3 * s), 0.14 * s, Color(0.95, 0.75, 0.3), 0.4, material(Color(0.95, 0.75, 0.3), 0.4, 0.3, 0.8))
	for i in 3:
		caixa(pai, centro + Vector3(0, (0.25 + float(i) * 0.28) * s, (8.6 - float(i) * 0.9) * s), Vector3(6.5 - float(i) * 1.2, 0.5, 1.1) * s, cor_pedra.darkened(0.1), true, 0, mat_pedra(cor_pedra.darkened(0.1)))
	for dx in [-5.6, 5.6]:
		caixa(pai, centro + Vector3(dx, 6.4, 6.12) * s, Vector3(1.5, 4.4, 0.14) * s, cor_telhado, false, 0, mat_tecido(cor_telhado))
		esfera(pai, centro + Vector3(dx, 7.3, 6.25) * s, 0.42 * s, Color(1, 0.88, 0.5), 1.2)
	for i in 5:
		var janela_pos := centro + Vector3(-6.0 + float(i) * 3.0, 6.9, 6.05) * s
		caixa(pai, janela_pos, Vector3(1.35, 2.0, 0.22) * s, Color(0.28, 0.2, 0.13), false, 0, mat_madeira(Color(0.28, 0.2, 0.13)))
		caixa(pai, janela_pos + Vector3(0, 0, 0.06 * s), Vector3(1.05, 1.7, 0.24) * s, Color(1, 0.82, 0.45), false, 2.1)
		caixa(pai, janela_pos + Vector3(0, 0, 0.1 * s), Vector3(0.1, 1.7, 0.26) * s, Color(0.28, 0.2, 0.13))
	lanterna(pai, centro + Vector3(-3.4, 0, 8.2) * s, false)
	lanterna(pai, centro + Vector3(3.4, 0, 8.2) * s, false)

static func casa(pai: Node3D, pos: Vector3, cor_parede: Color, cor_telhado: Color, rotacao_y: float = 0.0) -> void:
	var raiz := no(pai, pos)
	raiz.rotation.y = rotacao_y
	caixa(raiz, Vector3(0, 2.2, 0), Vector3(7, 4.4, 6), cor_parede, true, 0, _material_texturizado("reboco_" + cor_parede.to_html(), cor_parede.darkened(0.22), cor_parede.lightened(0.14), 0.12, 61, 1.8, 0.9))
	# Vigas de madeira aparentes (estilo enxaimel)
	for dx in [-3.45, -1.15, 1.15, 3.45]:
		caixa(raiz, Vector3(dx, 2.2, 3.03), Vector3(0.3, 4.4, 0.12), Color(0.36, 0.24, 0.14), false, 0, mat_madeira(Color(0.36, 0.24, 0.14)))
	caixa(raiz, Vector3(0, 4.3, 3.03), Vector3(7.1, 0.32, 0.12), Color(0.36, 0.24, 0.14), false, 0, mat_madeira(Color(0.36, 0.24, 0.14)))
	caixa(raiz, Vector3(0, 0.25, 3.03), Vector3(7.1, 0.5, 0.12), Color(0.5, 0.48, 0.45), false, 0, mat_pedra(Color(0.5, 0.48, 0.45)))
	var telhado := cone(raiz, Vector3(0, 6.1, 0), 5.6, 3.4, cor_telhado, 0, mat_telha(cor_telhado), 4)
	telhado.rotation_degrees = Vector3(0, 45, 0)
	telhado.scale = Vector3(1.12, 1, 0.98)
	caixa(raiz, Vector3(2.2, 6.6, -1.2), Vector3(0.9, 2.2, 0.9), Color(0.55, 0.42, 0.38), false, 0, mat_pedra(Color(0.55, 0.42, 0.38)))
	caixa(raiz, Vector3(0, 1.6, 3.06), Vector3(1.5, 3.2, 0.18), Color(0.32, 0.21, 0.12), false, 0, mat_madeira(Color(0.32, 0.21, 0.12)))
	esfera(raiz, Vector3(0.5, 1.6, 3.2), 0.09, Color(0.95, 0.75, 0.3), 0.3, material(Color(0.95, 0.75, 0.3), 0.3, 0.3, 0.8))
	for dx in [-2.3, 2.3]:
		caixa(raiz, Vector3(dx, 2.7, 3.05), Vector3(1.25, 1.5, 0.16), Color(0.36, 0.24, 0.14), false, 0, mat_madeira(Color(0.36, 0.24, 0.14)))
		caixa(raiz, Vector3(dx, 2.7, 3.1), Vector3(0.95, 1.2, 0.18), Color(1, 0.82, 0.45), false, 2.0)
		caixa(raiz, Vector3(dx, 1.82, 3.22), Vector3(1.35, 0.28, 0.4), Color(0.4, 0.27, 0.16), false, 0, mat_madeira(Color(0.4, 0.27, 0.16)))
		for f in 3:
			esfera(raiz, Vector3(dx - 0.4 + float(f) * 0.4, 2.05, 3.3), 0.14, Color(0.9, 0.4, 0.6), 0.5)

static func portao(pai: Node3D, pos: Vector3, cor: Color) -> MeshInstance3D:
	# Devolve a viga superior (muda de cor ao conquistar a área).
	for lado in [-1.0, 1.0]:
		cilindro(pai, pos + Vector3(3.4 * lado, 3.1, 0), 0.85, 6.2, Color(0.52, 0.52, 0.55), true, 0, mat_pedra(Color(0.52, 0.52, 0.55)), 0.72)
		torus(pai, pos + Vector3(3.4 * lado, 5.6, 0), 0.72, 0.92, cor, 0.8)
		esfera(pai, pos + Vector3(3.4 * lado, 6.7, 0), 0.5, cor, 1.8)
		lanterna(pai, pos + Vector3(5.2 * lado, 0, 1.6), false, cor)
	var viga := caixa(pai, pos + Vector3(0, 6.5, 0), Vector3(8.6, 1.0, 1.15), cor, false, 0.8, mat_tecido(cor))
	esfera(pai, pos + Vector3(0, 7.7, 0), 0.68, cor, 2.2)
	particulas(pai, pos + Vector3(0, 7.7, 0), cor, 16, 0.8, 0.7, 1.8, 0.05)
	return viga
