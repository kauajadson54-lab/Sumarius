extends RefCounted
## EXPANSÃO v2.0 do Sumarius: biomas novos, aldeias, props detalhados,
## placas de regiões, pontes e cachoeira. Tudo procedural com as texturas
## de alta resolução de assets/textures/ (via World).

const World := preload("res://scripts/world.gd")

# ============================================================ PROPS
static func placa(pai: Node3D, pos: Vector3, texto: String, rotacao_y: float = 0.0) -> void:
	var raiz := World.no(pai, pos)
	raiz.rotation.y = rotacao_y
	World.cilindro(raiz, Vector3(-0.9, 1.1, 0), 0.11, 2.2, Color(0.4, 0.28, 0.16), true, 0, World.mat_madeira(Color(0.4, 0.28, 0.16)))
	World.cilindro(raiz, Vector3(0.9, 1.1, 0), 0.11, 2.2, Color(0.4, 0.28, 0.16), true, 0, World.mat_madeira(Color(0.4, 0.28, 0.16)))
	World.caixa(raiz, Vector3(0, 2.35, 0), Vector3(3.1, 1.05, 0.16), Color(0.5, 0.36, 0.2), false, 0, World.mat_madeira(Color(0.5, 0.36, 0.2)))
	World.caixa(raiz, Vector3(0, 2.35, 0.1), Vector3(2.85, 0.85, 0.05), Color.WHITE, false, 0, World.mat_pergaminho())
	var teto := World.cone(raiz, Vector3(0, 3.15, 0), 2.0, 0.55, Color(0.55, 0.28, 0.16), 0, World.mat_telha(Color(0.55, 0.28, 0.16)), 4)
	teto.rotation_degrees = Vector3(0, 45, 0)
	teto.scale = Vector3(1.25, 1, 0.55)
	World.rotulo(raiz, Vector3(0, 2.35, 0.35), texto, Color(0.24, 0.16, 0.08), 64)

static func barril(pai: Node3D, pos: Vector3) -> void:
	var corpo := World.cilindro(pai, pos + Vector3(0, 0.62, 0), 0.52, 1.24, Color(0.5, 0.36, 0.2), true, 0, World.mat_madeira(Color(0.5, 0.36, 0.2)), 0.46)
	corpo.scale = Vector3(1.08, 1, 1.08)
	for altura_anel in [0.25, 0.62, 1.0]:
		World.torus(pai, pos + Vector3(0, altura_anel, 0), 0.5, 0.57, Color(0.3, 0.3, 0.34), 0, World.mat_metal(Color(0.3, 0.3, 0.34)))
	World.cilindro(pai, pos + Vector3(0, 1.26, 0), 0.47, 0.06, Color(0.58, 0.42, 0.26), false, 0, World.mat_madeira(Color(0.58, 0.42, 0.26)))

static func caixa_madeira(pai: Node3D, pos: Vector3, rotacao_y: float = 0.0, escala: float = 1.0) -> void:
	var raiz := World.no(pai, pos)
	raiz.rotation.y = rotacao_y
	raiz.scale = Vector3.ONE * escala
	World.caixa(raiz, Vector3(0, 0.55, 0), Vector3(1.1, 1.1, 1.1), Color(0.55, 0.4, 0.24), true, 0, World.mat_madeira(Color(0.55, 0.4, 0.24)))
	for lado in [-0.56, 0.56]:
		World.caixa(raiz, Vector3(lado, 0.55, 0), Vector3(0.06, 1.14, 1.14), Color(0.42, 0.29, 0.17), false, 0, World.mat_madeira(Color(0.42, 0.29, 0.17)))
		World.caixa(raiz, Vector3(0, 0.55, lado), Vector3(1.14, 1.14, 0.06), Color(0.42, 0.29, 0.17), false, 0, World.mat_madeira(Color(0.42, 0.29, 0.17)))

static func carroca(pai: Node3D, pos: Vector3, rotacao_y: float = 0.0) -> void:
	var raiz := World.no(pai, pos)
	raiz.rotation.y = rotacao_y
	World.caixa(raiz, Vector3(0, 1.05, 0), Vector3(2.6, 0.28, 1.7), Color(0.5, 0.36, 0.2), true, 0, World.mat_madeira(Color(0.5, 0.36, 0.2)))
	for lado in [-0.82, 0.82]:
		World.caixa(raiz, Vector3(0, 1.45, lado), Vector3(2.6, 0.75, 0.12), Color(0.46, 0.32, 0.18), false, 0, World.mat_madeira(Color(0.46, 0.32, 0.18)))
	for lado in [-1.28, 1.28]:
		World.caixa(raiz, Vector3(lado, 1.45, 0), Vector3(0.12, 0.75, 1.7), Color(0.46, 0.32, 0.18), false, 0, World.mat_madeira(Color(0.46, 0.32, 0.18)))
	for lado in [-0.95, 0.95]:
		var roda := World.torus(raiz, Vector3(0, 0.85, lado), 0.62, 0.85, Color(0.4, 0.28, 0.16), 0, World.mat_madeira(Color(0.4, 0.28, 0.16)))
		roda.rotation_degrees = Vector3(0, 0, 0)
		for raio_i in 4:
			var raio := World.caixa(raiz, Vector3(0, 0.85, lado), Vector3(0.09, 1.5, 0.09), Color(0.45, 0.32, 0.19), false, 0, World.mat_madeira(Color(0.45, 0.32, 0.19)))
			raio.rotation_degrees = Vector3(0, 0, float(raio_i) * 45.0)
	World.cilindro(raiz, Vector3(2.1, 0.75, -0.5), 0.07, 2.2, Color(0.45, 0.32, 0.19), false, 0, World.mat_madeira(Color(0.45, 0.32, 0.19))).rotation_degrees = Vector3(0, 0, 72)
	World.cilindro(raiz, Vector3(2.1, 0.75, 0.5), 0.07, 2.2, Color(0.45, 0.32, 0.19), false, 0, World.mat_madeira(Color(0.45, 0.32, 0.19))).rotation_degrees = Vector3(0, 0, 72)
	barril(raiz, Vector3(-0.65, 1.2, 0))
	caixa_madeira(raiz, Vector3(0.65, 1.2, 0.15), 0.4, 0.85)
	World.esfera(raiz, Vector3(0.1, 1.75, -0.4), 0.42, Color(0.85, 0.72, 0.5), 0, World.mat_tecido(Color(0.85, 0.72, 0.5))).scale = Vector3(1, 0.8, 1)

