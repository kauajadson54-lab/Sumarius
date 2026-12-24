extends Node3D
## SUMARIUS — RPG de ação de magia em terceira pessoa (Godot 4, OpenGL ES 3.0).
## Mundo, jogador, HUD, combate, honra, grimório, multiplayer e admin
## são montados por código para o projeto abrir sem assets externos.

const Spells := preload("res://scripts/spells.gd")
const World := preload("res://scripts/world.gd")

# ============================================================
# PAINEL ADMIN — TROQUE ESTA SENHA antes de publicar o jogo!
# É apenas um placeholder de desenvolvimento, não um segredo real.
# ============================================================
const SENHA_ADMIN := "troque-esta-senha"

const PORTA_MULTIPLAYER := 7777
const CAMINHO_SAVE := "user://sumarius_save.json"

# --- Estado do jogador ---
var nome_jogador := "Bruxo"
var nivel := 1
var xp := 0
var vida := 100.0
var vida_max := 100.0
var mana := 100.0
var mana_max := 100.0
var honra := 0 # -100..+100
var cristais := 60
var treino := 0 # alvos de treino atingidos na Escola
var missoes_feitas := 0
var dominios := 0
var varinha_atual := 0
var varinhas_desbloqueadas: Array = [0]
var cor_manto := Color(0.25, 0.2, 0.55)
var relacoes := {"Ordem da Luz": 0, "Cabala de Merlin": 0, "Terras de Vulcan": 0}

# --- Mundo / combate ---
var jogador: CharacterBody3D
var visual_jogador: Node3D
var manto_mesh: MeshInstance3D
var aura: OmniLight3D
var camera: Camera3D
var sol: DirectionalLight3D
var ambiente: WorldEnvironment
var yaw := 0.0
var pitch := -0.32
var velocidade_base := 9.0
var voando := false
var mana_infinita := false
var modo_deus := false
var escudo_ate := 0.0
var catalogo: Array = []
var magia_equipada := 0
var cooldowns := {}
var projeteis: Array = []
var guardioes: Array = []
var alvos: Array = []
var zonas: Array = []
var invocacao: Dictionary = {}
var tempo := 0.0
var qualidade := "Alto"
var inimigos: Array = []
var nuvens: Array = []
var vegetacao: Node3D
var agua_material: StandardMaterial3D
var partes_jogador: Dictionary = {}
var partes_remotos := {}
var fase_anim := 0.0
var conjurando_ate := 0.0
var timer_minimapa := 0.0

# --- HUD ---
var hud: CanvasLayer
var barra_vida: ProgressBar
var barra_mana: ProgressBar
var barra_xp: ProgressBar
var barra_honra: ProgressBar
var barra_dominio: ProgressBar
var rotulo_status: Label
var rotulo_missao: Label
var rotulo_anuncio: Label
var rotulo_magia: Label
var painel_menu: PanelContainer
var painel_grimorio: PanelContainer
var lista_grimorio: VBoxContainer
var rotulo_grimorio_info: Label
var painel_admin: PanelContainer
var campo_senha: LineEdit
var caixa_admin_funcoes: VBoxContainer
var campo_ip: LineEdit
var campo_nome: LineEdit
var rotulo_multi: Label
var joystick_base: Control
var joystick_visual: JoystickVisual
var minimapa: Minimapa
var joystick_vetor := Vector2.ZERO
var joystick_ativo := false
var toque_olhar_id := -1
var ultima_pos_toque := Vector2.ZERO

# --- Multiplayer ---
var pares_remotos := {} # peer_id -> Node3D
var timer_sync := 0.0

# ============================================================ CONTROLES DESENHADOS (HUD)
class Minimapa:
	extends Control
	var jogador_pos := Vector2.ZERO
	var zonas_pos: Array = []
	var inimigos_pos: Array = []
	func _draw() -> void:
		var centro := size * 0.5
		var raio := minf(size.x, size.y) * 0.48
		draw_circle(centro, raio, Color(0.05, 0.1, 0.14, 0.72))
		draw_arc(centro, raio, 0, TAU, 48, Color(0.95, 0.78, 0.38, 0.95), 2.5)
		draw_arc(centro, raio * 0.62, 0, TAU, 40, Color(1, 1, 1, 0.14), 1.0)
		for z in zonas_pos:
			var p: Vector2 = centro + (z["pos"] as Vector2) / 175.0 * raio
			draw_circle(p, 7.0, z["cor"])
			draw_arc(p, 7.0, 0, TAU, 20, Color(1, 1, 1, 0.7), 1.2)
		for e in inimigos_pos:
			var p2: Vector2 = centro + (e as Vector2) / 175.0 * raio
			if centro.distance_to(p2) < raio - 3.0:
				draw_circle(p2, 3.2, Color(1, 0.3, 0.3, 0.95))
		var pj: Vector2 = centro + jogador_pos / 175.0 * raio
		draw_circle(pj, 5.5, Color.WHITE)
		draw_arc(pj, 8.5, 0, TAU, 24, Color(1, 0.88, 0.45), 2.0)

class JoystickVisual:
	extends Control
	var vetor := Vector2.ZERO
	var ativo := false
	func _draw() -> void:
		var centro := size * 0.5
		draw_circle(centro, 78.0, Color(0.06, 0.08, 0.16, 0.42))
		draw_arc(centro, 78.0, 0, TAU, 48, Color(0.95, 0.78, 0.38, 0.75), 2.5)
		draw_arc(centro, 52.0, 0, TAU, 40, Color(1, 1, 1, 0.16), 1.2)
		var knob := centro + vetor * 52.0
		draw_circle(knob, 34.0, Color(0.32, 0.24, 0.62, 0.88) if ativo else Color(0.22, 0.2, 0.42, 0.78))
		draw_arc(knob, 34.0, 0, TAU, 36, Color(1, 0.86, 0.48, 0.95), 2.5)
		draw_circle(knob + Vector2(-9, -11), 9.0, Color(1, 1, 1, 0.35))

class MiraVisual:
	extends Control
	func _draw() -> void:
		var c := size * 0.5
		draw_arc(c, 13.0, 0, TAU, 32, Color(1, 0.88, 0.5, 0.9), 2.0)
		draw_circle(c, 2.4, Color(1, 0.95, 0.75, 0.98))
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(c + d * 17.0, c + d * 25.0, Color(1, 0.88, 0.5, 0.85), 2.2)


func _ready() -> void:
	randomize()
	catalogo = Spells.catalogo()
	_montar_ambiente()
	_montar_mundo()
	_montar_jogador()
	_montar_zonas_e_guardioes()
	_montar_inimigos()
	_montar_hud()
	_carregar_save()
	_aplicar_qualidade("Alto")
	_atualizar_hud()
	_anunciar("✦ Bem-vindo a Sumarius! Domine as áreas, derrote monstros e forje sua honra.")
	multiplayer.peer_connected.connect(_ao_conectar_par)
	multiplayer.peer_disconnected.connect(_ao_desconectar_par)

# ============================================================ AMBIENTE
func _montar_ambiente() -> void:
	ambiente = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var ceu := Sky.new()
	var mat_ceu := ProceduralSkyMaterial.new()
	mat_ceu.sky_top_color = Color(0.1, 0.32, 0.72)
	mat_ceu.sky_horizon_color = Color(0.78, 0.82, 0.88)
	mat_ceu.sky_curve = 0.09
	mat_ceu.sky_energy_multiplier = 1.15
	mat_ceu.ground_bottom_color = Color(0.1, 0.16, 0.11)
	mat_ceu.ground_horizon_color = Color(0.62, 0.64, 0.58)
	mat_ceu.sun_angle_max = 24.0
	mat_ceu.sun_curve = 0.06
	ceu.sky_material = mat_ceu
	env.sky = ceu
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.72, 0.79, 0.88)
	env.fog_light_energy = 0.9
	env.fog_sun_scatter = 0.35
	env.fog_depth_begin = 65.0
	env.fog_depth_end = 285.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.03
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.18
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	ambiente.environment = env
	add_child(ambiente)
	sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, -38, 0)
	sol.light_color = Color(1, 0.94, 0.84)
	sol.light_energy = 1.35
	sol.shadow_enabled = true
	sol.shadow_opacity = 0.72
	sol.shadow_blur = 1.4
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sol.directional_shadow_max_distance = 190.0
	add_child(sol)
	# Nuvens volumétricas simples deslizando pelo céu
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 18:
		var pos := Vector3(rng.randf_range(-220, 220), rng.randf_range(52, 78), rng.randf_range(-220, 220))
		nuvens.append(World.nuvem(self, pos, rng.randf_range(1.1, 2.3)))

func _aplicar_qualidade(nivel_qualidade: String) -> void:
	qualidade = nivel_qualidade
	var vp := get_viewport()
	var env := ambiente.environment
	match nivel_qualidade:
		"Baixo":
			vp.scaling_3d_scale = 0.62
			vp.msaa_3d = Viewport.MSAA_DISABLED
			sol.shadow_enabled = false
			env.glow_enabled = false
			env.fog_depth_begin = 45.0
			env.fog_depth_end = 190.0
			if vegetacao:
				vegetacao.visible = false
		"Médio":
			vp.scaling_3d_scale = 0.82
			vp.msaa_3d = Viewport.MSAA_2X
			sol.shadow_enabled = true
			sol.directional_shadow_max_distance = 120.0
			env.glow_enabled = false
			env.fog_depth_begin = 60.0
			env.fog_depth_end = 250.0
			if vegetacao:
				vegetacao.visible = true
		"Alto":
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_4X
			sol.shadow_enabled = true
			sol.directional_shadow_max_distance = 190.0
			env.glow_enabled = true
			env.fog_depth_begin = 65.0
			env.fog_depth_end = 285.0
			if vegetacao:
				vegetacao.visible = true
		"Ultra":
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_8X
			sol.shadow_enabled = true
			sol.directional_shadow_max_distance = 260.0
			env.glow_enabled = true
			env.fog_depth_begin = 85.0
			env.fog_depth_end = 340.0
			if vegetacao:
				vegetacao.visible = true
	_anunciar("Qualidade gráfica: " + nivel_qualidade + " (OpenGL)")