static func poco(pai: Node3D, pos: Vector3) -> void:
	World.cilindro(pai, pos + Vector3(0, 0.65, 0), 1.35, 1.3, Color(0.6, 0.58, 0.54), true, 0, World.mat_pedra(Color(0.6, 0.58, 0.54)), 1.2)
	World.cilindro(pai, pos + Vector3(0, 1.28, 0), 1.12, 0.1, Color(0.1, 0.3, 0.5), false, 0.4)
	for lado in [-1.25, 1.25]:
		World.cilindro(pai, pos + Vector3(lado, 1.8, 0), 0.12, 3.6, Color(0.45, 0.32, 0.19), false, 0, World.mat_madeira(Color(0.45, 0.32, 0.19)))
	World.cilindro(pai, pos + Vector3(0, 3.45, 0), 0.14, 2.9, Color(0.5, 0.36, 0.2), false, 0, World.mat_madeira(Color(0.5, 0.36, 0.2))).rotation_degrees = Vector3(0, 0, 90)
	var teto := World.cone(pai, pos + Vector3(0, 4.25, 0), 2.15, 1.15, Color(0.55, 0.28, 0.16), 0, World.mat_telha(Color(0.55, 0.28, 0.16)), 4)
	teto.rotation_degrees = Vector3(0, 45, 0)
	World.cilindro(pai, pos + Vector3(0, 2.55, 0), 0.035, 1.8, Color(0.7, 0.62, 0.45))
	barril(pai, pos + Vector3(0, 1.55, 0))
	World.lanterna(pai, pos + Vector3(2.2, 0, 1.4), true)

static func tenda(pai: Node3D, pos: Vector3, cor: Color, rotacao_y: float = 0.0) -> void:
	var raiz := World.no(pai, pos)
	raiz.rotation.y = rotacao_y
	var pano := World.cone(raiz, Vector3(0, 1.7, 0), 2.5, 3.4, cor, 0, World.mat_tecido(cor), 9)
	pano.scale = Vector3(1, 1, 0.9)
	World.cilindro(raiz, Vector3(0, 3.7, 0), 0.06, 1.1, Color(0.45, 0.32, 0.19), false, 0, World.mat_madeira(Color(0.45, 0.32, 0.19)))
	World.caixa(raiz, Vector3(0.42, 4.05, 0), Vector3(0.85, 0.45, 0.05), cor.lightened(0.3), false, 0, World.mat_tecido(cor.lightened(0.3)))
	var porta := World.cone(raiz, Vector3(0, 1.0, 2.05), 0.85, 2.0, Color(0.16, 0.12, 0.1), 0, null, 7)
	porta.scale = Vector3(1, 1, 0.45)
	for i_corda in 4:
		var ang := float(i_corda) * PI * 0.5 + 0.6
		World.cilindro(raiz, Vector3(sin(ang) * 2.9, 0.5, cos(ang) * 2.9), 0.05, 1.5, Color(0.7, 0.62, 0.45)).rotation_degrees = Vector3(cos(ang) * 38.0, 0, -sin(ang) * 38.0)

static func estatua(pai: Node3D, pos: Vector3, rotacao_y: float = 0.0, cor: Color = Color(0.82, 0.8, 0.76)) -> void:
	var raiz := World.no(pai, pos)
	raiz.rotation.y = rotacao_y
	World.caixa(raiz, Vector3(0, 0.7, 0), Vector3(2.2, 1.4, 2.2), cor.darkened(0.15), true, 0, World.mat_marmore(cor.darkened(0.15)))
	World.caixa(raiz, Vector3(0, 1.55, 0), Vector3(1.7, 0.35, 1.7), cor, false, 0, World.mat_marmore(cor))
	var mat := World.mat_marmore(cor)
	World.cone(raiz, Vector3(0, 3.1, 0), 0.85, 3.0, cor, 0, mat)
	World.capsula(raiz, Vector3(0, 4.6, 0), 0.52, 1.5, cor, mat)
	World.esfera(raiz, Vector3(0, 5.65, 0), 0.42, cor, 0, mat)
	var braco := World.capsula(raiz, Vector3(0.85, 5.15, 0.25), 0.17, 1.5, cor, mat)
	braco.rotation_degrees = Vector3(-52, 0, -38)
	World.cilindro(raiz, Vector3(1.45, 6.1, 0.85), 0.05, 2.3, cor, false, 0, mat)
	World.esfera(raiz, Vector3(1.45, 7.35, 0.85), 0.3, Color(0.55, 0.85, 1), 1.7)
	var braco2 := World.capsula(raiz, Vector3(-0.8, 4.55, 0.1), 0.17, 1.4, cor, mat)
	braco2.rotation_degrees = Vector3(8, 0, 24)
	for lado_asa in [-1.0, 1.0]:
		var asa := World.caixa(raiz, Vector3(0.95 * lado_asa, 5.2, -0.5), Vector3(1.7, 2.3, 0.14), cor, false, 0, mat)
		asa.rotation_degrees = Vector3(-10, -24 * lado_asa, 32 * lado_asa)