func _montar_mundo() -> void:
	# Chão com textura de grama, lago animado, caminhos de pedra e praça
	World.caixa(self, Vector3(0, -0.5, 0), Vector3(340, 1, 340), Color.WHITE, true, 0, World.mat_grama())
	World.cilindro(self, Vector3(-70, 0.04, 70), 28.5, 0.1, Color(0.82, 0.74, 0.55), false, 0, World._material_texturizado("areia", Color(0.68, 0.58, 0.4), Color(0.9, 0.82, 0.62), 0.18, 17, 4.0, 0.95))
	agua_material = World.mat_agua()
	World.cilindro(self, Vector3(-70, 0.12, 70), 26.0, 0.14, Color.WHITE, false, 0, agua_material)
	for i in 9:
		var ang := float(i) / 9.0 * TAU
		var pedra := World.esfera(self, Vector3(-70, 0, 70) + Vector3(sin(ang) * 27.5, 0.25, cos(ang) * 27.5), randf_range(0.7, 1.3), Color(0.5, 0.5, 0.52), 0, World.mat_pedra(Color(0.5, 0.5, 0.52)))
		pedra.scale = Vector3(1, 0.6, 1)
	World.caixa(self, Vector3(0, 0.04, 0), Vector3(8, 0.08, 300), Color.WHITE, false, 0, World.mat_caminho())
	World.caixa(self, Vector3(0, 0.04, 0), Vector3(300, 0.08, 8), Color.WHITE, false, 0, World.mat_caminho())
	for diagonal in [45.0, -45.0, 135.0, -135.0]:
		var caminho := World.caixa(self, Vector3(sin(deg_to_rad(diagonal)) * 68.0, 0.03, cos(deg_to_rad(diagonal)) * 68.0), Vector3(5.5, 0.07, 150), Color.WHITE, false, 0, World.mat_caminho())
		caminho.rotation.y = deg_to_rad(diagonal)
	World.cilindro(self, Vector3(0, 0.07, 0), 13.0, 0.14, Color.WHITE, false, 0, World.mat_pedra(Color(0.66, 0.63, 0.58)))
	World.torus(self, Vector3(0, 0.18, 0), 10.6, 11.4, Color(0.95, 0.78, 0.38), 0.8)
	# Fonte mágica da praça central
	World.cilindro(self, Vector3(0, 0.55, 0), 3.4, 1.1, Color(0.6, 0.6, 0.62), true, 0, World.mat_pedra(Color(0.6, 0.6, 0.62)), 3.0)
	World.cilindro(self, Vector3(0, 1.05, 0), 3.0, 0.16, Color.WHITE, false, 0, agua_material)
	World.cilindro(self, Vector3(0, 2.0, 0), 0.42, 2.2, Color(0.62, 0.62, 0.64), false, 0, World.mat_pedra(Color(0.62, 0.62, 0.64)))
	World.esfera(self, Vector3(0, 3.5, 0), 0.75, Color(0.45, 0.8, 1), 2.2)
	World.luz(self, Vector3(0, 3.8, 0), Color(0.5, 0.8, 1), 1.6, 20.0)
	World.particulas(self, Vector3(0, 3.2, 0), Color(0.55, 0.85, 1), 42, 1.6, 1.1, 2.0, 0.06)
	# Montanhas nevadas ao redor (limite visual do mundo)
	var rng_mont := RandomNumberGenerator.new()
	rng_mont.seed = 777
	for i in 26:
		var ang := float(i) / 26.0 * TAU
		var pos := Vector3(sin(ang) * 168.0, 0, cos(ang) * 168.0)
		var altura := rng_mont.randf_range(28.0, 42.0)
		World.cone(self, pos + Vector3(0, altura * 0.5, 0), rng_mont.randf_range(22.0, 30.0), altura, Color(0.4, 0.44, 0.52), 0, World.mat_pedra(Color(0.4, 0.44, 0.52)), 9)
		World.cone(self, pos + Vector3(0, altura * 0.86, 0), 8.5, altura * 0.3, Color(0.94, 0.96, 1.0), 0, World._material_texturizado("neve", Color(0.82, 0.88, 0.98), Color(1, 1, 1), 0.1, 3, 2.0, 0.55), 9)
	# Floresta espalhada (determinística para todos verem o mesmo mundo)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var arvores := 0
	for i in 220:
		if arvores >= 88:
			break
		var x := rng.randf_range(-155.0, 155.0)
		var z := rng.randf_range(-155.0, 155.0)
		if absf(x) < 15.0 or absf(z) < 15.0:
			continue
		if Vector2(x + 70.0, z - 70.0).length() < 32.0:
			continue
		World.arvore(self, Vector3(x, 0, z), rng.randf_range(0.85, 1.55))
		arvores += 1
	vegetacao = World.vegetacao_espalhada(self)
	# Lanternas ao longo dos caminhos principais (poucas com luz real)
	var lanternas_com_luz := 0
	for eixo in range(-120, 121, 30):
		if eixo == 0:
			continue
		World.lanterna(self, Vector3(5.2, 0, float(eixo)), lanternas_com_luz < 4)
		World.lanterna(self, Vector3(float(eixo), 0, 5.2), false)
		lanternas_com_luz += 1
	# Poeira mágica / vaga-lumes ambientes
	World.particulas(self, Vector3(0, 2.2, 30), Color(1, 0.88, 0.5), 55, 26.0, 0.55, 4.5, 0.055)
	World.particulas(self, Vector3(-45, 2.4, -45), Color(0.65, 0.9, 1), 45, 30.0, 0.5, 4.5, 0.05)
	World.particulas(self, Vector3(55, 2.4, 55), Color(1, 0.62, 0.4), 45, 30.0, 0.5, 4.5, 0.05)
	# Regiões nomeadas
	_regiao_escola(Vector3(0, 0, -95))
	World.castelo(self, Vector3(-95, 0, -95), Color(0.84, 0.79, 0.7), Color(0.78, 0.55, 0.18), 1.15) # Castelo da Aurora
	World.rotulo(self, Vector3(-95, 25, -95), "Castelo da Aurora", Color(1, 0.9, 0.6), 128)
	World.castelo(self, Vector3(95, 0, -95), Color(0.36, 0.33, 0.46), Color(0.32, 0.17, 0.55), 1.15) # Cidadela de Merlin
	World.rotulo(self, Vector3(95, 25, -95), "Cidadela de Merlin", Color(0.82, 0.68, 1), 128)
	World.castelo(self, Vector3(95, 0, 95), Color(0.34, 0.29, 0.26), Color(0.82, 0.3, 0.12), 1.15) # Forja de Vulcan
	World.rotulo(self, Vector3(95, 25, 95), "Forja de Vulcan", Color(1, 0.62, 0.36), 128)
	World.luz(self, Vector3(95, 8, 95), Color(1, 0.45, 0.15), 2.2, 34.0)
	World.particulas(self, Vector3(95, 13, 95), Color(1, 0.55, 0.2), 40, 7.0, 1.5, 2.6, 0.07)
	# Vilarejo central com casas detalhadas
	var cores_casa := [Color(0.86, 0.78, 0.64), Color(0.8, 0.7, 0.6), Color(0.76, 0.8, 0.72), Color(0.88, 0.72, 0.62)]
	var cores_telhado := [Color(0.55, 0.28, 0.16), Color(0.32, 0.36, 0.55), Color(0.5, 0.22, 0.28), Color(0.25, 0.45, 0.35)]
	for i in 8:
		var pos := Vector3(-27.0 + float(i % 4) * 17.0, 0, 28.0 + float(i / 4) * 18.0)
		World.casa(self, pos, cores_casa[i % 4], cores_telhado[i % 4], 0.0 if i < 4 else PI)
	World.rotulo(self, Vector3(0, 14, 36), "Vilarejo de Sumarius", Color.WHITE, 110)

func _regiao_escola(centro: Vector3) -> void:
	World.castelo(self, centro, Color(0.72, 0.68, 0.62), Color(0.2, 0.3, 0.62), 1.3)
	World.rotulo(self, centro + Vector3(0, 27, 0), "Escola de Magia", Color(0.75, 0.85, 1), 140)
	# Alvos de treino (XP) — nenhum inimigo vagando pelo mundo.
	for i in 5:
		var pos := centro + Vector3(-16.0 + float(i) * 8.0, 0, 26.0)
		var alvo := Node3D.new()
		alvo.position = pos
		add_child(alvo)
		World.cilindro(alvo, Vector3(0, 1.0, 0), 0.22, 2.0, Color(0.4, 0.3, 0.18), true)
		var disco := World.cilindro(alvo, Vector3(0, 2.6, 0), 1.15, 0.25, Color(0.9, 0.85, 0.75))
		disco.rotation_degrees = Vector3(90, 0, 0)
		var centro_alvo := World.cilindro(alvo, Vector3(0, 2.6, 0.16), 0.45, 0.1, Color(0.85, 0.2, 0.2), false, 0.6)
		centro_alvo.rotation_degrees = Vector3(90, 0, 0)
		alvos.append({"node": alvo, "pos": pos + Vector3(0, 2.6, 0), "recarga": 0.0})
	# Altares morais: Luz (+honra) e Sombra (-honra). Interagir com E/botão.
	_altar(centro + Vector3(-12, 0, 18), Color(1, 0.92, 0.6), "Altar da Luz\n(+Honra)")
	_altar(centro + Vector3(12, 0, 18), Color(0.55, 0.3, 0.9), "Altar das Sombras\n(-Honra)")

func _altar(pos: Vector3, cor: Color, texto: String) -> void:
	World.cilindro(self, pos + Vector3(0, 0.8, 0), 1.6, 1.6, Color(0.55, 0.53, 0.5), true)
	World.esfera(self, pos + Vector3(0, 2.6, 0), 0.75, cor, 2.4)
	World.luz(self, pos + Vector3(0, 3.2, 0), cor, 1.8, 16.0)
	World.rotulo(self, pos + Vector3(0, 4.6, 0), texto, cor, 72)