static func cristal_gigante(pai: Node3D, pos: Vector3, cor: Color, escala: float = 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 31.0 + pos.z * 7.0) + 900
	for i in 5:
		var altura := rng.randf_range(2.2, 4.6) * escala * (1.25 if i == 0 else 1.0)
		var cristal := World.cone(pai, pos + Vector3(rng.randf_range(-1.1, 1.1) * escala, altura * 0.42, rng.randf_range(-1.1, 1.1) * escala), rng.randf_range(0.4, 0.75) * escala, altura, cor, 0, World.mat_cristal(cor), 6)
		cristal.rotation_degrees = Vector3(rng.randf_range(-16, 16), rng.randf_range(0, 60), rng.randf_range(-16, 16))
	World.particulas(pai, pos + Vector3(0, 2.2 * escala, 0), cor, 22, 1.6 * escala, 0.8, 2.6, 0.06)
	World.luz(pai, pos + Vector3(0, 2.4 * escala, 0), cor, 1.3, 15.0)

static func cogumelo(pai: Node3D, pos: Vector3, cor: Color, escala: float = 1.0) -> void:
	World.cilindro(pai, pos + Vector3(0, 0.45 * escala, 0), 0.22 * escala, 0.9 * escala, Color(0.9, 0.85, 0.75), false, 0, World.mat_tecido(Color(0.9, 0.85, 0.75)), 0.3 * escala)
	var chapeu := World.esfera(pai, pos + Vector3(0, 0.95 * escala, 0), 0.72 * escala, cor, 0.9)
	chapeu.scale = Vector3(1, 0.55, 1)
	for i_pinta in 5:
		var ang := float(i_pinta) * 1.35
		World.esfera(pai, pos + Vector3(sin(ang) * 0.42 * escala, 1.22 * escala, cos(ang) * 0.42 * escala), 0.1 * escala, Color(1, 1, 1), 0.7).scale = Vector3(1, 0.5, 1)
	World.particulas(pai, pos + Vector3(0, 1.1 * escala, 0), cor, 8, 0.55 * escala, 0.45, 1.8, 0.04)

static func fogueira(pai: Node3D, pos: Vector3, com_luz: bool = true) -> OmniLight3D:
	for i_pedra in 9:
		var ang := float(i_pedra) / 9.0 * TAU
		World.esfera(pai, pos + Vector3(sin(ang) * 1.15, 0.22, cos(ang) * 1.15), 0.34, Color(0.48, 0.47, 0.46), 0, World.mat_rocha()).scale = Vector3(1, 0.7, 1)
	for i_tronco in 5:
		var tronco := World.cilindro(pai, pos + Vector3(0, 0.32, 0), 0.13, 1.7, Color(0.36, 0.24, 0.14), false, 0, World.mat_casca(Color(0.36, 0.24, 0.14)))
		tronco.rotation_degrees = Vector3(78, float(i_tronco) * 72.0, 0)
	World.cone(pai, pos + Vector3(0, 0.95, 0), 0.55, 1.5, Color(1, 0.5, 0.14, 0.85), 2.4)
	World.cone(pai, pos + Vector3(0.18, 0.8, 0.12), 0.36, 1.1, Color(1, 0.78, 0.3, 0.9), 2.8)
	World.particulas(pai, pos + Vector3(0, 1.0, 0), Color(1, 0.6, 0.22), 34, 0.5, 1.7, 1.5, 0.06)
	World.particulas(pai, pos + Vector3(0, 2.2, 0), Color(0.55, 0.55, 0.58, 0.6), 14, 0.4, 0.9, 2.8, 0.13)
	for i_banco in 3:
		var ang_banco := float(i_banco) * TAU / 3.0 + 0.5
		var banco := World.cilindro(pai, pos + Vector3(sin(ang_banco) * 2.6, 0.42, cos(ang_banco) * 2.6), 0.34, 2.6, Color(0.44, 0.3, 0.18), true, 0, World.mat_casca(Color(0.44, 0.3, 0.18)))
		banco.rotation_degrees = Vector3(90, -rad_to_deg(ang_banco), 0)
	if com_luz:
		var luz_fogo := World.luz(pai, pos + Vector3(0, 1.6, 0), Color(1, 0.62, 0.3), 1.9, 19.0)
		World.luzes_lanterna.append(luz_fogo)
		return luz_fogo
	return null

static func barraca_mercado(pai: Node3D, pos: Vector3, cor: Color, rotacao_y: float = 0.0) -> void:
	var raiz := World.no(pai, pos)
	raiz.rotation.y = rotacao_y
	World.caixa(raiz, Vector3(0, 1.0, 0), Vector3(3.6, 0.22, 1.9), Color(0.5, 0.36, 0.2), true, 0, World.mat_madeira(Color(0.5, 0.36, 0.2)))
	for dx in [-1.65, 1.65]:
		for dz in [-0.8, 0.8]:
			World.cilindro(raiz, Vector3(dx, 1.7, dz), 0.09, 3.4, Color(0.45, 0.32, 0.19), false, 0, World.mat_madeira(Color(0.45, 0.32, 0.19)))
	var toldo := World.caixa(raiz, Vector3(0, 3.55, 0), Vector3(4.1, 0.14, 2.6), cor, false, 0, World.mat_tecido(cor))
	toldo.rotation_degrees = Vector3(9, 0, 0)
	for i_faixa in 5:
		var faixa := World.caixa(raiz, Vector3(-1.64 + float(i_faixa) * 0.82, 3.58, 0), Vector3(0.42, 0.16, 2.62), Color(0.95, 0.92, 0.85), false, 0, World.mat_tecido(Color(0.95, 0.92, 0.85)))
		faixa.rotation_degrees = Vector3(9, 0, 0)
	var cores_mercadoria := [Color(0.9, 0.3, 0.25), Color(0.95, 0.65, 0.2), Color(0.5, 0.85, 0.4), Color(0.62, 0.42, 0.95), Color(0.4, 0.75, 0.95)]
	for i_item in 8:
		World.esfera(raiz, Vector3(-1.45 + float(i_item) * 0.42, 1.32, 0.45), 0.19, cores_mercadoria[i_item % cores_mercadoria.size()], 0.25)
		World.cilindro(raiz, Vector3(-1.45 + float(i_item) * 0.42, 1.38, -0.42), 0.13, 0.5, cores_mercadoria[(i_item + 2) % cores_mercadoria.size()], false, 0.7)
	barril(raiz, Vector3(2.25, 0, 0.6))
	caixa_madeira(raiz, Vector3(-2.3, 0, 0.5), 0.3, 0.9)
	World.lanterna(raiz, Vector3(2.1, 0, -0.9), false)