func _montar_zonas_e_guardioes() -> void:
	# 5 áreas disputadas próprias, cada uma com facção, portão e guardiões
	# presos DENTRO da área (nenhum inimigo vagando pelo mundo).
	var defs := [
		{"nome": "Escola de Magia", "centro": Vector3(0, 0, -95), "faccao": "Ordem da Luz", "cor": Color(0.45, 0.65, 1)},
		{"nome": "Castelo da Aurora", "centro": Vector3(-95, 0, -95), "faccao": "Ordem da Luz", "cor": Color(1, 0.85, 0.4)},
		{"nome": "Cidadela de Merlin", "centro": Vector3(95, 0, -95), "faccao": "Cabala de Merlin", "cor": Color(0.65, 0.4, 1)},
		{"nome": "Forja de Vulcan", "centro": Vector3(95, 0, 95), "faccao": "Terras de Vulcan", "cor": Color(1, 0.45, 0.2)},
		{"nome": "Porto das Brumas", "centro": Vector3(-95, 0, 95), "faccao": "Terras de Vulcan", "cor": Color(0.5, 0.85, 0.9)},
	]
	# Porto das Brumas: docas e barcos simples junto ao lago.
	for i in 4:
		var pos := Vector3(-118.0 + float(i) * 13.0, 0, 108.0)
		World.caixa(self, pos + Vector3(0, 1.4, 0), Vector3(8, 2.8, 4), Color(0.45, 0.32, 0.2), true)
		World.cilindro(self, pos + Vector3(0, 5.5, 0), 0.18, 8.0, Color(0.35, 0.25, 0.15))
		World.caixa(self, pos + Vector3(0.9, 6.4, 0), Vector3(0.12, 4.6, 3.2), Color(0.92, 0.9, 0.84))
	World.rotulo(self, Vector3(-95, 15, 95), "Porto das Brumas", Color(0.7, 0.95, 1), 120)
	for d in defs:
		var centro: Vector3 = d["centro"]
		var anel := World.cilindro(self, centro + Vector3(0, 0.09, 0), 30.0, 0.18, d["cor"], false, 0.35)
		anel.material_override = World.material(Color(d["cor"], 0.35), 0.4)
		(anel.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var viga := World.portao(self, centro + Vector3(0, 0, 30), d["cor"])
		var zona := {
			"nome": d["nome"], "centro": centro, "raio": 30.0, "faccao": d["faccao"],
			"cor": d["cor"], "dono": "", "progresso": 0.0, "viga": viga, "guardioes_vivos": 0,
		}
		zonas.append(zona)
		_gerar_guardioes(zona, 3)

func _gerar_guardioes(zona: Dictionary, quantidade: int) -> void:
	for i in quantidade:
		var ang := float(i) / float(quantidade) * TAU + randf() * 0.6
		var pos: Vector3 = zona["centro"] + Vector3(sin(ang) * 17.0, 0, cos(ang) * 17.0)
		var g := Node3D.new()
		g.position = pos
		add_child(g)
		var cor: Color = zona["cor"]
		World.cone(g, Vector3(0, 1.7, 0), 1.05, 3.4, Color(0.16, 0.15, 0.22))
		World.esfera(g, Vector3(0, 3.7, 0), 0.55, Color(0.85, 0.82, 0.78))
		World.esfera(g, Vector3(-0.2, 3.8, 0.48), 0.11, cor, 2.6)
		World.esfera(g, Vector3(0.2, 3.8, 0.48), 0.11, cor, 2.6)
		World.cilindro(g, Vector3(0.95, 2.2, 0.3), 0.06, 1.7, Color(0.3, 0.2, 0.12))
		World.esfera(g, Vector3(0.95, 3.15, 0.3), 0.2, cor, 2.4)
		var rotulo_hp := World.rotulo(g, Vector3(0, 4.9, 0), "Guardião", cor, 64)
		guardioes.append({
			"node": g, "zona": zona, "vida": 90.0 + float(nivel) * 12.0,
			"vida_max": 90.0 + float(nivel) * 12.0, "recarga_ataque": 0.0,
			"rotulo": rotulo_hp, "pos_inicial": pos,
		})
		zona["guardioes_vivos"] = int(zona["guardioes_vivos"]) + 1


# ============================================================ INIMIGOS DO MUNDO
func _montar_inimigos() -> void:
	# 21 inimigos espalhados por estradas e arredores das regiões:
	# magos sombrios (projétil), golens (corpo a corpo pesado) e espectros (rápidos).
	var spawns := [
		["mago", Vector3(18, 0, -38)], ["espectro", Vector3(-22, 0, -52)],
		["golem", Vector3(34, 0, -70)], ["mago", Vector3(-48, 0, -30)],
		["espectro", Vector3(52, 0, -44)], ["mago", Vector3(66, 0, -66)],
		["golem", Vector3(-66, 0, -66)], ["espectro", Vector3(-38, 0, 52)],
		["mago", Vector3(24, 0, 58)], ["golem", Vector3(58, 0, 40)],
		["espectro", Vector3(72, 0, 66)], ["mago", Vector3(-58, 0, 34)],
		["golem", Vector3(-34, 0, 118)], ["espectro", Vector3(16, 0, 96)],
		["mago", Vector3(44, 0, 118)], ["espectro", Vector3(-96, 0, 42)],
		["golem", Vector3(112, 0, -34)], ["mago", Vector3(-112, 0, -38)],
		["espectro", Vector3(96, 0, 30)], ["mago", Vector3(-18, 0, 132)],
		["golem", Vector3(8, 0, -132)],
	]
	for spawn in spawns:
		_criar_inimigo(String(spawn[0]), spawn[1])

func _stats_inimigo(tipo: String) -> Dictionary:
	match tipo:
		"mago":
			return {"nome": "Mago Sombrio", "vida": 75.0, "dano": 13.0, "vel": 4.4, "alcance": 21.0, "aggro": 27.0, "xp": 38, "cristais": 9, "recarga": 2.3, "raio_acerto": 1.6, "altura": 3.9}
		"golem":
			return {"nome": "Golem de Pedra", "vida": 195.0, "dano": 19.0, "vel": 2.7, "alcance": 3.6, "aggro": 24.0, "xp": 58, "cristais": 14, "recarga": 1.7, "raio_acerto": 2.3, "altura": 4.1}
		_:
			return {"nome": "Espectro", "vida": 58.0, "dano": 11.0, "vel": 6.6, "alcance": 2.9, "aggro": 29.0, "xp": 32, "cristais": 7, "recarga": 1.25, "raio_acerto": 1.5, "altura": 3.8}

func _criar_inimigo(tipo: String, pos: Vector3) -> void:
	var stats := _stats_inimigo(tipo)
	var escala_vida := 1.0 + float(nivel - 1) * 0.08
	var partes: Dictionary
	match tipo:
		"mago":
			partes = World.mago_sombrio(self)
		"golem":
			partes = World.golem(self)
		_:
			partes = World.espectro(self)
	var raiz := partes["raiz"] as Node3D
	raiz.position = pos
	# Nome + barra de vida flutuante
	var altura := float(stats["altura"])
	World.rotulo(raiz, Vector3(0, altura + 0.55, 0), String(stats["nome"]), Color(1, 0.72, 0.6), 58)
	var barra := Node3D.new()
	barra.position = Vector3(0, altura, 0)
	raiz.add_child(barra)
	var fundo := MeshInstance3D.new()
	var quad_fundo := QuadMesh.new()
	quad_fundo.size = Vector2(1.7, 0.2)
	var mat_fundo := StandardMaterial3D.new()
	mat_fundo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_fundo.albedo_color = Color(0.08, 0.05, 0.08, 0.85)
	mat_fundo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad_fundo.material = mat_fundo
	fundo.mesh = quad_fundo
	barra.add_child(fundo)
	var frente := MeshInstance3D.new()
	var quad_frente := QuadMesh.new()
	quad_frente.size = Vector2(1.62, 0.13)
	var mat_frente := StandardMaterial3D.new()
	mat_frente.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_frente.albedo_color = Color(0.9, 0.28, 0.3)
	quad_frente.material = mat_frente
	frente.mesh = quad_frente
	frente.position = Vector3(0, 0, 0.02)
	barra.add_child(frente)
	inimigos.append({
		"tipo": tipo, "node": raiz, "partes": partes, "stats": stats,
		"vida": float(stats["vida"]) * escala_vida, "vida_max": float(stats["vida"]) * escala_vida,
		"spawn": pos, "destino_patrulha": pos, "timer_patrulha": randf() * 3.0,
		"recarga_ataque": 0.0, "distraido_ate": 0.0, "respawn_em": 0.0,
		"barra": barra, "barra_frente": frente, "fase": randf() * TAU,
	})

func _atualizar_barra_inimigo(e: Dictionary) -> void:
	var fracao := clampf(float(e["vida"]) / float(e["vida_max"]), 0.0, 1.0)
	var frente := e["barra_frente"] as MeshInstance3D
	frente.scale.x = maxf(fracao, 0.001)
	frente.position.x = -(1.0 - fracao) * 0.81

func _ferir_inimigo(e: Dictionary, dano: float) -> void:
	if float(e["vida"]) <= 0.0:
		return
	e["vida"] = float(e["vida"]) - dano
	_atualizar_barra_inimigo(e)
	var raiz := e["node"] as Node3D
	_efeito_esfera(raiz.global_position + Vector3(0, 1.8, 0), Color(1, 0.45, 0.35), 0.9)
	if float(e["vida"]) <= 0.0:
		var stats: Dictionary = e["stats"]
		World.particulas(self, raiz.global_position + Vector3(0, 1.8, 0), Color(0.85, 0.5, 1), 46, 1.1, 3.2, 1.1, 0.08, true)
		raiz.visible = false
		e["respawn_em"] = tempo + 45.0
		cristais += int(stats["cristais"])
		_ganhar_xp(int(stats["xp"]))
		_anunciar("%s derrotado! +%d XP, +%d cristais." % [stats["nome"], int(stats["xp"]), int(stats["cristais"])])
		_atualizar_hud()

func _atualizar_inimigos(delta: float) -> void:
	for e in inimigos:
		var raiz := e["node"] as Node3D
		var stats: Dictionary = e["stats"]
		if float(e["vida"]) <= 0.0:
			if tempo >= float(e["respawn_em"]):
				e["vida"] = e["vida_max"]
				raiz.position = e["spawn"]
				raiz.visible = true
				_atualizar_barra_inimigo(e)
			continue
		e["fase"] = float(e["fase"]) + delta * 6.0
		e["recarga_ataque"] = float(e["recarga_ataque"]) - delta
		var pos_jogador := jogador.global_position
		var dist_jogador := raiz.global_position.distance_to(pos_jogador)
		var dist_spawn := raiz.global_position.distance_to(e["spawn"])
		var distraido := tempo < float(e["distraido_ate"])
		var perseguindo := dist_jogador < float(stats["aggro"]) and dist_spawn < 48.0 and not distraido
		var destino: Vector3
		var velocidade := float(stats["vel"])
		if perseguindo:
			destino = pos_jogador
			if dist_jogador <= float(stats["alcance"]):
				velocidade = 0.0
				_atacar_jogador(e)
		elif dist_spawn > 16.0:
			destino = e["spawn"]
			if dist_spawn < 2.0:
				e["vida"] = minf(float(e["vida_max"]), float(e["vida"]) + delta * 8.0)
				_atualizar_barra_inimigo(e)
		else:
			e["timer_patrulha"] = float(e["timer_patrulha"]) - delta
			if float(e["timer_patrulha"]) <= 0.0:
				e["timer_patrulha"] = randf_range(2.5, 5.0)
				var ang := randf() * TAU
				e["destino_patrulha"] = (e["spawn"] as Vector3) + Vector3(sin(ang), 0, cos(ang)) * randf_range(3.0, 11.0)
			destino = e["destino_patrulha"]
			velocidade *= 0.38
		var direcao := destino - raiz.global_position
		direcao.y = 0
		if direcao.length() > 0.6 and velocidade > 0.0:
			raiz.position += direcao.normalized() * velocidade * delta
			raiz.rotation.y = lerp_angle(raiz.rotation.y, atan2(direcao.x, direcao.z), minf(1.0, delta * 7.0))
		elif perseguindo:
			var olhar := pos_jogador - raiz.global_position
			raiz.rotation.y = lerp_angle(raiz.rotation.y, atan2(olhar.x, olhar.z), minf(1.0, delta * 9.0))
		# Animação por tipo
		var fase := float(e["fase"])
		match String(e["tipo"]):
			"espectro":
				raiz.position.y = 0.55 + sin(fase * 0.9) * 0.28
				raiz.rotation.z = sin(fase * 0.7) * 0.08
			"golem":
				var partes: Dictionary = e["partes"]
				var balanco := sin(fase * 0.75) * (0.5 if velocidade > 0.0 else 0.08)
				(partes["braco_dir"] as Node3D).rotation.x = balanco
				(partes["braco_esq"] as Node3D).rotation.x = -balanco
				raiz.position.y = absf(sin(fase * 0.75)) * 0.08 * (1.0 if velocidade > 0.0 else 0.0)
			"mago":
				raiz.position.y = 0.12 + sin(fase * 0.8) * 0.1
				var braco := (e["partes"] as Dictionary)["braco"] as Node3D
				braco.rotation.x = -0.7 if perseguindo and dist_jogador <= float(stats["alcance"]) + 4.0 else sin(fase * 0.8) * 0.12
		# Barra de vida sempre virada para a câmera
		var barra := e["barra"] as Node3D
		var para_camera := camera.global_position - raiz.global_position
		barra.rotation.y = atan2(para_camera.x, para_camera.z) - raiz.rotation.y

func _atacar_jogador(e: Dictionary) -> void:
	if float(e["recarga_ataque"]) > 0.0:
		return
	var stats: Dictionary = e["stats"]
	e["recarga_ataque"] = float(stats["recarga"])
	var raiz := e["node"] as Node3D
	if String(e["tipo"]) == "mago":
		var no := Node3D.new()
		no.position = raiz.global_position + Vector3(0, 2.9, 0)
		add_child(no)
		World.esfera(no, Vector3.ZERO, 0.34, Color(0.72, 0.35, 1), 3.0)
		World.luz(no, Vector3.ZERO, Color(0.7, 0.35, 1), 1.5, 8.0)
		World.particulas(no, Vector3.ZERO, Color(0.72, 0.4, 1), 14, 0.25, 0.7, 0.8, 0.05)
		var alvo := jogador.global_position + Vector3(0, 1.7, 0)
		projeteis.append({"node": no, "vel": (alvo - no.position).normalized() * 26.0, "dano": float(stats["dano"]) + float(nivel) * 0.6, "vida": 2.6, "cor": Color(0.72, 0.35, 1), "do_inimigo": true})
	else:
		_receber_dano(float(stats["dano"]) + float(nivel) * 0.7)
		_efeito_esfera(jogador.global_position + Vector3(0, 1.7, 0), Color(1, 0.4, 0.3), 1.3)
		_anunciar("%s acertou você!" % stats["nome"])

# ============================================================ JOGADOR
func _montar_jogador() -> void:
	jogador = CharacterBody3D.new()
	jogador.position = Vector3(0, 1.2, 8)
	add_child(jogador)
	var forma := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.55
	capsula.height = 2.5
	forma.shape = capsula
	forma.position = Vector3(0, 1.25, 0)
	jogador.add_child(forma)
	visual_jogador = Node3D.new()
	jogador.add_child(visual_jogador)
	# Personagem humano articulado (rosto, cabelo, túnica, capa, varinha na mão)
	partes_jogador = World.humano(visual_jogador, cor_manto, Color(0.16, 0.13, 0.42))
	(partes_jogador["raiz"] as Node3D).scale = Vector3.ONE * 1.32
	manto_mesh = partes_jogador["peito"]
	aura = World.luz(visual_jogador, Vector3(0, 1.9, 0), Color(1, 0.85, 0.5), 1.05, 9.0)
	camera = Camera3D.new()
	camera.fov = 68.0
	add_child(camera)

func _animar_humano(partes: Dictionary, fase: float, intensidade: float, conjurando: bool, delta: float) -> void:
	# Animação procedural: marcha, respiração, capa e gesto de conjuração.
	var balanco := sin(fase) * 0.75 * intensidade
	var ombro_dir := partes["ombro_dir"] as Node3D
	var ombro_esq := partes["ombro_esq"] as Node3D
	var cotovelo_dir := partes["cotovelo_dir"] as Node3D
	var cotovelo_esq := partes["cotovelo_esq"] as Node3D
	var perna_dir := partes["perna_dir"] as Node3D
	var perna_esq := partes["perna_esq"] as Node3D
	var joelho_dir := partes["joelho_dir"] as Node3D
	var joelho_esq := partes["joelho_esq"] as Node3D
	var cabeca := partes["cabeca"] as Node3D
	var tronco := partes["tronco"] as Node3D
	var capa := partes["capa"] as Node3D
	var alvo_ombro_dir := balanco
	if conjurando:
		alvo_ombro_dir = -2.45 + sin(tempo * 22.0) * 0.14
	ombro_dir.rotation.x = lerpf(ombro_dir.rotation.x, alvo_ombro_dir, minf(1.0, delta * 14.0))
	ombro_esq.rotation.x = lerpf(ombro_esq.rotation.x, -balanco - 0.12 * intensidade, minf(1.0, delta * 12.0))
	cotovelo_dir.rotation.x = lerpf(cotovelo_dir.rotation.x, -0.35 - 0.3 * intensidade if not conjurando else -0.25, minf(1.0, delta * 12.0))
	cotovelo_esq.rotation.x = lerpf(cotovelo_esq.rotation.x, -0.3 - 0.45 * maxf(0.0, sin(fase)), minf(1.0, delta * 12.0))
	perna_dir.rotation.x = -balanco
	perna_esq.rotation.x = balanco
	joelho_dir.rotation.x = maxf(0.0, -sin(fase)) * 0.9 * intensidade
	joelho_esq.rotation.x = maxf(0.0, sin(fase)) * 0.9 * intensidade
	var respiracao := sin(tempo * 1.9) * 0.018 * (1.0 - intensidade)
	tronco.scale = Vector3(1.0 + respiracao, 1.0, 1.0 + respiracao)
	cabeca.rotation.x = sin(fase * 2.0) * 0.045 * intensidade + respiracao * 1.6
	cabeca.rotation.y = sin(tempo * 0.7) * 0.1 * (1.0 - intensidade)
	capa.rotation.x = 0.12 + intensidade * 0.5 + sin(fase * 2.0) * 0.07 * intensidade + sin(tempo * 2.3) * 0.03

func _cor_aura() -> Color:
	if honra >= 75:
		return Color(1, 0.92, 0.55)
	if honra <= -26:
		return Color(0.6, 0.3, 1)
	return Color(1, 0.55, 0.25)

func _physics_process(delta: float) -> void:
	tempo += delta
	_mover_jogador(delta)
	_atualizar_camera(delta)
	_atualizar_guardioes(delta)
	_atualizar_inimigos(delta)
	for nuvem_no in nuvens:
		var n := nuvem_no as Node3D
		n.position.x += delta * 1.15
		if n.position.x > 240.0:
			n.position.x = -240.0
	if agua_material:
		agua_material.uv1_offset.x += delta * 0.018
		agua_material.uv1_offset.y += delta * 0.011
	timer_minimapa += delta
	if minimapa and timer_minimapa > 0.22:
		timer_minimapa = 0.0
		minimapa.jogador_pos = Vector2(jogador.global_position.x, jogador.global_position.z)
		minimapa.zonas_pos = zonas.map(func(z: Dictionary) -> Dictionary: return {"pos": Vector2((z["centro"] as Vector3).x, (z["centro"] as Vector3).z), "cor": z["cor"]})
		var pontos: Array = []
		for e in inimigos:
			if float(e["vida"]) > 0.0:
				var ep: Vector3 = (e["node"] as Node3D).global_position
				pontos.append(Vector2(ep.x, ep.z))
		minimapa.inimigos_pos = pontos
		minimapa.queue_redraw()
	_atualizar_projeteis(delta)
	_atualizar_zonas(delta)
	_regenerar(delta)
	timer_sync += delta
	if timer_sync > 0.12:
		timer_sync = 0.0
		if multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			rpc("_sincronizar", nome_jogador, jogador.global_position, yaw, Spells.titulo_honra(honra))

func _mover_jogador(delta: float) -> void:
	var entrada := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		entrada.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		entrada.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		entrada.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		entrada.x += 1.0
	if joystick_ativo:
		entrada = joystick_vetor
	if Input.is_key_pressed(KEY_Q):
		yaw += 1.9 * delta
	if Input.is_key_pressed(KEY_E):
		yaw -= 1.9 * delta
	var frente := Vector3(sin(yaw), 0, cos(yaw))
	var direita := Vector3(frente.z, 0, -frente.x)
	var direcao := (direita * entrada.x + frente * entrada.y)
	if direcao.length() > 1.0:
		direcao = direcao.normalized()
	var vel := velocidade_base * (1.6 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	jogador.velocity.x = direcao.x * vel
	jogador.velocity.z = direcao.z * vel
	if voando:
		jogador.velocity.y = 0.0
		if Input.is_key_pressed(KEY_SPACE):
			jogador.velocity.y = 8.0
		if Input.is_key_pressed(KEY_CTRL):
			jogador.velocity.y = -8.0
	else:
		if jogador.is_on_floor():
			jogador.velocity.y = -0.5
			if Input.is_key_pressed(KEY_SPACE):
				jogador.velocity.y = 8.5
		else:
			jogador.velocity.y -= 22.0 * delta
	jogador.move_and_slide()
	jogador.global_position.x = clampf(jogador.global_position.x, -160.0, 160.0)
	jogador.global_position.z = clampf(jogador.global_position.z, -160.0, 160.0)
	if jogador.global_position.y < 0.4:
		jogador.global_position.y = 0.4
	if direcao.length() > 0.1:
		visual_jogador.rotation.y = lerp_angle(visual_jogador.rotation.y, atan2(direcao.x, direcao.z), 0.18)
	var velocidade_horizontal := Vector2(jogador.velocity.x, jogador.velocity.z).length()
	var intensidade := clampf(velocidade_horizontal / 13.0, 0.0, 1.0)
	fase_anim += delta * (2.2 + velocidade_horizontal * 0.95)
	visual_jogador.position.y = absf(sin(fase_anim)) * 0.13 * intensidade
	visual_jogador.rotation.x = intensidade * 0.13
	_animar_humano(partes_jogador, fase_anim, intensidade, tempo < conjurando_ate, delta)
	aura.light_color = _cor_aura()

func _atualizar_camera(_delta: float) -> void:
	var distancia := 11.0
	var alvo := jogador.global_position + Vector3(0, 3.2, 0)
	var desloc := Vector3(sin(yaw) * cos(pitch), -sin(pitch) + 0.35, cos(yaw) * cos(pitch)) * distancia
	camera.global_position = alvo + desloc
	camera.look_at(alvo, Vector3.UP)

func _regenerar(delta: float) -> void:
	vida = minf(vida_max, vida + 2.2 * delta)
	mana = minf(mana_max, mana + (30.0 if mana_infinita else 7.0) * delta)
	_atualizar_barras()

# ============================================================ COMBATE
func _magia_atual() -> Dictionary:
	return catalogo[magia_equipada]

func _desbloqueada(magia: Dictionary) -> bool:
	if nivel < int(magia["nivel_min"]):
		return false
	match String(magia["requisito"]):
		"treino":
			if treino < 5:
				return false
		"missao":
			if missoes_feitas < 1:
				return false
		"dominio":
			if dominios < 1:
				return false
		"honra":
			if absi(honra) < 25:
				return false
	match String(magia["alinhamento"]):
		"Luz":
			if honra < 25:
				return false
		"Sombra":
			if honra > -25:
				return false
		"Vulcan":
			if honra < -25 or honra > 74:
				return false
	return true

func _conjurar() -> void:
	var magia := _magia_atual()
	if not _desbloqueada(magia):
		_anunciar("Magia bloqueada: veja o requisito no Grimório.")
		return
	var agora := Time.get_ticks_msec() / 1000.0
	if float(cooldowns.get(magia["id"], 0.0)) > agora:
		return
	if mana < float(magia["custo_mana"]) and not mana_infinita:
		_anunciar("Mana insuficiente!")
		return
	mana -= float(magia["custo_mana"])
	cooldowns[magia["id"]] = agora + float(magia["cooldown"])
	conjurando_ate = tempo + 0.55
	var ponta := partes_jogador.get("ponta_varinha") as Node3D
	if ponta:
		World.particulas(self, ponta.global_position, magia["cor"], 26, 0.22, 2.1, 0.75, 0.055, true)
	var categoria := String(magia["categoria"])
	var cor: Color = magia["cor"]
	var dano := float(magia["dano"]) * Spells.multiplicador_honra(honra) * float(Spells.varinhas()[varinha_atual]["bonus_dano"])
	match categoria:
		"Cura":
			vida = minf(vida_max, vida + dano)
			_efeito_esfera(jogador.global_position + Vector3(0, 1.6, 0), cor, 2.2)
			_anunciar(magia["nome"] + " restaurou sua vida.")
		"Defesa":
			escudo_ate = tempo + 6.0
			_efeito_esfera(jogador.global_position + Vector3(0, 1.6, 0), cor, 3.0)
			_anunciar(magia["nome"] + ": escudo ativo por 6s.")
		"Mobilidade":
			var frente := Vector3(sin(yaw), 0, cos(yaw))
			jogador.global_position += -frente * 11.0
			_efeito_esfera(jogador.global_position + Vector3(0, 1.4, 0), cor, 2.0)
		"Ilusão":
			_efeito_esfera(jogador.global_position + Vector3(2.5, 1.4, 0), cor, 2.4)
			for g in guardioes:
				g["recarga_ataque"] = maxf(float(g["recarga_ataque"]), 2.5)
			for e in inimigos:
				e["distraido_ate"] = tempo + 3.5
			_anunciar(magia["nome"] + " distraiu guardiões e inimigos!")
		"Invocação":
			_invocar(cor, dano)
		"Controle de Área", "Supremo":
			_dano_em_area(jogador.global_position, 13.0 if categoria == "Supremo" else 9.0, dano, cor)
		_:
			_disparar_projetil(magia, dano, cor)
	_atualizar_barras()

func _disparar_projetil(magia: Dictionary, dano: float, cor: Color) -> void:
	var no := Node3D.new()
	no.position = jogador.global_position + Vector3(0, 2.1, 0)
	add_child(no)
	World.esfera(no, Vector3.ZERO, 0.34, cor, 3.0)
	World.luz(no, Vector3.ZERO, cor, 1.6, 8.0)
	World.particulas(no, Vector3.ZERO, cor, 20, 0.2, 0.8, 0.7, 0.055)
	var frente := -Vector3(sin(yaw), 0, cos(yaw))
	# Mira assistida: aponta para o guardião/alvo mais próximo à frente.
	var melhor: Vector3 = Vector3.ZERO
	var melhor_dist := 55.0
	for g in guardioes:
		var p: Vector3 = (g["node"] as Node3D).global_position + Vector3(0, 2, 0)
		var d := jogador.global_position.distance_to(p)
		if d < melhor_dist and frente.dot((p - jogador.global_position).normalized()) > 0.55:
			melhor_dist = d
			melhor = p
	for a in alvos:
		var p: Vector3 = a["pos"]
		var d := jogador.global_position.distance_to(p)
		if d < melhor_dist and frente.dot((p - jogador.global_position).normalized()) > 0.55:
			melhor_dist = d
			melhor = p
	for e in inimigos:
		if float(e["vida"]) <= 0.0:
			continue
		var p: Vector3 = (e["node"] as Node3D).global_position + Vector3(0, 1.9, 0)
		var d := jogador.global_position.distance_to(p)
		if d < melhor_dist and frente.dot((p - jogador.global_position).normalized()) > 0.5:
			melhor_dist = d
			melhor = p
	var direcao := frente
	if melhor != Vector3.ZERO:
		direcao = (melhor - no.position).normalized()
	projeteis.append({"node": no, "vel": direcao * 42.0, "dano": dano, "vida": 2.2, "cor": cor, "do_inimigo": false})

func _atualizar_projeteis(delta: float) -> void:
	for i in range(projeteis.size() - 1, -1, -1):
		var p: Dictionary = projeteis[i]
		var no := p["node"] as Node3D
		no.position += (p["vel"] as Vector3) * delta
		p["vida"] = float(p["vida"]) - delta
		var atingiu := false
		if bool(p.get("do_inimigo", false)):
			if no.position.distance_to(jogador.global_position + Vector3(0, 1.6, 0)) < 1.45:
				_receber_dano(float(p["dano"]))
				_anunciar("Um projétil sombrio acertou você!")
				atingiu = true
		else:
			for g in guardioes:
				var gp: Vector3 = (g["node"] as Node3D).global_position + Vector3(0, 2, 0)
				if no.position.distance_to(gp) < 1.7:
					_ferir_guardiao(g, float(p["dano"]))
					atingiu = true
					break
			if not atingiu:
				for e in inimigos:
					if float(e["vida"]) <= 0.0:
						continue
					var ep: Vector3 = (e["node"] as Node3D).global_position + Vector3(0, 1.9, 0)
					if no.position.distance_to(ep) < float((e["stats"] as Dictionary)["raio_acerto"]):
						_ferir_inimigo(e, float(p["dano"]))
						atingiu = true
						break
			if not atingiu:
				for a in alvos:
					if float(a["recarga"]) <= 0.0 and no.position.distance_to(a["pos"]) < 1.6:
						a["recarga"] = 1.2
						treino += 1
						_ganhar_xp(14)
						_anunciar("Alvo de treino atingido! Treino: %d" % treino)
						atingiu = true
						break
		if atingiu or float(p["vida"]) <= 0.0 or no.position.y < 0.1:
			_efeito_esfera(no.position, p["cor"], 1.4)
			no.queue_free()
			projeteis.remove_at(i)
	for a in alvos:
		a["recarga"] = maxf(0.0, float(a["recarga"]) - delta)

func _dano_em_area(centro: Vector3, raio: float, dano: float, cor: Color) -> void:
	_efeito_esfera(centro + Vector3(0, 1.5, 0), cor, raio * 0.55)
	for g in guardioes.duplicate():
		var gp: Vector3 = (g["node"] as Node3D).global_position
		if centro.distance_to(gp) <= raio:
			_ferir_guardiao(g, dano)
	for e in inimigos.duplicate():
		if float(e["vida"]) > 0.0 and centro.distance_to((e["node"] as Node3D).global_position) <= raio:
			_ferir_inimigo(e, dano)

func _invocar(cor: Color, dano: float) -> void:
	if not invocacao.is_empty() and is_instance_valid(invocacao.get("node")):
		(invocacao["node"] as Node3D).queue_free()
	var no := Node3D.new()
	no.position = jogador.global_position + Vector3(2.2, 1.6, 0)
	add_child(no)
	World.esfera(no, Vector3.ZERO, 0.65, cor, 2.2)
	World.cone(no, Vector3(0, -0.9, 0), 0.55, 1.4, cor, 1.2)
	World.luz(no, Vector3.ZERO, cor, 1.5, 10.0)
	invocacao = {"node": no, "dano": dano, "recarga": 0.0, "restante": 25.0}
	_anunciar("Espírito invocado por 25s!")

func _efeito_esfera(pos: Vector3, cor: Color, raio: float) -> void:
	var no := Node3D.new()
	no.position = pos
	add_child(no)
	var mi := World.esfera(no, Vector3.ZERO, raio, Color(cor, 0.4), 1.6)
	var mat := mi.material_override as StandardMaterial3D
	if mat == null:
		mat = World.material(Color(cor, 0.4), 1.6)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = mat
	World.particulas(self, pos, cor, 22, raio * 0.45, 2.4, 0.8, 0.06, true)
	var tween := create_tween()
	tween.tween_property(no, "scale", Vector3.ONE * 1.8, 0.35)
	tween.tween_callback(no.queue_free)

func _ferir_guardiao(g: Dictionary, dano: float) -> void:
	g["vida"] = float(g["vida"]) - dano
	(g["rotulo"] as Label3D).text = "Guardião %d/%d" % [maxi(0, int(g["vida"])), int(g["vida_max"])]
	if float(g["vida"]) <= 0.0:
		var zona: Dictionary = g["zona"]
		zona["guardioes_vivos"] = maxi(0, int(zona["guardioes_vivos"]) - 1)
		_efeito_esfera((g["node"] as Node3D).global_position + Vector3(0, 2, 0), zona["cor"], 2.6)
		(g["node"] as Node3D).queue_free()
		guardioes.erase(g)
		cristais += 12
		_ganhar_xp(45)
		_anunciar("Guardião derrotado! +12 cristais. Restam %d na área." % int(zona["guardioes_vivos"]))
		_atualizar_hud()

func _atualizar_guardioes(delta: float) -> void:
	# Invocação ataca o guardião mais próximo.
	if not invocacao.is_empty() and is_instance_valid(invocacao.get("node")):
		var no := invocacao["node"] as Node3D
		no.position = no.position.lerp(jogador.global_position + Vector3(2.2, 2.2, 0), 0.06)
		invocacao["restante"] = float(invocacao["restante"]) - delta
		invocacao["recarga"] = float(invocacao["recarga"]) - delta
		if float(invocacao["restante"]) <= 0.0:
			no.queue_free()
			invocacao = {}
		elif float(invocacao["recarga"]) <= 0.0:
			var alvo_g: Dictionary = {}
			var alvo_e: Dictionary = {}
			var melhor := 26.0
			for g in guardioes:
				var d := jogador.global_position.distance_to((g["node"] as Node3D).global_position)
				if d < melhor:
					melhor = d
					alvo_g = g
					alvo_e = {}
			for e in inimigos:
				if float(e["vida"]) <= 0.0:
					continue
				var d := jogador.global_position.distance_to((e["node"] as Node3D).global_position)
				if d < melhor:
					melhor = d
					alvo_e = e
					alvo_g = {}
			if not alvo_g.is_empty():
				invocacao["recarga"] = 1.1
				_ferir_guardiao(alvo_g, float(invocacao["dano"]) * 0.6)
			elif not alvo_e.is_empty():
				invocacao["recarga"] = 1.1
				_ferir_inimigo(alvo_e, float(invocacao["dano"]) * 0.6)
	for g in guardioes.duplicate():
		var no := g["node"] as Node3D
		var zona: Dictionary = g["zona"]
		var dist_jogador := no.global_position.distance_to(jogador.global_position)
		var dist_centro := no.global_position.distance_to(zona["centro"])
		g["recarga_ataque"] = float(g["recarga_ataque"]) - delta
		# Guardião só persegue dentro da própria área.
		if dist_jogador < 30.0 and dist_centro < float(zona["raio"]) + 4.0:
			var direcao := (jogador.global_position - no.global_position)
			direcao.y = 0
			if direcao.length() > 3.2:
				no.position += direcao.normalized() * 4.6 * delta
			no.rotation.y = atan2(direcao.x, direcao.z)
			if dist_jogador < 4.2 and float(g["recarga_ataque"]) <= 0.0:
				g["recarga_ataque"] = 1.4
				_receber_dano(9.0 + float(nivel))
		elif dist_centro > 6.0:
			var volta: Vector3 = g["pos_inicial"] - no.global_position
			volta.y = 0
			no.position += volta.normalized() * 3.0 * delta

func _receber_dano(dano: float) -> void:
	if modo_deus:
		return
	if tempo < escudo_ate:
		dano *= 0.25
	vida -= dano
	if vida <= 0.0:
		vida = vida_max
		mana = mana_max
		honra = clampi(honra - 2, -100, 100)
		jogador.global_position = Vector3(0, 1.2, 8)
		_anunciar("Você caiu e renasceu no Vilarejo. Honra -2.")
	_atualizar_barras()

func _atualizar_zonas(delta: float) -> void:
	var dentro: Dictionary = {}
	for zona in zonas:
		if jogador.global_position.distance_to(zona["centro"]) <= float(zona["raio"]):
			dentro = zona
	if dentro.is_empty():
		barra_dominio.value = 0
		return
	barra_dominio.value = float(dentro["progresso"])
	if String(dentro["dono"]) == nome_jogador:
		rotulo_missao.text = "Área dominada: " + String(dentro["nome"]) + " — defenda-a nas missões contínuas."
		return
	if int(dentro["guardioes_vivos"]) > 0:
		rotulo_missao.text = "Derrote os %d guardiões de %s para dominar." % [int(dentro["guardioes_vivos"]), dentro["nome"]]
		return
	dentro["progresso"] = minf(100.0, float(dentro["progresso"]) + delta * 14.0)
	barra_dominio.value = float(dentro["progresso"])
	rotulo_missao.text = "Dominando %s... %d%%" % [dentro["nome"], int(dentro["progresso"])]
	if float(dentro["progresso"]) >= 100.0:
		dentro["dono"] = nome_jogador
		dominios += 1
		missoes_feitas += 1
		cristais += 60
		var faccao := String(dentro["faccao"])
		relacoes[faccao] = clampi(int(relacoes[faccao]) + 15, -100, 100)
		var viga := dentro["viga"] as MeshInstance3D
		viga.material_override = World.material(Color(1, 0.84, 0.3), 1.4) # portão reage: dourado
		_ganhar_xp(160)
		_anunciar("ÁREA DOMINADA: %s! +60 cristais. %s aprova." % [dentro["nome"], faccao])
		_salvar_save()
		# Missão contínua: nova onda de guardiões depois de um tempo.
		var zona_ref := dentro
		get_tree().create_timer(90.0).timeout.connect(func() -> void:
			if int(zona_ref["guardioes_vivos"]) == 0:
				zona_ref["dono"] = ""
				zona_ref["progresso"] = 0.0
				_gerar_guardioes(zona_ref, 3)
				_anunciar("Guardiões voltaram a " + String(zona_ref["nome"]) + "!")
		)
		_atualizar_hud()

func _ganhar_xp(quantidade: int) -> void:
	xp += quantidade
	while xp >= nivel * 120:
		xp -= nivel * 120
		nivel += 1
		vida_max += 12.0
		mana_max += 10.0
		vida = vida_max
		mana = mana_max
		_anunciar("NÍVEL %d! Novas magias podem ter desbloqueado no Grimório." % nivel)
	_atualizar_hud()

func _alterar_honra(delta_honra: int, motivo: String) -> void:
	honra = clampi(honra + delta_honra, -100, 100)
	relacoes["Ordem da Luz"] = clampi(int(relacoes["Ordem da Luz"]) + delta_honra, -100, 100)
	relacoes["Cabala de Merlin"] = clampi(int(relacoes["Cabala de Merlin"]) - delta_honra, -100, 100)
	_anunciar("%s Honra: %d — %s" % [motivo, honra, Spells.titulo_honra(honra)])
	_atualizar_hud()

func _interagir() -> void:
	var escola := Vector3(0, 0, -95)
	if jogador.global_position.distance_to(escola + Vector3(-12, 0, 18)) < 6.0:
		_alterar_honra(5, "Altar da Luz:")
	elif jogador.global_position.distance_to(escola + Vector3(12, 0, 18)) < 6.0:
		_alterar_honra(-5, "Altar das Sombras:")
	else:
		_anunciar("Nada para interagir aqui. Altares ficam na Escola de Magia.")

# ============================================================ HUD
func _rotulo(texto: String, tamanho: int = 18) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l

func _estilo(cor_fundo: Color, cor_borda: Color, raio: int, largura_borda: int = 2) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor_fundo
	estilo.border_color = cor_borda
	estilo.set_border_width_all(largura_borda)
	estilo.set_corner_radius_all(raio)
	estilo.shadow_color = Color(0, 0, 0, 0.45)
	estilo.shadow_size = 6
	estilo.shadow_offset = Vector2(0, 3)
	estilo.content_margin_left = 14
	estilo.content_margin_right = 14
	estilo.content_margin_top = 9
	estilo.content_margin_bottom = 9
	return estilo

func _botao(texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(0.98, 0.94, 0.85))
	b.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.65))
	b.add_theme_color_override("font_pressed_color", Color(0.2, 0.14, 0.05))
	b.add_theme_stylebox_override("normal", _estilo(Color(0.13, 0.11, 0.28, 0.88), Color(0.85, 0.68, 0.32, 0.9), 14))
	b.add_theme_stylebox_override("hover", _estilo(Color(0.24, 0.18, 0.48, 0.94), Color(1, 0.84, 0.42), 14))
	b.add_theme_stylebox_override("pressed", _estilo(Color(0.92, 0.72, 0.3, 0.98), Color(1, 0.9, 0.55), 14))
	b.add_theme_stylebox_override("focus", _estilo(Color(0, 0, 0, 0), Color(1, 0.88, 0.5, 0.8), 14, 2))
	b.pressed.connect(acao)
	return b