# ============================================================ NATUREZA DE BIOMA
static func pinheiro(pai: Node3D, pos: Vector3, escala: float = 1.0, neve: bool = true) -> void:
	World.cilindro(pai, pos + Vector3(0, 1.4 * escala, 0), 0.26 * escala, 2.8 * escala, Color(0.38, 0.26, 0.16), true, 0, World.mat_casca(Color(0.38, 0.26, 0.16)), 0.17 * escala)
	for i_camada in 4:
		var raio := (2.15 - float(i_camada) * 0.45) * escala
		var altura := (2.5 + float(i_camada) * 1.35) * escala
		World.cone(pai, pos + Vector3(0, altura, 0), raio, 2.3 * escala, Color(0.1, 0.34, 0.24), 0, World.mat_folhagem(Color(0.12, 0.38, 0.26)), 11)
		if neve:
			World.cone(pai, pos + Vector3(0, altura + 0.55 * escala, 0), raio * 0.72, 1.25 * escala, Color(0.95, 0.97, 1), 0, World.mat_neve(), 11)

static func arvore_morta(pai: Node3D, pos: Vector3, escala: float = 1.0, cor: Color = Color(0.3, 0.26, 0.24)) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 13.0 + pos.z * 29.0) + 400
	var tronco := World.cilindro(pai, pos + Vector3(0, 2.2 * escala, 0), 0.42 * escala, 4.4 * escala, cor, true, 0, World.mat_casca(cor), 0.16 * escala)
	tronco.rotation_degrees = Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-9, 9))
	for i_galho in 6:
		var ang := rng.randf() * TAU
		var galho := World.cilindro(pai, pos + Vector3(sin(ang) * 1.15 * escala, rng.randf_range(3.4, 4.7) * escala, cos(ang) * 1.15 * escala), 0.1 * escala, rng.randf_range(1.9, 3.1) * escala, cor, false, 0, World.mat_casca(cor), 0.03 * escala)
		galho.rotation_degrees = Vector3(cos(ang) * rng.randf_range(38, 62), 0, -sin(ang) * rng.randf_range(38, 62))
	for i_raiz in 4:
		var ang_raiz := float(i_raiz) * PI * 0.5 + 0.4
		var raiz_arvore := World.cilindro(pai, pos + Vector3(sin(ang_raiz) * 0.85 * escala, 0.32 * escala, cos(ang_raiz) * 0.85 * escala), 0.16 * escala, 1.8 * escala, cor, false, 0, World.mat_casca(cor), 0.05 * escala)
		raiz_arvore.rotation_degrees = Vector3(cos(ang_raiz) * 64.0, 0, -sin(ang_raiz) * 64.0)

static func arvore_sombria(pai: Node3D, pos: Vector3, escala: float = 1.0) -> void:
	arvore_morta(pai, pos, escala, Color(0.2, 0.16, 0.22))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 7.0 - pos.z * 11.0) + 800
	for i_copa in 3:
		var copa := World.esfera(pai, pos + Vector3(rng.randf_range(-1.2, 1.2) * escala, (4.9 + float(i_copa) * 0.8) * escala, rng.randf_range(-1.2, 1.2) * escala), rng.randf_range(1.3, 1.8) * escala, Color(0.13, 0.2, 0.3), 0, World.mat_folhagem(Color(0.16, 0.24, 0.36)))
		copa.scale = Vector3(1.15, 0.72, 1.15)
	World.particulas(pai, pos + Vector3(0, 2.6 * escala, 0), Color(0.55, 0.4, 0.95), 7, 1.3 * escala, 0.4, 2.6, 0.045)

static func palmeira(pai: Node3D, pos: Vector3, escala: float = 1.0) -> void:
	var inclinacao := randf_range(-9.0, 9.0)
	var tronco := World.cilindro(pai, pos + Vector3(0, 2.6 * escala, 0), 0.24 * escala, 5.2 * escala, Color(0.55, 0.42, 0.28), true, 0, World.mat_casca(Color(0.55, 0.42, 0.28)), 0.16 * escala)
	tronco.rotation_degrees = Vector3(inclinacao, 0, inclinacao * 0.6)
	var topo := pos + Vector3(sin(deg_to_rad(inclinacao)) * 2.4 * escala, 5.25 * escala, 0)
	for i_folha in 8:
		var ang := float(i_folha) / 8.0 * TAU
		var folha := World.caixa(pai, topo + Vector3(sin(ang) * 1.65 * escala, 0.32 * escala, cos(ang) * 1.65 * escala), Vector3(0.55, 0.07, 3.5) * escala, Color(0.2, 0.58, 0.28), false, 0, World.mat_folhagem(Color(0.22, 0.6, 0.3)))
		folha.rotation_degrees = Vector3(24.0 * cos(ang), rad_to_deg(ang), -24.0 * sin(ang))
	for i_coco in 4:
		World.esfera(pai, topo + Vector3(sin(float(i_coco) * 1.7) * 0.32 * escala, -0.32 * escala, cos(float(i_coco) * 1.7) * 0.32 * escala), 0.19 * escala, Color(0.42, 0.3, 0.16), 0, World.mat_couro(Color(0.42, 0.3, 0.16)))

static func cacto(pai: Node3D, pos: Vector3, escala: float = 1.0) -> void:
	var mat := World.mat_folhagem(Color(0.24, 0.55, 0.3))
	World.capsula(pai, pos + Vector3(0, 1.35 * escala, 0), 0.42 * escala, 2.9 * escala, Color(0.24, 0.55, 0.3), mat)
	for lado in [-1.0, 1.0]:
		var braco := World.capsula(pai, pos + Vector3(0.72 * lado * escala, 1.65 * escala, 0), 0.26 * escala, 1.5 * escala, Color(0.24, 0.55, 0.3), mat)
		braco.rotation_degrees = Vector3(0, 0, 26 * lado)
	World.esfera(pai, pos + Vector3(0, 2.95 * escala, 0), 0.22 * escala, Color(0.95, 0.45, 0.6), 0.7)