func _botao_circular(texto: String, acao: Callable, diametro: float, cor: Color, tamanho_fonte: int = 15) -> Button:
	var b := _botao(texto, acao)
	b.custom_minimum_size = Vector2(diametro, diametro)
	b.size = Vector2(diametro, diametro)
	b.add_theme_font_size_override("font_size", tamanho_fonte)
	var raio := int(diametro * 0.5)
	b.add_theme_stylebox_override("normal", _estilo(Color(cor, 0.88), Color(1, 0.85, 0.45, 0.95), raio, 3))
	b.add_theme_stylebox_override("hover", _estilo(Color(cor.lightened(0.22), 0.95), Color(1, 0.9, 0.55), raio, 3))
	b.add_theme_stylebox_override("pressed", _estilo(Color(0.95, 0.75, 0.32, 0.98), Color(1, 0.92, 0.6), raio, 3))
	b.add_theme_stylebox_override("focus", _estilo(Color(0, 0, 0, 0), Color(1, 0.88, 0.5, 0.8), raio, 2))
	return b

func _barra(cor_inicio: Color, cor_fim: Color, minimo: float, maximo: float, largura: float = 238.0, altura: float = 19.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = minimo
	b.max_value = maximo
	b.value = maximo
	b.custom_minimum_size = Vector2(largura, altura)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.show_percentage = false
	var fundo := _estilo(Color(0.04, 0.04, 0.1, 0.78), Color(0.85, 0.7, 0.38, 0.65), int(altura * 0.5), 1)
	fundo.content_margin_left = 0
	fundo.content_margin_right = 0
	fundo.content_margin_top = 0
	fundo.content_margin_bottom = 0
	fundo.shadow_size = 0
	b.add_theme_stylebox_override("background", fundo)
	var gradiente := Gradient.new()
	gradiente.offsets = PackedFloat32Array([0.0, 1.0])
	gradiente.colors = PackedColorArray([cor_inicio, cor_fim])
	var textura := GradientTexture2D.new()
	textura.gradient = gradiente
	textura.width = 256
	textura.height = 32
	textura.fill_from = Vector2(0, 0.5)
	textura.fill_to = Vector2(1, 0.5)
	var frente := StyleBoxTexture.new()
	frente.texture = textura
	b.add_theme_stylebox_override("fill", frente)
	return b

func _linha_barra(icone: String, barra: ProgressBar) -> HBoxContainer:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 7)
	var rotulo_icone := _rotulo(icone, 17)
	rotulo_icone.custom_minimum_size = Vector2(28, 0)
	linha.add_child(rotulo_icone)
	linha.add_child(barra)
	return linha

func _montar_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	# Cartão do jogador (canto superior esquerdo)
	var cartao := PanelContainer.new()
	cartao.position = Vector2(14, 12)
	cartao.size = Vector2(318, 238)
	cartao.add_theme_stylebox_override("panel", _estilo(Color(0.07, 0.07, 0.18, 0.78), Color(0.9, 0.72, 0.36, 0.9), 18, 2))
	hud.add_child(cartao)
	var caixa_barras := VBoxContainer.new()
	caixa_barras.add_theme_constant_override("separation", 5)
	cartao.add_child(caixa_barras)
	rotulo_status = _rotulo("", 18)
	caixa_barras.add_child(rotulo_status)
	barra_vida = _barra(Color(0.75, 0.12, 0.2), Color(1, 0.45, 0.4), 0, 100)
	caixa_barras.add_child(_linha_barra("❤️", barra_vida))
	barra_mana = _barra(Color(0.12, 0.3, 0.9), Color(0.45, 0.75, 1), 0, 100)
	caixa_barras.add_child(_linha_barra("🔮", barra_mana))
	barra_xp = _barra(Color(0.85, 0.6, 0.1), Color(1, 0.9, 0.45), 0, 120)
	caixa_barras.add_child(_linha_barra("⭐", barra_xp))
	caixa_barras.add_child(_rotulo("⚖ Honra  ·  Sombra ◀ ▶ Luz", 13))
	barra_honra = _barra(Color(0.5, 0.22, 0.95), Color(1, 0.88, 0.42), -100, 100, 238, 15)
	caixa_barras.add_child(_linha_barra("✦", barra_honra))
	caixa_barras.add_child(_rotulo("🏰 Domínio da área", 13))
	barra_dominio = _barra(Color(0.12, 0.65, 0.32), Color(0.55, 1, 0.68), 0, 100, 238, 15)
	barra_dominio.value = 0
	caixa_barras.add_child(_linha_barra("⚑", barra_dominio))
	# Anúncio central em faixa dourada
	var faixa := PanelContainer.new()
	faixa.set_anchors_preset(Control.PRESET_CENTER_TOP)
	faixa.position = Vector2(-350, 12)
	faixa.size = Vector2(700, 46)
	faixa.add_theme_stylebox_override("panel", _estilo(Color(0.1, 0.08, 0.24, 0.72), Color(0.95, 0.78, 0.4, 0.85), 23, 2))
	hud.add_child(faixa)
	rotulo_anuncio = _rotulo("", 19)
	rotulo_anuncio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo_anuncio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	faixa.add_child(rotulo_anuncio)
	# Missão atual (parte inferior central)
	var painel_missao := PanelContainer.new()
	painel_missao.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	painel_missao.position = Vector2(-320, -58)
	painel_missao.size = Vector2(640, 44)
	painel_missao.add_theme_stylebox_override("panel", _estilo(Color(0.07, 0.07, 0.18, 0.68), Color(0.85, 0.7, 0.38, 0.7), 16, 1))
	hud.add_child(painel_missao)
	rotulo_missao = _rotulo("Missão: domine as 5 áreas e derrote os monstros pelo caminho.", 16)
	rotulo_missao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo_missao.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotulo_missao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	painel_missao.add_child(rotulo_missao)
	# Mira elegante
	var mira := MiraVisual.new()
	mira.set_anchors_preset(Control.PRESET_CENTER)
	mira.position = Vector2(-28, -28)
	mira.size = Vector2(56, 56)
	mira.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(mira)
	# Botões superiores + minimapa
	var topo := HBoxContainer.new()
	topo.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	topo.position = Vector2(-478, 12)
	topo.add_theme_constant_override("separation", 8)
	hud.add_child(topo)
	topo.add_child(_botao("📖 Grimório", func() -> void: _alternar_painel(painel_grimorio)))
	topo.add_child(_botao("☰ Menu", func() -> void: _alternar_painel(painel_menu)))
	topo.add_child(_botao("🛠 Admin", func() -> void: _alternar_painel(painel_admin)))
	minimapa = Minimapa.new()
	minimapa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimapa.position = Vector2(-178, 72)
	minimapa.size = Vector2(164, 164)
	minimapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(minimapa)
	# Joystick virtual desenhado (canto inferior esquerdo)
	joystick_base = Control.new()
	joystick_base.custom_minimum_size = Vector2(176, 176)
	joystick_base.size = Vector2(176, 176)
	joystick_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick_base.position = Vector2(22, -198)
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(joystick_base)
	joystick_visual = JoystickVisual.new()
	joystick_visual.size = Vector2(176, 176)
	joystick_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_base.add_child(joystick_visual)
	# Magia equipada + botões de ação circulares (canto inferior direito)
	rotulo_magia = _rotulo("", 17)
	rotulo_magia.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	rotulo_magia.position = Vector2(-330, -306)
	rotulo_magia.size = Vector2(306, 30)
	rotulo_magia.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(rotulo_magia)
	var btn_conjurar := _botao_circular("✦
CONJURAR", _conjurar, 124.0, Color(0.42, 0.2, 0.72), 17)
	btn_conjurar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_conjurar.position = Vector2(-152, -152)
	hud.add_child(btn_conjurar)
	var btn_pular := _botao_circular("⬆
Pular", func() -> void:
		if jogador.is_on_floor() or voando:
			jogador.velocity.y = 8.5
	, 82.0, Color(0.14, 0.38, 0.55), 14)
	btn_pular.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_pular.position = Vector2(-262, -112)
	hud.add_child(btn_pular)
	var btn_interagir := _botao_circular("✋
Usar", _interagir, 82.0, Color(0.16, 0.45, 0.3), 14)
	btn_interagir.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_interagir.position = Vector2(-176, -262)
	hud.add_child(btn_interagir)
	var btn_trocar := _botao_circular("🔄
Magia", _trocar_magia, 82.0, Color(0.55, 0.34, 0.12), 14)
	btn_trocar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_trocar.position = Vector2(-276, -222)
	hud.add_child(btn_trocar)
	_montar_painel_menu()
	_montar_painel_grimorio()
	_montar_painel_admin()

func _trocar_magia() -> void:
	for passo in range(1, catalogo.size() + 1):
		var candidato := (magia_equipada + passo) % catalogo.size()
		if bool(catalogo[candidato]["conjuravel"]) and _desbloqueada(catalogo[candidato]):
			magia_equipada = candidato
			break
	_atualizar_hud()

func _alternar_painel(painel: PanelContainer) -> void:
	var abrir := not painel.visible
	painel_menu.visible = false
	painel_grimorio.visible = false
	painel_admin.visible = false
	painel.visible = abrir
	if abrir and painel == painel_grimorio:
		_preencher_grimorio()

func _painel_base(titulo: String) -> Array:
	var painel := PanelContainer.new()
	painel.set_anchors_preset(Control.PRESET_CENTER)
	painel.position = Vector2(-325, -312)
	painel.size = Vector2(650, 624)
	painel.visible = false
	painel.add_theme_stylebox_override("panel", _estilo(Color(0.08, 0.07, 0.2, 0.94), Color(0.92, 0.74, 0.38, 0.95), 20, 2))
	hud.add_child(painel)
	var rolagem := ScrollContainer.new()
	painel.add_child(rolagem)
	var caixa := VBoxContainer.new()
	caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caixa.add_theme_constant_override("separation", 8)
	rolagem.add_child(caixa)
	var rotulo_titulo := _rotulo("✦ " + titulo, 27)
	rotulo_titulo.add_theme_color_override("font_color", Color(1, 0.87, 0.52))
	caixa.add_child(rotulo_titulo)
	return [painel, caixa]

func _montar_painel_menu() -> void:
	var partes := _painel_base("Menu de Sumarius")
	painel_menu = partes[0]
	var caixa: VBoxContainer = partes[1]
	caixa.add_child(_rotulo("Nome do bruxo:"))
	campo_nome = LineEdit.new()
	campo_nome.text = nome_jogador
	caixa.add_child(campo_nome)
	caixa.add_child(_botao("Aplicar nome", func() -> void:
		if campo_nome.text.strip_edges() != "":
			nome_jogador = campo_nome.text.strip_edges()
		_atualizar_hud()
	))
	caixa.add_child(_rotulo("Qualidade gráfica (Ultra = máximo do aparelho):"))
	var linha_q := HBoxContainer.new()
	caixa.add_child(linha_q)
	for q in ["Baixo", "Médio", "Alto", "Ultra"]:
		var nome_q: String = q
		linha_q.add_child(_botao(nome_q, func() -> void: _aplicar_qualidade(nome_q)))
	caixa.add_child(_rotulo("Varinhas especiais (honra/cristais):"))
	for i in Spells.varinhas().size():
		var v: Dictionary = Spells.varinhas()[i]
		var indice := i
		caixa.add_child(_botao("%s — %s/%s · honra %d · %d cristais" % [v["nome"], v["madeira"], v["nucleo"], int(v["honra_min"]), int(v["cristais"])], func() -> void: _comprar_varinha(indice)))
	caixa.add_child(_rotulo("Loja de cosméticos (cristais do jogo; billing real: ver README):"))
	caixa.add_child(_botao("Manto da Aurora — 80 cristais", func() -> void: _comprar_cosmetico(Color(0.9, 0.75, 0.35), 80)))
	caixa.add_child(_botao("Manto das Sombras — 80 cristais", func() -> void: _comprar_cosmetico(Color(0.16, 0.12, 0.3), 80)))
	caixa.add_child(_botao("Manto de Vulcan — 80 cristais", func() -> void: _comprar_cosmetico(Color(0.75, 0.3, 0.15), 80)))
	caixa.add_child(_botao("Expansão: Ilhas do Amanhecer (em breve)", func() -> void: _anunciar("Expansão preparada; integração de billing documentada no README.")))
	caixa.add_child(_rotulo("Multiplayer (ENet — hospede ou entre pelo IP do anfitrião):"))
	campo_ip = LineEdit.new()
	campo_ip.placeholder_text = "IP do anfitrião (ex.: 192.168.0.10)"
	campo_ip.text = "127.0.0.1"
	caixa.add_child(campo_ip)
	var linha_m := HBoxContainer.new()
	caixa.add_child(linha_m)
	linha_m.add_child(_botao("Hospedar partida", _hospedar))
	linha_m.add_child(_botao("Entrar na partida", _entrar_partida))
	rotulo_multi = _rotulo("Offline (um jogador).", 15)
	caixa.add_child(rotulo_multi)
	caixa.add_child(_botao("Salvar progresso (JSON local)", _salvar_save))
	caixa.add_child(_botao("Carregar progresso", func() -> void:
		_carregar_save()
		_atualizar_hud()
	))
	caixa.add_child(_botao("Fechar", func() -> void: painel_menu.visible = false))

func _comprar_varinha(indice: int) -> void:
	var v: Dictionary = Spells.varinhas()[indice]
	if indice in varinhas_desbloqueadas:
		varinha_atual = indice
		_anunciar("Varinha equipada: " + String(v["nome"]))
	elif honra < int(v["honra_min"]):
		_anunciar("Honra insuficiente para esta varinha.")
	elif cristais < int(v["cristais"]):
		_anunciar("Cristais insuficientes.")
	else:
		cristais -= int(v["cristais"])
		varinhas_desbloqueadas.append(indice)
		varinha_atual = indice
		_anunciar("Varinha desbloqueada e equipada: " + String(v["nome"]))
	_atualizar_hud()

func _comprar_cosmetico(cor: Color, preco: int) -> void:
	if cristais < preco:
		_anunciar("Cristais insuficientes.")
		return
	cristais -= preco
	cor_manto = cor
	manto_mesh.material_override = World.mat_tecido(cor)
	_anunciar("Cosmético aplicado!")
	_atualizar_hud()

func _montar_painel_grimorio() -> void:
	var partes := _painel_base("Grimório de Sumarius (120 magias)")
	painel_grimorio = partes[0]
	var caixa: VBoxContainer = partes[1]
	rotulo_grimorio_info = _rotulo("Toque numa magia para equipar (se desbloqueada).", 15)
	caixa.add_child(rotulo_grimorio_info)
	lista_grimorio = VBoxContainer.new()
	lista_grimorio.add_theme_constant_override("separation", 4)
	caixa.add_child(lista_grimorio)
	caixa.add_child(_botao("Fechar", func() -> void: painel_grimorio.visible = false))

func _preencher_grimorio() -> void:
	for filho in lista_grimorio.get_children():
		filho.queue_free()
	for magia in catalogo:
		var m: Dictionary = magia
		var estado := "✔" if _desbloqueada(m) else "🔒"
		var texto := "%s %s [%s/%s] Nv%d · %s · %s" % [estado, m["nome"], m["categoria"], m["elemento"], int(m["nivel_min"]), m["requisito"], m["alinhamento"]]
		lista_grimorio.add_child(_botao(texto, func() -> void:
			if _desbloqueada(m):
				magia_equipada = int(m["id"])
				rotulo_grimorio_info.text = "Equipada: %s — dano %d, mana %d, recarga %.1fs" % [m["nome"], int(m["dano"]), int(m["custo_mana"]), float(m["cooldown"])]
			else:
				rotulo_grimorio_info.text = "Bloqueada: nível %d, requisito '%s', alinhamento '%s'." % [int(m["nivel_min"]), m["requisito"], m["alinhamento"]]
			_atualizar_hud()
		))

func _montar_painel_admin() -> void:
	var partes := _painel_base("Painel Admin (só desenvolvedor)")
	painel_admin = partes[0]
	var caixa: VBoxContainer = partes[1]
	caixa.add_child(_rotulo("Senha do desenvolvedor:"))
	campo_senha = LineEdit.new()
	campo_senha.secret = true
	campo_senha.placeholder_text = "Senha admin"
	caixa.add_child(campo_senha)
	caixa_admin_funcoes = VBoxContainer.new()
	caixa_admin_funcoes.visible = false
	caixa_admin_funcoes.add_theme_constant_override("separation", 8)
	caixa.add_child(_botao("Entrar", func() -> void:
		if campo_senha.text == SENHA_ADMIN:
			caixa_admin_funcoes.visible = true
			_anunciar("Admin autenticado.")
		else:
			_anunciar("Senha incorreta.")
	))
	caixa.add_child(caixa_admin_funcoes)
	caixa_admin_funcoes.add_child(_botao("Curar tudo", func() -> void:
		vida = vida_max
		mana = mana_max
		_atualizar_barras()
	))
	caixa_admin_funcoes.add_child(_botao("+500 XP", func() -> void: _ganhar_xp(500)))
	caixa_admin_funcoes.add_child(_botao("+100 cristais", func() -> void:
		cristais += 100
		_atualizar_hud()
	))
	caixa_admin_funcoes.add_child(_botao("Honra +10", func() -> void: _alterar_honra(10, "Admin:")))
	caixa_admin_funcoes.add_child(_botao("Honra -10", func() -> void: _alterar_honra(-10, "Admin:")))
	caixa_admin_funcoes.add_child(_botao("Voar: ligar/desligar", func() -> void:
		voando = not voando
		_anunciar("Voo: " + ("ligado" if voando else "desligado"))
	))
	caixa_admin_funcoes.add_child(_botao("Velocidade x2 / normal", func() -> void:
		velocidade_base = 18.0 if velocidade_base < 12.0 else 9.0
	))
	caixa_admin_funcoes.add_child(_botao("Mana infinita / Modo deus", func() -> void:
		mana_infinita = not mana_infinita
		modo_deus = mana_infinita
		_anunciar("Mana infinita e modo deus: " + str(mana_infinita))
	))
	caixa_admin_funcoes.add_child(_botao("Dia / Noite", func() -> void:
		var noite := sol.light_energy > 0.5
		sol.light_energy = 0.25 if noite else 1.25
		sol.rotation_degrees = Vector3(-18, -35, 0) if noite else Vector3(-52, -35, 0)
	))
	for zona in zonas:
		var z: Dictionary = zona
		caixa_admin_funcoes.add_child(_botao("Teleportar: " + String(z["nome"]), func() -> void:
			jogador.global_position = (z["centro"] as Vector3) + Vector3(0, 2, 34)
			painel_admin.visible = false
		))
	caixa_admin_funcoes.add_child(_botao("Anúncio global", func() -> void:
		_anunciar("⚡ Anúncio do desenvolvedor para todos os bruxos!")
		if multiplayer.multiplayer_peer != null:
			rpc("_receber_anuncio", "⚡ Anúncio do desenvolvedor!")
	))
	caixa_admin_funcoes.add_child(_botao("Assistência: curar todos (multiplayer)", func() -> void:
		vida = vida_max
		if multiplayer.multiplayer_peer != null:
			rpc("_receber_cura_admin")
		_atualizar_barras()
	))
	caixa.add_child(_botao("Fechar", func() -> void: painel_admin.visible = false))

func _anunciar(texto: String) -> void:
	if rotulo_anuncio:
		rotulo_anuncio.text = texto

func _atualizar_barras() -> void:
	if barra_vida == null:
		return
	barra_vida.max_value = vida_max
	barra_vida.value = vida
	barra_mana.max_value = mana_max
	barra_mana.value = mana
	barra_xp.max_value = nivel * 120
	barra_xp.value = xp
	barra_honra.value = honra

func _atualizar_hud() -> void:
	_atualizar_barras()
	if rotulo_status:
		rotulo_status.text = "%s · Nv %d · %s\nHonra %d · 💎 %d · Treino %d · Domínios %d" % [nome_jogador, nivel, Spells.titulo_honra(honra), honra, cristais, treino, dominios]
	if rotulo_magia:
		var m := _magia_atual()
		rotulo_magia.text = "Magia: %s (%s)" % [m["nome"], m["categoria"]]

# ============================================================ ENTRADA (touch/mouse/teclado)
func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and not evento.echo:
		match evento.keycode:
			KEY_F:
				_conjurar()
			KEY_R:
				_trocar_magia()
			KEY_T:
				_interagir()
			KEY_G:
				_alternar_painel(painel_grimorio)
			KEY_M:
				_alternar_painel(painel_menu)
	if evento is InputEventScreenTouch:
		var toque := evento as InputEventScreenTouch
		var tamanho_tela := get_viewport().get_visible_rect().size
		if toque.pressed and toque.position.x < tamanho_tela.x * 0.42 and toque.position.y > tamanho_tela.y * 0.45:
			joystick_ativo = true
			_atualizar_joystick(toque.position)
		elif toque.pressed:
			toque_olhar_id = toque.index
			ultima_pos_toque = toque.position
		else:
			if toque.index == toque_olhar_id:
				toque_olhar_id = -1
			joystick_ativo = false
			joystick_vetor = Vector2.ZERO
			if joystick_visual:
				joystick_visual.vetor = Vector2.ZERO
				joystick_visual.ativo = false
				joystick_visual.queue_redraw()
	if evento is InputEventScreenDrag:
		var arrasto := evento as InputEventScreenDrag
		var tamanho_tela := get_viewport().get_visible_rect().size
		if joystick_ativo and arrasto.position.x < tamanho_tela.x * 0.5:
			_atualizar_joystick(arrasto.position)
		elif arrasto.index == toque_olhar_id:
			yaw -= arrasto.relative.x * 0.006
			pitch = clampf(pitch + arrasto.relative.y * 0.005, -0.9, 0.7)
	if evento is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var movimento := evento as InputEventMouseMotion
		yaw -= movimento.relative.x * 0.006
		pitch = clampf(pitch + movimento.relative.y * 0.005, -0.9, 0.7)

func _atualizar_joystick(pos_toque: Vector2) -> void:
	var centro := joystick_base.global_position + Vector2(88, 88)
	var delta := pos_toque - centro
	if delta.length() > 72.0:
		delta = delta.normalized() * 72.0
	joystick_vetor = Vector2(delta.x / 72.0, delta.y / 72.0)
	if joystick_visual:
		joystick_visual.vetor = joystick_vetor
		joystick_visual.ativo = true
		joystick_visual.queue_redraw()

# ============================================================ MULTIPLAYER (ENet)
func _hospedar() -> void:
	var peer := ENetMultiplayerPeer.new()
	var erro := peer.create_server(PORTA_MULTIPLAYER, 16)
	if erro != OK:
		rotulo_multi.text = "Erro ao hospedar (porta %d ocupada?)." % PORTA_MULTIPLAYER
		return
	multiplayer.multiplayer_peer = peer
	rotulo_multi.text = "Hospedando na porta %d. Amigos entram pelo seu IP." % PORTA_MULTIPLAYER
	_anunciar("Partida hospedada!")

func _entrar_partida() -> void:
	var peer := ENetMultiplayerPeer.new()
	var erro := peer.create_client(campo_ip.text.strip_edges(), PORTA_MULTIPLAYER)
	if erro != OK:
		rotulo_multi.text = "Erro ao conectar. Confira o IP."
		return
	multiplayer.multiplayer_peer = peer
	rotulo_multi.text = "Conectando a %s:%d..." % [campo_ip.text, PORTA_MULTIPLAYER]

func _ao_conectar_par(id: int) -> void:
	_anunciar("Um bruxo entrou na partida!")
	_criar_avatar_remoto(id)

func _ao_desconectar_par(id: int) -> void:
	if pares_remotos.has(id):
		(pares_remotos[id] as Node3D).queue_free()
		pares_remotos.erase(id)
		partes_remotos.erase(id)
	_anunciar("Um bruxo saiu da partida.")

func _criar_avatar_remoto(id: int) -> void:
	if pares_remotos.has(id):
		return
	var avatar := Node3D.new()
	avatar.position = Vector3(0, 0, 14)
	add_child(avatar)
	var cores := [Color(0.16, 0.45, 0.3), Color(0.55, 0.3, 0.14), Color(0.2, 0.35, 0.62), Color(0.48, 0.2, 0.45)]
	var partes := World.humano(avatar, cores[absi(id) % cores.size()], Color(0.14, 0.2, 0.18), Color(0.12, 0.09, 0.07))
	(partes["raiz"] as Node3D).scale = Vector3.ONE * 1.32
	World.rotulo(avatar, Vector3(0, 3.35, 0), "Bruxo", Color.WHITE, 72)
	pares_remotos[id] = avatar
	partes_remotos[id] = {"partes": partes, "fase": 0.0, "ultima_pos": avatar.position}

@rpc("any_peer", "unreliable")
func _sincronizar(nome_remoto: String, pos: Vector3, yaw_remoto: float, titulo: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if id == 0 or id == multiplayer.get_unique_id():
		return
	_criar_avatar_remoto(id)
	var avatar := pares_remotos[id] as Node3D
	var dados_remoto: Dictionary = partes_remotos.get(id, {})
	var distancia := (dados_remoto.get("ultima_pos", pos) as Vector3).distance_to(pos)
	avatar.global_position = pos
	avatar.rotation.y = yaw_remoto
	if not dados_remoto.is_empty():
		dados_remoto["fase"] = float(dados_remoto["fase"]) + distancia * 1.5
		dados_remoto["ultima_pos"] = pos
		_animar_humano(dados_remoto["partes"], float(dados_remoto["fase"]), clampf(distancia * 6.0, 0.0, 1.0), false, 0.12)
	for filho in avatar.get_children():
		if filho is Label3D:
			(filho as Label3D).text = nome_remoto + "\n" + titulo

@rpc("any_peer", "reliable")
func _receber_anuncio(texto: String) -> void:
	_anunciar(texto)

@rpc("any_peer", "reliable")
func _receber_cura_admin() -> void:
	vida = vida_max
	mana = mana_max
	_atualizar_barras()
	_anunciar("O desenvolvedor restaurou você!")

# ============================================================ SAVE JSON LOCAL
func _salvar_save() -> void:
	var dados := {
		"nome": nome_jogador, "nivel": nivel, "xp": xp, "honra": honra,
		"cristais": cristais, "treino": treino, "missoes": missoes_feitas,
		"dominios": dominios, "varinha": varinha_atual,
		"varinhas": varinhas_desbloqueadas, "relacoes": relacoes,
		"posicao": [jogador.global_position.x, jogador.global_position.y, jogador.global_position.z],
		"zonas_dono": zonas.map(func(z: Dictionary) -> String: return String(z["dono"])),
	}
	var arquivo := FileAccess.open(CAMINHO_SAVE, FileAccess.WRITE)
	if arquivo:
		arquivo.store_string(JSON.stringify(dados, "\t"))
		_anunciar("Progresso salvo (JSON local).")

func _carregar_save() -> void:
	if not FileAccess.file_exists(CAMINHO_SAVE):
		return
	var arquivo := FileAccess.open(CAMINHO_SAVE, FileAccess.READ)
	if arquivo == null:
		return
	var dados: Variant = JSON.parse_string(arquivo.get_as_text())
	if not (dados is Dictionary):
		return
	nome_jogador = String(dados.get("nome", nome_jogador))
	if campo_nome:
		campo_nome.text = nome_jogador
	nivel = int(dados.get("nivel", 1))
	xp = int(dados.get("xp", 0))
	honra = clampi(int(dados.get("honra", 0)), -100, 100)
	cristais = int(dados.get("cristais", 60))
	treino = int(dados.get("treino", 0))
	missoes_feitas = int(dados.get("missoes", 0))
	dominios = int(dados.get("dominios", 0))
	varinha_atual = int(dados.get("varinha", 0))
	varinhas_desbloqueadas = dados.get("varinhas", [0])
	relacoes = dados.get("relacoes", relacoes)
	vida_max = 100.0 + float(nivel - 1) * 12.0
	mana_max = 100.0 + float(nivel - 1) * 10.0
	vida = vida_max
	mana = mana_max
	var pos: Array = dados.get("posicao", [0, 1.2, 8])
	if pos.size() == 3:
		jogador.global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	var donos: Array = dados.get("zonas_dono", [])
	for i in mini(donos.size(), zonas.size()):
		if String(donos[i]) != "":
			zonas[i]["dono"] = String(donos[i])
			zonas[i]["progresso"] = 100.0
			(zonas[i]["viga"] as MeshInstance3D).material_override = World.material(Color(1, 0.84, 0.3), 1.4)