static func coluna_quebrada(pai: Node3D, pos: Vector3, altura: float, cor: Color = Color(0.84, 0.8, 0.72)) -> void:
	World.caixa(pai, pos + Vector3(0, 0.4, 0), Vector3(1.9, 0.8, 1.9), cor.darkened(0.12), true, 0, World.mat_marmore(cor.darkened(0.12)))
	World.cilindro(pai, pos + Vector3(0, 0.8 + altura * 0.5, 0), 0.68, altura, cor, true, 0, World.mat_marmore(cor), 0.62)
	for i_anel in maxi(1, int(altura / 1.6)):
		World.torus(pai, pos + Vector3(0, 1.3 + float(i_anel) * 1.6, 0), 0.62, 0.74, cor.darkened(0.08), 0, World.mat_marmore(cor.darkened(0.08)))
	if altura > 4.5:
		World.caixa(pai, pos + Vector3(0, 1.05 + altura, 0), Vector3(1.8, 0.5, 1.8), cor, false, 0, World.mat_marmore(cor))
	var caida := World.cilindro(pai, pos + Vector3(2.1, 0.66, 0.8), 0.64, 2.6, cor.darkened(0.06), false, 0, World.mat_marmore(cor.darkened(0.06)))
	caida.rotation_degrees = Vector3(90, 0, 24)

# ============================================================ ESTRADAS / PONTES
static func estrada(pai: Node3D, de: Vector3, ate: Vector3, largura: float = 6.0) -> void:
	var meio := (de + ate) * 0.5
	var comprimento := de.distance_to(ate)
	var caminho := World.caixa(pai, meio + Vector3(0, 0.045, 0), Vector3(largura, 0.09, comprimento), Color.WHITE, false, 0, World.mat_caminho())
	caminho.rotation.y = atan2(ate.x - de.x, ate.z - de.z)
	# Pedras de borda e lanternas espaçadas
	var direcao := (ate - de).normalized()
	var perpendicular := Vector3(direcao.z, 0, -direcao.x)
	var passos := int(comprimento / 26.0)
	for i in passos + 1:
		var ponto := de + direcao * (float(i) * 26.0)
		if i % 2 == 0 and i > 0:
			World.lanterna(pai, ponto + perpendicular * (largura * 0.5 + 1.2), i % 6 == 0)
		World.esfera(pai, ponto - perpendicular * (largura * 0.5 + 0.5) + Vector3(0, 0.18, 0), 0.42, Color(0.52, 0.51, 0.49), 0, World.mat_rocha()).scale = Vector3(1, 0.65, 1)

static func ponte(pai: Node3D, centro: Vector3, rotacao_y: float, comprimento: float = 34.0) -> void:
	var raiz := World.no(pai, centro)
	raiz.rotation.y = rotacao_y
	var tabuas := int(comprimento / 1.15)
	for i in tabuas:
		var z := -comprimento * 0.5 + float(i) * 1.15
		var arco := sin(float(i) / float(maxi(tabuas - 1, 1)) * PI) * 1.5
		World.caixa(raiz, Vector3(0, 1.1 + arco, z), Vector3(4.6, 0.22, 1.02), Color(0.52, 0.38, 0.22), true, 0, World.mat_madeira(Color(0.52, 0.38, 0.22)))
	for lado in [-2.15, 2.15]:
		for i in 9:
			var z := -comprimento * 0.5 + float(i) * (comprimento / 8.0)
			var arco := sin(float(i) / 8.0 * PI) * 1.5
			World.cilindro(raiz, Vector3(lado, 1.85 + arco, z), 0.11, 1.7, Color(0.45, 0.32, 0.19), false, 0, World.mat_madeira(Color(0.45, 0.32, 0.19)))
		var corrimao := World.cilindro(raiz, Vector3(lado, 2.85, 0), 0.09, comprimento, Color(0.5, 0.36, 0.2), false, 0, World.mat_madeira(Color(0.5, 0.36, 0.2)))
		corrimao.rotation_degrees = Vector3(90, 0, 0)
	for z_pilar in [-comprimento * 0.32, 0.0, comprimento * 0.32]:
		World.cilindro(raiz, Vector3(-1.8, 0.2, z_pilar), 0.34, 2.6, Color(0.42, 0.3, 0.18), false, 0, World.mat_casca(Color(0.42, 0.3, 0.18)))
		World.cilindro(raiz, Vector3(1.8, 0.2, z_pilar), 0.34, 2.6, Color(0.42, 0.3, 0.18), false, 0, World.mat_casca(Color(0.42, 0.3, 0.18)))
	World.lanterna(raiz, Vector3(-2.9, 0.6, -comprimento * 0.5), true)
	World.lanterna(raiz, Vector3(2.9, 0.6, comprimento * 0.5), false)

# ============================================================ BIOMAS
static func _disco_chao(pai: Node3D, centro: Vector3, raio: float, mat: Material) -> void:
	World.cilindro(pai, centro + Vector3(0, 0.05, 0), raio, 0.12, Color.WHITE, false, 0, mat)

static func montar_biomas(pai: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	# ---------- Floresta Sombria (oeste) ----------
	var floresta := Vector3(-215, 0, -45)
	_disco_chao(pai, floresta, 58.0, World.mat_folhagem(Color(0.14, 0.24, 0.22)))
	for i in 34:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(8.0, 52.0)
		arvore_sombria(pai, floresta + Vector3(sin(ang) * dist, 0, cos(ang) * dist), rng.randf_range(0.9, 1.6))
	for i in 16:
		var ang := rng.randf() * TAU
		cogumelo(pai, floresta + Vector3(sin(ang) * rng.randf_range(6, 48), 0, cos(ang) * rng.randf_range(6, 48)), Color(0.62, 0.42, 0.98), rng.randf_range(0.8, 1.9))
	cristal_gigante(pai, floresta + Vector3(6, 0, -8), Color(0.62, 0.42, 1), 1.3)
	World.particulas(pai, floresta + Vector3(0, 3.0, 0), Color(0.5, 0.45, 0.75, 0.55), 60, 34.0, 0.35, 5.0, 0.16)
	placa(pai, Vector3(-162, 0, -38), "Floresta Sombria\n⚠ perigo", -PI * 0.5)
	# ---------- Deserto de Vulcan (leste) ----------
	var deserto := Vector3(222, 0, 58)
	_disco_chao(pai, deserto, 62.0, World.mat_areia())
	for i in 14:
		var ang := rng.randf() * TAU
		var duna := World.esfera(pai, deserto + Vector3(sin(ang) * rng.randf_range(18, 54), -1.2, cos(ang) * rng.randf_range(18, 54)), rng.randf_range(9, 17), Color.WHITE, 0, World.mat_areia())
		duna.scale = Vector3(1.35, 0.24, 1)
	var piramide := World.cone(pai, deserto + Vector3(16, 11, -18), 24.0, 22.0, Color(0.82, 0.7, 0.5), 0, World.mat_tijolo(Color(0.85, 0.72, 0.52)), 4)
	piramide.rotation_degrees = Vector3(0, 45, 0)
	World.esfera(pai, deserto + Vector3(16, 23.2, -18), 1.1, Color(1, 0.82, 0.35), 1.6, World.mat_metal(Color(1, 0.82, 0.35)))
	World.caixa(pai, deserto + Vector3(16, 2.6, 3.5), Vector3(4.2, 5.2, 1.2), Color(0.2, 0.15, 0.1), true)
	estatua(pai, deserto + Vector3(4, 0, 8), 0.5, Color(0.85, 0.74, 0.55))
	estatua(pai, deserto + Vector3(28, 0, 8), -0.5, Color(0.85, 0.74, 0.55))
	# Oásis
	_disco_chao(pai, deserto + Vector3(-24, 0.06, 22), 11.0, World.mat_areia())
	World.cilindro(pai, deserto + Vector3(-24, 0.16, 22), 8.6, 0.16, Color.WHITE, false, 0, World.mat_agua_shader(Color(0.05, 0.35, 0.42), Color(0.4, 0.85, 0.8)))
	for i in 7:
		var ang := float(i) / 7.0 * TAU
		palmeira(pai, deserto + Vector3(-24 + sin(ang) * 11.5, 0, 22 + cos(ang) * 11.5), rng.randf_range(0.9, 1.25))
	for i in 12:
		var ang := rng.randf() * TAU
		cacto(pai, deserto + Vector3(sin(ang) * rng.randf_range(14, 52), 0, cos(ang) * rng.randf_range(14, 52)), rng.randf_range(0.8, 1.5))
	placa(pai, Vector3(166, 0, 46), "Deserto de Vulcan\n⚠ perigo", PI * 0.5)
	# ---------- Montanhas Nevadas (norte) ----------
	var neve_centro := Vector3(0, 0, -242)
	_disco_chao(pai, neve_centro, 64.0, World.mat_neve())
	for i in 9:
		var ang := float(i) / 9.0 * TAU + 0.3
		var pos_pico := neve_centro + Vector3(sin(ang) * rng.randf_range(34, 56), 0, cos(ang) * rng.randf_range(30, 50))
		var altura_pico := rng.randf_range(24, 40)
		World.cone(pai, pos_pico + Vector3(0, altura_pico * 0.5, 0), rng.randf_range(15, 22), altura_pico, Color.WHITE, 0, World.mat_rocha(Color(0.5, 0.53, 0.6)), 9)
		World.cone(pai, pos_pico + Vector3(0, altura_pico * 0.85, 0), 6.5, altura_pico * 0.32, Color.WHITE, 0, World.mat_neve(), 9)
	for i in 30:
		var ang := rng.randf() * TAU
		pinheiro(pai, neve_centro + Vector3(sin(ang) * rng.randf_range(10, 54), 0, cos(ang) * rng.randf_range(10, 50)), rng.randf_range(0.9, 1.7), true)
	World.cilindro(pai, neve_centro + Vector3(-16, 0.14, 18), 13.0, 0.16, Color(0.75, 0.88, 0.98), false, 0, World.mat_marmore(Color(0.8, 0.9, 0.98)))
	cristal_gigante(pai, neve_centro + Vector3(14, 0, 10), Color(0.55, 0.85, 1), 1.15)
	placa(pai, Vector3(8, 0, -182), "Montanhas Nevadas\n⚠ perigo", PI)
	# Cachoeira da montanha
	var penhasco := Vector3(42, 0, -208)
	World.caixa(pai, penhasco + Vector3(0, 9, -4), Vector3(17, 18, 9), Color.WHITE, true, 0, World.mat_rocha(Color(0.48, 0.5, 0.55)))
	var queda := World.caixa(pai, penhasco + Vector3(0, 8.2, 1.2), Vector3(5.2, 16.5, 0.5), Color.WHITE, false, 0, World.mat_agua_shader(Color(0.35, 0.65, 0.9), Color(0.85, 0.96, 1)))
	queda.rotation_degrees = Vector3(4, 0, 0)
	World.cilindro(pai, penhasco + Vector3(0, 0.16, 7), 8.5, 0.18, Color.WHITE, false, 0, World.mat_agua_shader(Color(0.08, 0.35, 0.55), Color(0.5, 0.85, 0.95)))
	World.particulas(pai, penhasco + Vector3(0, 1.2, 3.2), Color(0.85, 0.95, 1, 0.8), 55, 3.2, 1.5, 1.6, 0.09)
	World.particulas(pai, penhasco + Vector3(0, 9, 2.2), Color(0.8, 0.93, 1, 0.7), 40, 2.2, 0.7, 2.2, 0.07)
	# ---------- Pântano das Brumas (sudoeste) ----------
	var pantano := Vector3(-208, 0, 208)
	_disco_chao(pai, pantano, 56.0, World.mat_folhagem(Color(0.2, 0.32, 0.2)))
	for i in 7:
		var ang := rng.randf() * TAU
		World.cilindro(pai, pantano + Vector3(sin(ang) * rng.randf_range(6, 40), 0.13, cos(ang) * rng.randf_range(6, 40)), rng.randf_range(7, 14), 0.16, Color.WHITE, false, 0, World.mat_agua_shader(Color(0.08, 0.2, 0.14), Color(0.3, 0.5, 0.3)))
	for i in 22:
		var ang := rng.randf() * TAU
		arvore_morta(pai, pantano + Vector3(sin(ang) * rng.randf_range(8, 50), 0, cos(ang) * rng.randf_range(8, 50)), rng.randf_range(0.9, 1.5), Color(0.3, 0.32, 0.26))
	for i in 14:
		var ang := rng.randf() * TAU
		cogumelo(pai, pantano + Vector3(sin(ang) * rng.randf_range(5, 44), 0, cos(ang) * rng.randf_range(5, 44)), Color(0.45, 0.95, 0.6), rng.randf_range(0.7, 1.7))
	World.particulas(pai, pantano + Vector3(0, 2.6, 0), Color(0.75, 0.85, 0.78, 0.5), 70, 36.0, 0.3, 5.5, 0.2)
	World.particulas(pai, pantano + Vector3(0, 1.8, 0), Color(0.65, 1, 0.55), 40, 30.0, 0.5, 4.0, 0.05)
	placa(pai, Vector3(-158, 0, 168), "Pântano das Brumas\n⚠ perigo", -PI * 0.75)
	# ---------- Ruínas Antigas + arena do chefe (nordeste) ----------
	var ruinas := Vector3(218, 0, -202)
	_disco_chao(pai, ruinas, 52.0, World.mat_marmore(Color(0.8, 0.76, 0.68)))
	_disco_chao(pai, ruinas + Vector3(0, 0.08, 0), 30.0, World.mat_caminho())
	var anel_arena := World.torus(pai, ruinas + Vector3(0, 0.35, 0), 27.5, 29.0, Color(1, 0.5, 0.18), 1.1)
	anel_arena.scale = Vector3(1, 1, 0.35)
	for i in 12:
		var ang := float(i) / 12.0 * TAU
		coluna_quebrada(pai, ruinas + Vector3(sin(ang) * 24.0, 0, cos(ang) * 24.0), rng.randf_range(2.2, 7.5))
	for i in 8:
		var ang := rng.randf() * TAU
		coluna_quebrada(pai, ruinas + Vector3(sin(ang) * rng.randf_range(34, 48), 0, cos(ang) * rng.randf_range(34, 48)), rng.randf_range(1.6, 5.5))
	estatua(pai, ruinas + Vector3(-15, 0, 14), 0.7, Color(0.78, 0.74, 0.68))
	estatua(pai, ruinas + Vector3(15, 0, 14), -0.7, Color(0.78, 0.74, 0.68))
	# Rio de lava ao redor da arena
	for i in 10:
		var ang := float(i) / 10.0 * TAU + 0.31
		World.cilindro(pai, ruinas + Vector3(sin(ang) * 33.5, 0.14, cos(ang) * 33.5), rng.randf_range(3.4, 5.2), 0.18, Color.WHITE, false, 0, World.mat_lava())
	cristal_gigante(pai, ruinas + Vector3(-20, 0, -16), Color(1, 0.5, 0.2), 1.2)
	cristal_gigante(pai, ruinas + Vector3(20, 0, -16), Color(1, 0.5, 0.2), 1.2)
	World.rotulo(pai, ruinas + Vector3(0, 17, 0), "Ruínas Antigas", Color(1, 0.8, 0.55), 128)
	placa(pai, Vector3(172, 0, -162), "Ruínas Antigas\n☠ CHEFE", PI * 0.75)
	# ---------- Praia das Conchas (oeste) ----------
	var praia := Vector3(-248, 0, 112)
	_disco_chao(pai, praia, 54.0, World.mat_areia())
	World.cilindro(pai, praia + Vector3(-34, 0.13, 0), 42.0, 0.16, Color.WHITE, false, 0, World.mat_agua_shader(Color(0.05, 0.32, 0.55), Color(0.45, 0.85, 0.9)))
	for i in 10:
		var ang := rng.randf_range(-1.2, 1.2)
		palmeira(pai, praia + Vector3(sin(ang) * rng.randf_range(8, 38), 0, cos(ang) * rng.randf_range(8, 38)), rng.randf_range(0.9, 1.35))
	for i_barco in 3:
		var barco := World.no(pai, praia + Vector3(-16.0 + float(i_barco) * 15.0, 0.3, -22.0 + float(i_barco) * 17.0))
		barco.rotation.y = rng.randf_range(-0.7, 0.7)
		World.caixa(barco, Vector3(0, 1.0, 0), Vector3(3.4, 1.7, 9), Color(0.48, 0.34, 0.2), true, 0, World.mat_madeira(Color(0.48, 0.34, 0.2)))
		var proa := World.cone(barco, Vector3(0, 1.0, 5.6), 1.7, 3.2, Color(0.48, 0.34, 0.2), 0, World.mat_madeira(Color(0.48, 0.34, 0.2)), 4)
		proa.rotation_degrees = Vector3(90, 45, 0)
		World.cilindro(barco, Vector3(0, 5.2, 0), 0.16, 8.6, Color(0.4, 0.28, 0.16), false, 0, World.mat_madeira(Color(0.4, 0.28, 0.16)))
		World.caixa(barco, Vector3(0, 6.1, 0.35), Vector3(4.6, 5.2, 0.14), Color(0.94, 0.9, 0.82), false, 0, World.mat_tecido(Color(0.94, 0.9, 0.82)))
		World.caixa(barco, Vector3(0, 6.1, 0.45), Vector3(1.1, 5.2, 0.1), Color(0.72, 0.3, 0.28), false, 0, World.mat_tecido(Color(0.72, 0.3, 0.28)))
	placa(pai, Vector3(-198, 0, 96), "Praia das Conchas", -PI * 0.5)
	# ---------- Aldeia do Lago (zona segura) ----------
	var aldeia := Vector3(-70, 0, 126)
	_disco_chao(pai, aldeia, 30.0, World.mat_caminho())
	var cores_aldeia := [Color(0.88, 0.8, 0.66), Color(0.8, 0.84, 0.74), Color(0.86, 0.74, 0.64), Color(0.78, 0.8, 0.86)]
	for i in 4:
		var ang := float(i) / 4.0 * TAU + 0.4
		World.casa(pai, aldeia + Vector3(sin(ang) * 19.0, 0, cos(ang) * 19.0), cores_aldeia[i], Color(0.3, 0.45, 0.5), -ang + PI)
	poco(pai, aldeia)
	barraca_mercado(pai, aldeia + Vector3(11, 0, 7), Color(0.2, 0.55, 0.5), -0.6)
	barraca_mercado(pai, aldeia + Vector3(-11, 0, 8), Color(0.75, 0.42, 0.2), 0.7)
	placa(pai, aldeia + Vector3(0, 0, -27), "Aldeia do Lago\n🛡️ zona segura", PI)
	# ---------- Santuário dos Viajantes (zona segura) ----------
	var santuario := Vector3(152, 0, 168)
	_disco_chao(pai, santuario, 28.0, World.mat_caminho())
	fogueira(pai, santuario)
	tenda(pai, santuario + Vector3(-13, 0, -6), Color(0.72, 0.42, 0.24), 0.8)
	tenda(pai, santuario + Vector3(13, 0, -8), Color(0.3, 0.48, 0.62), -0.7)
	tenda(pai, santuario + Vector3(2, 0, 15), Color(0.42, 0.6, 0.36), PI)
	estatua(pai, santuario + Vector3(-9, 0, 11), 0.4)
	estatua(pai, santuario + Vector3(10, 0, 11), -0.4)
	carroca(pai, santuario + Vector3(-16, 0, 9), 0.9)
	placa(pai, santuario + Vector3(-24, 0, -14), "Santuário dos Viajantes\n🛡️ zona segura", -PI * 0.7)
	# ---------- Cidade principal: mercado, estátuas e props ----------
	barraca_mercado(pai, Vector3(17, 0, 20), Color(0.55, 0.25, 0.55), -0.5)
	barraca_mercado(pai, Vector3(-17, 0, 20), Color(0.75, 0.3, 0.25), 0.5)
	barraca_mercado(pai, Vector3(20, 0, -14), Color(0.25, 0.5, 0.65), -1.9)
	estatua(pai, Vector3(-11, 0, -11), 0.78)
	estatua(pai, Vector3(11, 0, -11), -0.78)
	poco(pai, Vector3(-24, 0, 38))
	carroca(pai, Vector3(26, 0, 42), -0.4)
	carroca(pai, Vector3(-30, 0, 14), 1.2)
	for i_prop in 12:
		var ang := rng.randf() * TAU
		var pos_prop := Vector3(sin(ang) * rng.randf_range(16, 44), 0, 18.0 + cos(ang) * rng.randf_range(12, 34))
		if i_prop % 2 == 0:
			barril(pai, pos_prop)
		else:
			caixa_madeira(pai, pos_prop, rng.randf() * TAU, rng.randf_range(0.85, 1.25))
	cristal_gigante(pai, Vector3(38, 0, -34), Color(0.55, 0.8, 1), 0.95)
	cristal_gigante(pai, Vector3(-42, 0, -20), Color(0.75, 0.5, 1), 0.85)
	placa(pai, Vector3(7, 0, 58), "Cidade Principal\n🛡️ zona segura", 0.0)
	placa(pai, Vector3(7, 0, -58), "Escola de Magia ↑\nMontanhas Nevadas ↑↑", PI)
	placa(pai, Vector3(58, 0, 7), "Deserto →\nRuínas ↗", PI * 0.5)
	placa(pai, Vector3(-58, 0, 7), "← Floresta Sombria\n← Praia", -PI * 0.5)
	# ---------- Estradas para os biomas + ponte do lago ----------
	estrada(pai, Vector3(-40, 0, -40), floresta + Vector3(46, 0, 4))
	estrada(pai, Vector3(48, 0, 30), deserto + Vector3(-52, 0, -6))
	estrada(pai, Vector3(0, 0, -150), neve_centro + Vector3(0, 0, 52))
	estrada(pai, Vector3(-70, 0, 100), pantano + Vector3(42, 0, -34))
	estrada(pai, Vector3(95, 0, -120), ruinas + Vector3(-40, 0, 34))
	estrada(pai, Vector3(-120, 0, 92), praia + Vector3(42, 0, -6))
	estrada(pai, Vector3(40, 0, 70), santuario + Vector3(-20, 0, -18))
	ponte(pai, Vector3(-70, 0, 70), PI * 0.5, 58.0)
	ponte(pai, Vector3(42, 0, -196), 0.0, 26.0)
	# Cristais e cogumelos mágicos espalhados pelo mundo expandido
	for i in 18:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(90.0, 265.0)
		var pos_cristal := Vector3(sin(ang) * dist, 0, cos(ang) * dist)
		if pos_cristal.distance_to(Vector3(0, 0, 16)) < 70.0:
			continue
		cristal_gigante(pai, pos_cristal, [Color(0.55, 0.8, 1), Color(0.75, 0.5, 1), Color(0.5, 0.95, 0.65)][i % 3], rng.randf_range(0.55, 1.05))
	for i in 24:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(70.0, 260.0)
		cogumelo(pai, Vector3(sin(ang) * dist, 0, cos(ang) * dist), [Color(0.62, 0.42, 0.98), Color(0.45, 0.95, 0.6), Color(0.95, 0.55, 0.7)][i % 3], rng.randf_range(0.7, 1.6))
