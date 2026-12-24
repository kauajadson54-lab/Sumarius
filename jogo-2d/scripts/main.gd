extends Node2D
## Sumarius 2D v3.4 — luta estilo Z Legends com personagens de Harry Potter.
## v3.4: menus/botões/HUD refinados no estilo arcade da série Z Legends
## (placas com degradê e brilho, ícones desenhados, fundo vivo, transições),
## gráficos com acabamento mais vibrante; mantém tela cheia, ADMIN visível,
## lutadores menores, vozes pt-BR e torneio multiplayer.
## Jogo de fã, não comercial e não oficial. Arte e sons originais por código.
## Spritesheet novo: 19 frames de 192x256 (0 idle, 1 idle2, 2-5 andar, 6 pulo,
## 7 dash, 8/9/10 combo, 11 pesado, 12 cast, 13 ultimate, 14 defesa, 15 hurt,
## 16 K.O., 17 vitória, 18 entrada). Folhas antigas (8 frames) têm fallback.
const Dados = preload("res://scripts/data.gd")
const W := 1280.0
const H := 720.0
const CHAO := 605.0
const ALTURA_LUTADOR := 250.0  # v3.3: ~35% da altura (proporção Z Legends 3)

var save := {"moedas": 500, "desbloqueados": ["harry", "ron"], "historia": 0,
	"musica": 0.7, "sfx": 0.9, "vozes": 0.9, "nome_mp": "Bruxo", "dificuldade": 1, "vitorias": 0}
var tela := "menu"
var ui: CanvasLayer
var raiz_ui: Control          # tela real inteira (fundo, HUD ancorado nas bordas)
var conteudo_ui: Control      # espaço de design 1280x720 centralizado na tela real
var largura_tela := 1280.0    # largura real do viewport (expand: 1600 em 20:9)
var altura_tela := 720.0
var desloc_x := 0.0           # (largura_tela - W) / 2: centraliza design e mundo
var fundo_menu_tex: TextureRect
var fundo_menu_veu: ColorRect
var ultimo_fundo := ""  # p/ transição só quando a tela muda de cenário
var mundo: Node2D
var tex_cache := {}
var musica_player: AudioStreamPlayer
var sfx_players: Array = []
var sfx_idx := 0
var rng := RandomNumberGenerator.new()
var tempo_global := 0.0
var anim_ui: Array = []        # sprites idle animados fora da luta (menu/seleção/loja)

# seleção / loja
var modo_sel := "livre"
var tamanho_time := 1
var time_sel: Array = ["harry"]
var cenario_sel := "patio"
var foco_sel := "harry"
var foco_loja := "hermione"

# batalha
var lutadores: Array = []          # [jogador ativo, inimigo ativo]
var bancos: Array = [[], []]       # ids restantes de cada lado
var projeteis: Array = []
var flutuantes: Array = []
var baloes: Array = []
var fantasmas: Array = []          # afterimages do dash / flashes de impacto
var estado_luta := ""              # vs, entrada, prontos, luta, ult, ko, celebracao, fim
var tempo_luta := 99.0
var vs_t := 0.0
var vs_camada: Control
var entrada_t := 0.0
var entrada_fase := 0
var entrada_rapida_lado := -1
var ko_t := 0.0
var ko_vencedor := 0
var ko_por_tempo := false
var vencedor_id := ""
var ult_t := 0.0
var ult_pendente := {}
var shake := 0.0
var hitstop_t := 0.0
var combo := [0, 0]
var combo_t := [0.0, 0.0]
var combo_mostrado := [0, 0]
var botoes := {}
var botoes_ui := {}
var cfg_luta := {}
var assist_t := [5.0, 7.0]
var tag_cd := 0.0
var hud := {}
var hp_atrasado := [1.0, 1.0]
var hp_atraso_t := [0.0, 0.0]
var anuncio: Label
var fundo: Sprite2D
var fundo_mid: Sprite2D
var fundo_fg: Sprite2D
var resultado_moedas := 0
var pausado := false
var pausa_camada: Control
# v3.2: painel do desenvolvedor (só Jadsom) + torneio multiplayer + gestos do HUD limpo
const SENHA_DEV := "troque-esta-senha"  # TROQUE pela sua senha de desenvolvedor
var dev_ativo := false
var dev_deus := false
var dev_mana := false
var dev_dano := false
var dev_liberado := false
var dev_fps := false
var dev_velocidade := 1.0
var dev_logo_t := -1.0
var fps_rotulo: Label
var gesto := {"ultimo_dir": {}, "dash_pulso": 0, "atq_t": 0.0, "z_t": 0.0, "sopro_feito": false, "ant_esq": false, "ant_dir": false}
var voz_cd := {}
var mp := {"ativo": false, "host": false, "nome": "Bruxo", "personagem": "harry",
	"jogadores": {}, "chave": [], "tamanho": 4, "rodada": 0, "chat": [], "ip": "127.0.0.1",
	"luta_net": false, "oponente_peer": 0, "input_remoto": {}, "snap_t": 0.0, "proj_nos": []}

class BarraChanfrada:
	extends Control
	var frac := 1.0
	var frac_atrasada := 1.0
	var cor := Color(0.35, 0.9, 0.4)
	var invertida := false
	var segmentada := false   # mana em blocos
	var brilho := 0.0         # 0..1 pulso quando cheia (ultimate pronta)
	func _poly(x0: float, x1: float, y0: float, y1: float, incl: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(x0 + incl, y0), Vector2(x1 + incl, y0),
			Vector2(x1, y1), Vector2(x0, y1)])
	func _draw() -> void:
		var incl := 16.0 if not invertida else -16.0
		var w := size.x - 18.0
		var h := size.y
		# moldura escura chanfrada
		draw_colored_polygon(_poly(2, w + 2, 0, h, incl), Color(0.04, 0.03, 0.1, 0.92))
		var ix := 5.0
		var iy := 4.0
		var iw := w - 6.0
		var ih := h - 8.0
		if segmentada:
			var blocos := 5
			var bw := iw / blocos
			for i in blocos:
				var cheio := clampf(frac * blocos - i, 0.0, 1.0)
				var bx := ix + i * bw
				if invertida:
					bx = ix + iw - (i + 1) * bw
				draw_colored_polygon(_poly(bx + 1, bx + bw - 3, iy, iy + ih, incl * 0.55),
					Color(0.1, 0.12, 0.22, 0.95))
				if cheio > 0.0:
					var c := cor.lightened(brilho * 0.55)
					var fw := (bw - 4.0) * cheio
					var fx := bx + 1.0 if not invertida else bx + bw - 3.0 - fw
					draw_colored_polygon(_poly(fx, fx + fw, iy, iy + ih, incl * 0.55), c)
		else:
			# segmento branco do dano atrasado
			if frac_atrasada > frac:
				var aw := iw * frac_atrasada
				var ax := ix if not invertida else ix + iw - aw
				draw_colored_polygon(_poly(ax, ax + aw, iy, iy + ih, incl * 0.8),
					Color(1, 1, 1, 0.9))
			var fw2 := iw * clampf(frac, 0.0, 1.0)
			if fw2 > 1.0:
				var fx2 := ix if not invertida else ix + iw - fw2
				var c2 := cor
				if frac < 0.28:
					c2 = Color(0.95, 0.25, 0.2)
				elif frac < 0.55:
					c2 = Color(0.98, 0.75, 0.25)
				draw_colored_polygon(_poly(fx2, fx2 + fw2, iy, iy + ih, incl * 0.8), c2)
				# brilho superior
				draw_colored_polygon(_poly(fx2, fx2 + fw2, iy, iy + ih * 0.38, incl * 0.8),
					Color(1, 1, 1, 0.28))
		# divisões de segmento (leitura arcade) + brilho superior
		for i in range(1, 10):
			var tx := ix + iw * i / 10.0
			draw_line(Vector2(tx + incl * 0.4, iy + 1), Vector2(tx, iy + ih - 1),
				Color(0.03, 0.02, 0.08, 0.55), 2.0)
		draw_colored_polygon(_poly(ix, ix + iw, iy, iy + ih * 0.34, incl * 0.8),
			Color(1, 1, 1, 0.16))
		# contorno dourado
		var contorno := _poly(2, w + 2, 0, h, incl)
		contorno.append(contorno[0])
		draw_polyline(contorno, Color(0.98, 0.82, 0.42, 0.98), 3.0)
		# gema na ponta externa da barra
		var gx := 8.0 if not invertida else w - 4.0
		draw_colored_polygon(PackedVector2Array([Vector2(gx, h * 0.5),
			Vector2(gx + 7, 3), Vector2(gx + 14, h * 0.5), Vector2(gx + 7, h - 3)]),
			cor.lightened(0.35))

class Lutador:
	extends Node2D
	var id := ""
	var nome := ""
	var hp := 100.0
	var maxhp := 100.0
	var mana := 30.0
	var vel := 320.0
	var poder := 50.0
	var magia := 50.0
	var escala := 1.0
	var cor := Color.WHITE
	var dir := 1
	var vx := 0.0
	var vy := 0.0
	var pulos := 0
	var lado := 0
	var eh_jogador := false
	var defendendo := false
	var carregando := false
	var dash_t := 0.0
	var dash_dir := 1
	var fantasma_t := 0.0
	var atk_cd := 0.0
	var sopro_cd := 0.0
	var rajada_t := 0.0
	var combo_idx := 0
	var hurt_t := 0.0
	var invuln_t := 0.0
	var pose_t := 0.0
	var pose := 0
	var andar_t := 0.0
	var idle_t := 0.0
	var poeira_t := 0.0
	var ai_t := 0.0
	var ai_acao := "parado"
	var vivo := true
	var quicou := 0
	var entrada_tipo := "aparatar"
	var entrada_de := Vector2.ZERO
	var entrada_para := Vector2.ZERO
	var entrada_atraso := 0.0
	var entrada_dur := 1.0
	var entrada_p := 0.0
	var entrada_frase_feita := false
	var frame_w := 192.0
	var frame_h := 256.0
	var folha_nova := true
	var escala_sprite := 1.0
	var base_sprite_y := -135.0
	var sprite: Sprite2D
	var sombra: Polygon2D
	var escudo: Polygon2D
	var aura: CPUParticles2D
	var anel_aura: Polygon2D
	var vassoura: Polygon2D
	var estrelas: Label
	var circulo: Node2D
	func set_pose(p: int) -> void:
		pose = p
		if not sprite:
			return
		var idx := p
		if not folha_nova:
			# folha antiga de 8 poses: 0 idle, 1-2 andar, 3 pulo, 4 atk, 5 cast, 6 hurt, 7 ko
			idx = [0, 0, 1, 2, 1, 2, 3, 1, 4, 4, 4, 4, 5, 5, 0, 6, 7, 5, 5][clampi(p, 0, 18)]
		sprite.region_rect = Rect2(idx * frame_w, 0, frame_w, frame_h)
		sprite.flip_h = dir < 0

func _ready() -> void:
	rng.randomize()
	carregar_save()
	mundo = Node2D.new()
	add_child(mundo)
	ui = CanvasLayer.new()
	add_child(ui)
	raiz_ui = Control.new()
	raiz_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(raiz_ui)
	conteudo_ui = Control.new()
	conteudo_ui.size = Vector2(W, H)
	conteudo_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz_ui.add_child(conteudo_ui)
	get_tree().root.size_changed.connect(atualizar_largura_tela)
	atualizar_largura_tela()
	musica_player = AudioStreamPlayer.new()
	add_child(musica_player)
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)
	fps_rotulo = Label.new()
	fps_rotulo.position = Vector2(8, 688)
	fps_rotulo.add_theme_font_size_override("font_size", 20)
	fps_rotulo.add_theme_color_override("font_color", Color(0.6, 1, 0.6))
	fps_rotulo.visible = false
	ui.add_child(fps_rotulo)
	multiplayer.peer_connected.connect(_mp_peer_conectado)
	multiplayer.peer_disconnected.connect(_mp_peer_desconectado)
	multiplayer.connected_to_server.connect(_mp_conectado)
	multiplayer.connection_failed.connect(_mp_falhou)
	mostrar_menu()

# ---------- tela cheia / largura dinâmica ----------
## Com stretch canvas_items + aspect expand, telas mais largas que 16:9
## (19.5:9, 20:9...) têm viewport mais larga que 1280 (ex.: 1600x720).
## O design continua em 1280x720: conteudo_ui e mundo são deslocados por
## desloc_x (centralizados), o fundo cobre a tela real, o HUD de luta é
## ancorado nas bordas reais e a arena usa a largura extra.
func atualizar_largura_tela() -> void:
	var vp := get_viewport_rect().size
	largura_tela = maxf(W, vp.x)
	altura_tela = maxf(H, vp.y)
	desloc_x = (largura_tela - W) / 2.0
	if conteudo_ui:
		conteudo_ui.position = Vector2(desloc_x, 0)
	if mundo:
		mundo.position.x = desloc_x
	if fps_rotulo:
		fps_rotulo.position = Vector2(10, altura_tela - 34)
	if fundo_menu_tex and is_instance_valid(fundo_menu_tex):
		fundo_menu_tex.size = Vector2(largura_tela, altura_tela)
	if fundo_menu_veu and is_instance_valid(fundo_menu_veu):
		fundo_menu_veu.position = Vector2(0, H * 0.55)
		fundo_menu_veu.size = Vector2(largura_tela, altura_tela - H * 0.55)
	for camada in [fundo, fundo_mid, fundo_fg]:
		if camada and is_instance_valid(camada) and camada.texture:
			var t: Texture2D = camada.texture
			var esc: float = maxf(largura_tela / float(t.get_width()),
				altura_tela / float(t.get_height())) * float(camada.get_meta("folga", 1.1))
			camada.scale = Vector2.ONE * esc
	if hud.has("hp0"):
		posicionar_hud()
		atualizar_banco_hud()
	posicionar_controles()

func arena_min() -> float:
	return 64.0 - desloc_x  # em coords do mundo (mundo já está deslocado)

func arena_max() -> float:
	return W + desloc_x - 64.0

func entrada_x(lado: int) -> float:
	# entrada mais afastada que na v3.2 (330/950), usando a arena larga
	return arena_min() + 222.0 if lado == 0 else arena_max() - 222.0

## Véu que cobre a tela REAL a partir de uma camada no espaço de design.
func veu_largo(pai: Node, cor: Color) -> ColorRect:
	var veu := ColorRect.new()
	veu.position = Vector2(-desloc_x, 0)
	veu.size = Vector2(largura_tela, altura_tela)
	veu.color = cor
	veu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(veu)
	return veu

func trazer_conteudo_pra_frente() -> void:
	if conteudo_ui and conteudo_ui.get_parent() == raiz_ui:
		raiz_ui.move_child(conteudo_ui, -1)

# ---------- utilidades ----------
func tex(caminho: String) -> Texture2D:
	if not tex_cache.has(caminho):
		tex_cache[caminho] = load(caminho)
	return tex_cache[caminho]

func tex_se_existir(caminho: String) -> Texture2D:
	if not ResourceLoader.exists(caminho):
		return null
	return tex(caminho)

func tocar(nome: String, vol := 1.0) -> void:
	var p: AudioStreamPlayer = sfx_players[sfx_idx]
	sfx_idx = (sfx_idx + 1) % sfx_players.size()
	p.stream = load("res://assets/audio/" + nome + ".wav")
	p.volume_db = linear_to_db(maxf(0.001, float(save.sfx) * vol))
	p.play()

func tocar_musica(nome: String) -> void:
	if musica_player.stream and musica_player.stream.resource_path.ends_with(nome + ".wav") and musica_player.playing:
		return
	var s: AudioStreamWAV = load("res://assets/audio/" + nome + ".wav")
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * 22050.0)
	musica_player.stream = s
	musica_player.volume_db = linear_to_db(maxf(0.001, float(save.musica) * 0.8))
	musica_player.play()

func falar_id(id: String, tipo: String) -> void:
	var caminho := "res://assets/vozes/" + id + "_" + tipo + ".wav"
	if not ResourceLoader.exists(caminho):
		return
	var chave := id + tipo
	if tempo_global - float(voz_cd.get(chave, -9.0)) < 1.1:
		return
	voz_cd[chave] = tempo_global
	var p: AudioStreamPlayer = sfx_players[sfx_idx]
	sfx_idx = (sfx_idx + 1) % sfx_players.size()
	p.stream = load(caminho)
	p.volume_db = linear_to_db(maxf(0.001, float(save.get("vozes", 0.9))))
	p.play()

func falar(l: Lutador, tipo: String, texto := "") -> void:
	falar_id(l.id, tipo)
	if texto != "":
		balao(l, texto)

func anel_choque(pos: Vector2, cor: Color, raio_max := 150.0) -> void:
	var anel := Line2D.new()
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(Vector2(cos(a), sin(a)) * 10.0)
	anel.points = pts
	anel.width = 7.0
	anel.default_color = Color(cor.r, cor.g, cor.b, 0.9)
	anel.position = pos
	anel.z_index = 24
	mundo.add_child(anel)
	anel.set_meta("cresce", raio_max / 10.0)
	fantasmas.append({"no": anel, "vida": 0.42, "vida_max": 0.42})

func linhas_velocidade(pos: Vector2, dir: int, cor: Color) -> void:
	for i in 11:
		var linha := Line2D.new()
		var y := pos.y - 196.0 + i * 20.0 + rng.randf_range(-5.0, 5.0)
		var comp := rng.randf_range(170.0, 340.0)
		linha.points = PackedVector2Array([Vector2(pos.x - dir * 26, y),
			Vector2(pos.x - dir * comp, y)])
		linha.width = rng.randf_range(2.5, 5.5)
		linha.default_color = Color(1, 1, 1, 0.75) if i % 3 == 0 else Color(cor.r, cor.g, cor.b, 0.65)
		linha.z_index = 14
		mundo.add_child(linha)
		fantasmas.append({"no": linha, "vida": 0.22, "vida_max": 0.22, "alfa_max": 0.8})

## Explosão estilo anime: clarao + detritos pixel quadrados com gravidade
## + fumaça que cresce e some. Usada em impactos fortes, ultimate e K.O.
func explosao_pixel(pos: Vector2, cor: Color, forca := 1.0) -> void:
	var clarao := Polygon2D.new()
	var cpts := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 16.0
		var r := (58.0 if k % 2 == 0 else 26.0) * forca
		cpts.append(Vector2(cos(a), sin(a)) * r)
	clarao.polygon = cpts
	clarao.color = Color(1, 0.96, 0.82, 0.95)
	clarao.position = pos
	clarao.z_index = 24
	mundo.add_child(clarao)
	clarao.set_meta("cresce", 2.2)
	fantasmas.append({"no": clarao, "vida": 0.28, "vida_max": 0.28, "alfa_max": 0.95})
	for i in int(20 * forca):
		var tam := rng.randf_range(5.0, 13.0) * forca
		var detrito := Polygon2D.new()
		detrito.polygon = PackedVector2Array([Vector2(-tam, -tam), Vector2(tam, -tam),
			Vector2(tam, tam), Vector2(-tam, tam)])
		detrito.color = [Color(1, 0.92, 0.6), cor.lightened(0.35), cor,
			Color(0.32, 0.28, 0.34)][i % 4]
		detrito.position = pos
		detrito.rotation = rng.randf() * TAU
		detrito.z_index = 23
		mundo.add_child(detrito)
		var ang := rng.randf() * TAU
		var vel := Vector2(cos(ang), sin(ang) - 0.55) * rng.randf_range(180.0, 460.0) * forca
		fantasmas.append({"no": detrito, "vida": rng.randf_range(0.45, 0.8),
			"vida_max": 0.8, "alfa_max": 1.0, "vel": vel, "giro": rng.randf_range(-9.0, 9.0)})
	for i in int(8 * forca):
		var fumaca := Polygon2D.new()
		var pts := PackedVector2Array()
		for k in 12:
			var a := TAU * k / 12.0
			pts.append(Vector2(cos(a), sin(a)) * rng.randf_range(16.0, 30.0) * forca)
		fumaca.polygon = pts
		fumaca.color = Color(0.42, 0.4, 0.48, 0.5)
		fumaca.position = pos + Vector2(rng.randf_range(-46, 46), rng.randf_range(-36, 20)) * forca
		fumaca.z_index = 22
		mundo.add_child(fumaca)
		fumaca.set_meta("cresce", 2.6)
		fantasmas.append({"no": fumaca, "vida": 0.75, "vida_max": 0.75, "alfa_max": 0.5,
			"vel": Vector2(rng.randf_range(-40, 40), rng.randf_range(-95, -45)), "sem_gravidade": true})

func salvar() -> void:
	var f := FileAccess.open("user://sumarius2d_save.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save))

func carregar_save() -> void:
	if FileAccess.file_exists("user://sumarius2d_save.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://sumarius2d_save.json"))
		if d is Dictionary:
			for k in d:
				save[k] = d[k]

func limpar() -> void:
	for c in raiz_ui.get_children():
		if c != conteudo_ui:
			c.queue_free()
	for c in conteudo_ui.get_children():
		c.queue_free()
	fundo_menu_tex = null
	fundo_menu_veu = null
	for c in mundo.get_children():
		c.queue_free()
	lutadores.clear()
	projeteis.clear()
	flutuantes.clear()
	baloes.clear()
	fantasmas.clear()
	anim_ui.clear()
	hud.clear()
	botoes.clear()
	botoes_ui.clear()
	estado_luta = ""
	pausado = false
	pausa_camada = null
	vs_camada = null
	fundo = null
	fundo_mid = null
	fundo_fg = null
	hitstop_t = 0.0
	shake = 0.0
	Engine.time_scale = 1.0
	mundo.position = Vector2(desloc_x, 0)

func rotulo(texto: String, tamanho: int, cor: Color, pos: Vector2, pai: Node = null, largura := 0.0) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.1, 0.9))
	l.add_theme_constant_override("outline_size", maxi(2, tamanho / 9))
	l.position = pos
	if largura > 0:
		l.size = Vector2(largura, tamanho * 1.7)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(pai if pai else conteudo_ui).add_child(l)
	return l

## v3.4: placas de botão/painel com degradê, gloss e borda brilhante
## (assets/ui gerados por tools/gerar_ui_graficos_v34.py, arte original).
func nome_placa(cor: Color) -> String:
	var mx := maxf(cor.r, maxf(cor.g, cor.b))
	var mn := minf(cor.r, minf(cor.g, cor.b))
	if mx - mn < 0.08:
		return "cinza"
	if cor.r > 0.45 and cor.g > 0.3 and cor.b < 0.3:
		return "dourado"
	if cor.r >= cor.g and cor.r >= cor.b:
		return "vermelho"
	if cor.g >= cor.r and cor.g >= cor.b:
		return "teal" if cor.b > cor.r + 0.08 else "verde"
	return "roxo" if cor.r > 0.22 else "azul"

func placa_textura(cor: Color, painel_escuro := false) -> StyleBox:
	var nome := "painel" if painel_escuro else "botao_" + nome_placa(cor)
	var t := tex_se_existir("res://assets/ui/" + nome + ".png")
	if t == null:
		return null
	var e := StyleBoxTexture.new()
	e.texture = t
	var m := 34.0 if painel_escuro else 30.0
	e.texture_margin_left = m
	e.texture_margin_right = m
	e.texture_margin_top = m
	e.texture_margin_bottom = m
	e.content_margin_left = 14
	e.content_margin_right = 14
	e.content_margin_top = 4
	e.content_margin_bottom = 4
	e.modulate_color = Color(1, 1, 1, cor.a)
	return e

func icone_para_texto(texto: String) -> String:
	if "🔒" in texto:
		return "cadeado"
	if "◀" in texto:
		return "seta_esq"
	if "▶" in texto:
		return "seta_dir"
	var t := texto.to_upper()
	if "MULTIPLAYER" in t or "CRIAR SALA" in t or "LOBBY" in t:
		return "globo"
	if "ADMIN" in t or "DESENVOLVEDOR" in t:
		return "chave_inglesa"
	if "HISTÓRIA" in t or "CAPÍTULO" in t or "CAPITULO" in t:
		return "livro"
	if "SOBREVIV" in t or "REVANCHE" in t:
		return "infinito"
	if "TORNEIO" in t or "CAMPE" in t or "VITÓRIA" in t:
		return "trofeu"
	if "TREINO" in t:
		return "alvo"
	if "LOJA" in t:
		return "loja"
	if "COMPRAR" in t or "MOEDA" in t:
		return "moeda"
	if "CONFIG" in t or "DIFICULDADE" in t:
		return "engrenagem"
	if "BATALHA" in t or "LUTAR" in t or "SELEÇÃO" in t or "USAR" in t:
		return "espadas"
	if "MENU" in t or "VOLTAR" in t or "SAIR" in t:
		return "voltar"
	if "PAUSA" in t:
		return "pausa"
	if "CONTINUAR" in t or "PRÓXIM" in t or "ENTRAR" in t or "PULAR" in t:
		return "seta_dir"
	if "ULTIMATE" in t:
		return "raio"
	return ""

func texto_sem_emoji(texto: String) -> String:
	var t := texto
	for e in ["⚔️", "⚔", "📖", "♾️", "♾", "🏆", "🎯", "🛒", "⚙️", "⚙", "🌐", "🛠️", "🛠",
			"⬅", "▶", "◀", "⏩", "🔁", "🎚", "🔒", "🪙", "👑", "💀", "⏸", "🏠", "➡", "✨", "🔮", "⚡"]:
		t = t.replace(e, "")
	return t.strip_edges()

func estilo_caixa(cor: Color, raio := 16, borda := Color(0.92, 0.76, 0.36), largura_borda := 3) -> StyleBox:
	# placas com degradê/brilho p/ botões e painéis; flat p/ detalhes pequenos
	if cor.a > 0.75 and raio >= 11 and largura_borda > 0 and maxf(cor.r, maxf(cor.g, cor.b)) < 0.88:
		var painel_escuro := raio >= 18 and cor.r < 0.16 and cor.g < 0.16 and cor.b < 0.32
		var placa := placa_textura(cor, painel_escuro)
		if placa:
			return placa
	var e := StyleBoxFlat.new()
	e.bg_color = cor
	e.border_color = borda
	e.set_border_width_all(largura_borda)
	e.set_corner_radius_all(raio)
	e.shadow_color = Color(0, 0, 0, 0.5)
	e.shadow_size = 7
	e.shadow_offset = Vector2(0, 3)
	e.anti_aliasing = true
	# margens enxutas: o tamanho mínimo não estoura o retângulo do botão
	e.content_margin_left = 8
	e.content_margin_right = 8
	e.content_margin_top = 2
	e.content_margin_bottom = 2
	return e

func botao(texto: String, ret: Rect2, acao: Callable, cor := Color(0.16, 0.12, 0.36, 0.95), fonte := 26, pai: Node = null) -> Button:
	var b := Button.new()
	var limpo := texto_sem_emoji(texto)
	b.text = limpo.to_upper() if fonte >= 19 else limpo
	var icone := icone_para_texto(texto)
	if icone != "" and ret.size.y >= 40:
		var ti := tex_se_existir("res://assets/ui/icone_" + icone + ".png")
		if ti:
			b.icon = ti
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", int(minf(ret.size.y * 0.66, 46.0)))
			b.add_theme_constant_override("h_separation", 10)
	b.position = ret.position
	b.size = ret.size
	b.pivot_offset = ret.size / 2.0
	b.clip_text = true
	var largura_texto := float(b.text.length()) * fonte * 0.66 + (96.0 if b.icon else 36.0)
	while fonte > 14 and largura_texto > ret.size.x:
		fonte -= 1
		largura_texto = float(b.text.length()) * fonte * 0.66 + (96.0 if b.icon else 36.0)
	b.add_theme_font_size_override("font_size", fonte)
	b.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color(1, 0.9, 0.6))
	b.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.09, 0.95))
	b.add_theme_constant_override("outline_size", maxi(3, fonte / 7))
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	b.add_theme_constant_override("shadow_offset_x", 2)
	b.add_theme_constant_override("shadow_offset_y", 2)
	b.add_theme_stylebox_override("normal", estilo_caixa(cor))
	b.add_theme_stylebox_override("hover", estilo_caixa(cor.lightened(0.22)))
	b.add_theme_stylebox_override("pressed", estilo_caixa(cor.lightened(0.38), 16, Color(1, 0.9, 0.5), 4))
	var t_press := tex_se_existir("res://assets/ui/botao_" + nome_placa(cor) + "_pressionado.png")
	if t_press and cor.a > 0.75:
		var sp := StyleBoxTexture.new()
		sp.texture = t_press
		sp.texture_margin_left = 30
		sp.texture_margin_right = 30
		sp.texture_margin_top = 30
		sp.texture_margin_bottom = 30
		sp.content_margin_left = 14
		sp.content_margin_right = 14
		sp.modulate_color = Color(1.18, 1.12, 1.0, cor.a)
		b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("focus", estilo_caixa(Color(0, 0, 0, 0), 16, Color(1, 0.9, 0.5, 0.7), 2))
	b.mouse_entered.connect(func() -> void:
		if is_instance_valid(b):
			b.create_tween().tween_property(b, "scale", Vector2.ONE * 1.035, 0.12))
	b.mouse_exited.connect(func() -> void:
		if is_instance_valid(b):
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.12))
	b.button_down.connect(func() -> void:
		if is_instance_valid(b):
			b.create_tween().tween_property(b, "scale", Vector2.ONE * 0.955, 0.06))
	b.button_up.connect(func() -> void:
		if is_instance_valid(b):
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	b.pressed.connect(func() -> void:
		tocar("clique", 0.7)
		acao.call())
	(pai if pai else conteudo_ui).add_child(b)
	return b

func painel(ret: Rect2, cor := Color(0.08, 0.06, 0.2, 0.9), pai: Node = null) -> Panel:
	var p := Panel.new()
	p.position = ret.position
	p.size = ret.size
	p.add_theme_stylebox_override("panel", estilo_caixa(cor, 20, Color(0.92, 0.76, 0.36, 0.9), 3))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(pai if pai else conteudo_ui).add_child(p)
	# brilho de vidro no topo do painel (estilo arcade)
	var gloss := ColorRect.new()
	gloss.position = Vector2(10, 6)
	gloss.size = Vector2(maxf(0.0, ret.size.x - 20), minf(26.0, ret.size.y * 0.16))
	gloss.color = Color(1, 1, 1, 0.07)
	gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(gloss)
	return p

## Brilho radial suave (aura atrás de personagens/logo).
func brilho_ui(pos: Vector2, tam: float, cor: Color, pai: Node = null) -> TextureRect:
	var tr := TextureRect.new()
	var t := tex_se_existir("res://assets/ui/brilho.png")
	if t:
		tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.position = pos
	tr.size = Vector2(tam, tam)
	tr.modulate = cor
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(pai if pai else conteudo_ui).add_child(tr)
	var tw := tr.create_tween().set_loops()
	tw.tween_property(tr, "modulate:a", cor.a * 0.55, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(tr, "modulate:a", cor.a, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tr

## Faixa de título arcade: placa + texto com contorno.
func titulo_tela(texto: String, ret: Rect2, fonte := 40) -> void:
	var faixa := painel(ret, Color(0.1, 0.07, 0.26, 0.88))
	var t_faixa := tex_se_existir("res://assets/ui/faixa_titulo.png")
	if t_faixa:
		var sf := StyleBoxTexture.new()
		sf.texture = t_faixa
		sf.texture_margin_left = 90
		sf.texture_margin_right = 90
		sf.texture_margin_top = 24
		sf.texture_margin_bottom = 24
		faixa.add_theme_stylebox_override("panel", sf)
	var l := rotulo(texto_sem_emoji(texto).to_upper(), fonte, Color(1, 0.87, 0.42),
		ret.position + Vector2(0, (ret.size.y - fonte * 1.35) / 2.0), null, ret.size.x)
	l.size = Vector2(ret.size.x, fonte * 1.4)

func fundo_tela(cenario: String, escurecer := 0.25) -> void:
	# fundo cobre a tela REAL inteira (sem bordas pretas em 19.5:9/20:9)
	var tr := TextureRect.new()
	tr.texture = tex("res://assets/stages/" + cenario + ".png")
	tr.position = Vector2.ZERO
	tr.size = Vector2(largura_tela, altura_tela)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.modulate = Color(1 - escurecer, 1 - escurecer, 1 - escurecer)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz_ui.add_child(tr)
	fundo_menu_tex = tr
	# véu escuro embaixo p/ destacar botões
	var veu := ColorRect.new()
	veu.position = Vector2(0, H * 0.55)
	veu.size = Vector2(largura_tela, altura_tela - H * 0.55)
	veu.color = Color(0.03, 0.02, 0.09, 0.42)
	veu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz_ui.add_child(veu)
	fundo_menu_veu = veu
	# faixas diagonais translúcidas + faíscas flutuantes (fundo vivo)
	for i in 3:
		var faixa := Polygon2D.new()
		var fx := largura_tela * (0.12 + i * 0.34)
		faixa.polygon = PackedVector2Array([Vector2(fx, altura_tela), Vector2(fx + 150, altura_tela),
			Vector2(fx + 430, 0), Vector2(fx + 280, 0)])
		faixa.color = Color(0.65, 0.5, 1.0, 0.05)
		raiz_ui.add_child(faixa)
	var rng_f := RandomNumberGenerator.new()
	rng_f.seed = 4242
	for i in 22:
		var f := Label.new()
		f.text = "✦"
		f.add_theme_font_size_override("font_size", rng_f.randi_range(13, 30))
		f.add_theme_color_override("font_color",
			Color(1, 0.88, 0.5, rng_f.randf_range(0.25, 0.75)))
		f.position = Vector2(rng_f.randf() * largura_tela, rng_f.randf() * altura_tela * 0.85)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz_ui.add_child(f)
		var tw := f.create_tween().set_loops()
		var dy := rng_f.randf_range(14.0, 34.0)
		tw.tween_property(f, "position:y", f.position.y - dy, rng_f.randf_range(1.6, 3.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(f, "position:y", f.position.y, rng_f.randf_range(1.6, 3.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	trazer_conteudo_pra_frente()
	# transição rápida ao trocar de tela (não repete em rebuild da mesma tela)
	if ultimo_fundo != "" and ultimo_fundo != cenario:
		var fade := ColorRect.new()
		fade.position = Vector2.ZERO
		fade.size = Vector2(largura_tela, altura_tela)
		fade.color = Color(0.02, 0.01, 0.07, 0.88)
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz_ui.add_child(fade)
		fade.create_tween().tween_property(fade, "color:a", 0.0, 0.34)
		fade.create_tween().tween_callback(fade.queue_free).set_delay(0.38)
	ultimo_fundo = cenario

func retrato(id: String, pos: Vector2, tam: float, pai: Node = null) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex("res://assets/portraits/" + id + ".png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.position = pos
	tr.size = Vector2(tam, tam)
	tr.custom_minimum_size = Vector2(tam, tam)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(pai if pai else conteudo_ui).add_child(tr)
	return tr

func retrato_emoldurado(id: String, pos: Vector2, tam: float, cor_borda := Color(0.95, 0.78, 0.38), pai: Node = null) -> Control:
	var caixa := Control.new()
	caixa.position = pos
	caixa.size = Vector2(tam, tam)
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(pai if pai else conteudo_ui).add_child(caixa)
	var moldura := Panel.new()
	moldura.position = Vector2(-4, -4)
	moldura.size = Vector2(tam + 8, tam + 8)
	moldura.add_theme_stylebox_override("panel", estilo_caixa(Color(0.05, 0.04, 0.12, 0.95), 12, cor_borda, 3))
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(moldura)
	var interna := Panel.new()
	interna.position = Vector2(-1, -1)
	interna.size = Vector2(tam + 2, tam + 2)
	interna.add_theme_stylebox_override("panel",
		estilo_caixa(Color(0, 0, 0, 0), 10, Color(1, 1, 1, 0.55), 1))
	interna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(interna)
	var tr := retrato(id, Vector2.ZERO, tam, caixa)
	var brilho := ColorRect.new()
	brilho.position = Vector2(3, 3)
	brilho.size = Vector2(tam - 6, tam * 0.3)
	brilho.color = Color(1, 1, 1, 0.1)
	brilho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(brilho)
	caixa.set_meta("retrato", tr)
	return caixa

## Sprite grande animado (idle 0/1) em telas de menu/seleção/loja/resultado.
func sprite_ui(id: String, pos: Vector2, altura: float, virado := false, pai: Node = null) -> TextureRect:
	var folha := tex("res://assets/sprites/" + id + ".png")
	var nova := folha.get_width() >= 3000
	var fw := folha.get_width() / (19.0 if nova else 8.0)
	var fh := float(folha.get_height())
	var atlas := AtlasTexture.new()
	atlas.atlas = folha
	atlas.region = Rect2(0, 0, fw, fh)
	var tr := TextureRect.new()
	tr.texture = atlas
	tr.size = Vector2(altura * fw / fh, altura)
	tr.position = pos
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.flip_h = virado
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	(pai if pai else conteudo_ui).add_child(tr)
	anim_ui.append({"no": tr, "atlas": atlas, "fw": fw, "fh": fh, "nova": nova,
		"base_y": pos.y, "t": rng.randf() * 0.5, "fase": rng.randf() * TAU})
	return tr

func desbloqueado(id: String) -> bool:
	if dev_liberado:
		return true
	return id in save.desbloqueados

func frase(id: String, tipo: int) -> String:
	# tipo: 0 entrada, 1 vitória
	if Dados.FRASES.has(id):
		return Dados.FRASES[id][tipo]
	return Dados.FRASES_PADRAO[tipo]

func tipo_entrada(id: String) -> String:
	return Dados.ENTRADAS.get(id, "aparatar")

func barra_stat(pos: Vector2, rot: String, frac: float, cor: Color, largura := 250.0) -> void:
	rotulo(rot, 20, Color(0.95, 0.92, 1), pos)
	var fundo_b := Panel.new()
	fundo_b.position = pos + Vector2(112, 2)
	fundo_b.size = Vector2(largura, 20)
	fundo_b.add_theme_stylebox_override("panel", estilo_caixa(Color(0.05, 0.04, 0.12, 0.9), 8, Color(0.9, 0.75, 0.35, 0.6), 2))
	conteudo_ui.add_child(fundo_b)
	var frente := Panel.new()
	frente.position = pos + Vector2(114, 4)
	frente.size = Vector2(maxf(6.0, (largura - 4.0) * clampf(frac, 0.0, 1.0)), 16)
	frente.add_theme_stylebox_override("panel", estilo_caixa(cor, 7, Color(0, 0, 0, 0), 0))
	conteudo_ui.add_child(frente)
	var gloss_b := ColorRect.new()
	gloss_b.position = Vector2(114, 5)
	gloss_b.size = Vector2(frente.size.x, 6)
	gloss_b.color = Color(1, 1, 1, 0.35)
	gloss_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	conteudo_ui.add_child(gloss_b)
	for i in range(1, 10):
		var tick := ColorRect.new()
		tick.position = pos + Vector2(112 + largura * i / 10.0, 3)
		tick.size = Vector2(2, 18)
		tick.color = Color(0.03, 0.02, 0.08, 0.6)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		conteudo_ui.add_child(tick)

func stats_personagem(id: String, pos: Vector2, largura := 250.0) -> void:
	var d: Array = Dados.LUTADORES[id]
	barra_stat(pos, "PODER", float(d[3]) / 80.0, Color(0.95, 0.45, 0.3), largura)
	barra_stat(pos + Vector2(0, 36), "VIDA", float(d[1]) / 850.0, Color(0.4, 0.9, 0.45), largura)
	barra_stat(pos + Vector2(0, 72), "MAGIA", float(d[4]) / 100.0, Color(0.45, 0.65, 1.0), largura)
	barra_stat(pos + Vector2(0, 108), "VELOC.", (float(d[2]) - 230.0) / 200.0, Color(0.95, 0.85, 0.35), largura)

func feiticos_texto(id: String) -> String:
	var d: Array = Dados.LUTADORES[id]
	return "✨ Z (30 mana): %s\n🔮 Z+ (45 mana): %s\n⚡ ULTIMATE: %s" % [d[8], d[9], d[10]]

# ---------- menu ----------
func mostrar_menu() -> void:
	limpar()
	tela = "menu"
	tocar_musica("musica_menu")
	fundo_tela("lago", 0.1)
	# auras atrás dos personagens + painel central dos botões
	brilho_ui(Vector2(-70, 250), 520, Color(0.45, 0.75, 1, 0.5))
	brilho_ui(Vector2(830, 250), 520, Color(0.75, 0.4, 1, 0.5))
	painel(Rect2(392, 218, 496, 478), Color(0.05, 0.04, 0.16, 0.62))
	# personagens grandes em idle dos dois lados
	sprite_ui("harry", Vector2(28, 300), 380)
	sprite_ui("hermione", Vector2(215, 420), 260)
	sprite_ui("voldemort", Vector2(968, 300), 380, true)
	sprite_ui("dumbledore", Vector2(812, 420), 260, true)
	# logo animado (pulso + brilho + sombra roxa deslocada, cores vivas)
	var logo_fundo := rotulo("SUMARIUS 2D", 92, Color(0.16, 0.05, 0.34, 0.95), Vector2(190, 36), null, 900)
	logo_fundo.size = Vector2(900, 115)
	var logo_sombra := rotulo("⚡ SUMARIUS 2D ⚡", 86, Color(0.55, 0.2, 0.85, 0.85), Vector2(195, 32), null, 900)
	logo_sombra.size = Vector2(900, 110)
	var logo := rotulo("⚡ SUMARIUS 2D ⚡", 86, Color(1, 0.85, 0.4), Vector2(190, 26), null, 900)
	logo.size = Vector2(900, 110)
	logo.pivot_offset = Vector2(450, 55)
	var tw := logo.create_tween().set_loops()
	tw.tween_property(logo, "scale", Vector2.ONE * 1.045, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(logo, "modulate", Color(1.18, 1.1, 0.85), 0.9)
	tw.tween_property(logo, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(logo, "modulate", Color.WHITE, 0.9)
	rotulo("✦ LENDAS DE HOGWARTS — DUELOS DE BRUXOS ✦", 27, Color(1, 0.92, 0.6), Vector2(240, 140), null, 800)
	painel(Rect2(430, 176, 420, 44), Color(0.06, 0.05, 0.16, 0.88))
	var ic_moeda := tex_se_existir("res://assets/ui/icone_moeda.png")
	if ic_moeda:
		var tr_m := TextureRect.new()
		tr_m.texture = ic_moeda
		tr_m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_m.stretch_mode = TextureRect.STRETCH_SCALE
		tr_m.position = Vector2(452, 182)
		tr_m.size = Vector2(32, 32)
		tr_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		conteudo_ui.add_child(tr_m)
	var ic_trofeu := tex_se_existir("res://assets/ui/icone_trofeu.png")
	if ic_trofeu:
		var tr_t := TextureRect.new()
		tr_t.texture = ic_trofeu
		tr_t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_t.stretch_mode = TextureRect.STRETCH_SCALE
		tr_t.position = Vector2(648, 182)
		tr_t.size = Vector2(32, 32)
		tr_t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		conteudo_ui.add_child(tr_t)
	var rot_moedas := rotulo("%d MOEDAS" % int(save.moedas), 23, Color(1, 0.9, 0.55), Vector2(492, 184))
	rot_moedas.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var rot_vit := rotulo("%d VITÓRIAS" % int(save.vitorias), 23, Color(1, 0.9, 0.55), Vector2(688, 184))
	rot_vit.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var batalha := botao("⚔️  IR PARA A BATALHA", Rect2(412, 230, 456, 80), func() -> void:
		modo_sel = "livre"
		mostrar_selecao(), Color(0.78, 0.16, 0.12, 0.98), 36)
	var tw2 := batalha.create_tween().set_loops()
	tw2.tween_property(batalha, "scale", Vector2.ONE * 1.03, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw2.tween_property(batalha, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var modos := [
		["📖 HISTÓRIA", "historia"], ["♾️ SOBREVIVÊNCIA", "sobrevivencia"],
		["🏆 TORNEIO", "torneio"], ["🎯 TREINO", "treino"],
		["🛒 LOJA", "loja"], ["⚙️ CONFIGURAÇÕES", "config"],
	]
	var cores_modos := [Color(0.2, 0.34, 0.78, 0.97), Color(0.5, 0.2, 0.72, 0.97),
		Color(0.78, 0.52, 0.08, 0.97), Color(0.14, 0.52, 0.3, 0.97),
		Color(0.72, 0.44, 0.1, 0.97), Color(0.3, 0.32, 0.42, 0.97)]
	for i in modos.size():
		var m: Array = modos[i]
		var col := i % 2
		var lin := i / 2
		botao(m[0], Rect2(412 + col * 234, 322 + lin * 76, 222, 64), func() -> void:
			modo_sel = m[1]
			if m[1] == "loja":
				mostrar_loja()
			elif m[1] == "config":
				mostrar_config()
			elif m[1] == "historia":
				mostrar_historia()
			else:
				mostrar_selecao(), cores_modos[i], 19 if m[0].length() > 15 else 23)
	botao("🌐 TORNEIO MULTIPLAYER", Rect2(412, 552, 456, 52), func() -> void: mostrar_mp(), Color(0.08, 0.5, 0.52, 0.97), 24)
	# v3.3: botão ADMIN grande e visível já na tela inicial (funções atrás da senha)
	var admin_btn := botao("🛠️ ADMIN", Rect2(412, 614, 456, 60), func() -> void: abrir_login_dev(), Color(0.8, 0.13, 0.1, 0.98), 29)
	admin_btn.name = "BotaoAdmin"
	var tw_admin := admin_btn.create_tween().set_loops()
	tw_admin.tween_property(admin_btn, "scale", Vector2.ONE * 1.025, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw_admin.tween_property(admin_btn, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var dev_btn := botao("⚙", Rect2(1226, 664, 44, 44), func() -> void: abrir_login_dev(), Color(0.1, 0.09, 0.24, 0.55), 20)
	dev_btn.modulate.a = 0.35
	var segurar_logo := Button.new()
	segurar_logo.position = Vector2(390, 20)
	segurar_logo.size = Vector2(500, 110)
	segurar_logo.modulate.a = 0.0
	segurar_logo.button_down.connect(func() -> void: dev_logo_t = tempo_global)
	segurar_logo.button_up.connect(func() -> void: dev_logo_t = -1.0)
	conteudo_ui.add_child(segurar_logo)
	var aviso := rotulo("Jogo de fã, não comercial e não oficial.", 15, Color(0.88, 0.88, 0.96, 0.8), Vector2(16, 692), null, 380)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

# ---------- seleção estilo Z Legends ----------
func mostrar_selecao() -> void:
	limpar()
	tela = "selecao"
	fundo_tela("salao", 0.35)
	var titulos := {"livre": "⚔️ ESCOLHA SEU BRUXO", "sobrevivencia": "♾️ SOBREVIVÊNCIA", "torneio": "🏆 TORNEIO", "treino": "🎯 TREINO"}
	titulo_tela(titulos.get(modo_sel, "BATALHA"), Rect2(18, 8, 520, 62), 36)
	painel(Rect2(958, 12, 148, 52), Color(0.06, 0.05, 0.16, 0.88))
	rotulo("🪙 %d" % int(save.moedas), 27, Color(1, 0.9, 0.55), Vector2(958, 20), null, 148)
	botao("⬅ Menu", Rect2(1120, 12, 135, 52), func() -> void: mostrar_menu(), Color(0.16, 0.12, 0.36, 0.95), 22)
	if modo_sel == "livre":
		for i in 3:
			var n := i + 1
			var cor := Color(0.62, 0.4, 0.1, 0.97) if tamanho_time == n else Color(0.16, 0.12, 0.36, 0.95)
			botao("%dv%d" % [n, n], Rect2(560 + i * 108, 14, 96, 52), func() -> void:
				tamanho_time = n
				while time_sel.size() > n:
					time_sel.pop_back()
				mostrar_selecao(), cor, 26)
	else:
		tamanho_time = 1
		while time_sel.size() > 1:
			time_sel.pop_back()
	if not foco_sel in Dados.LUTADORES:
		foco_sel = time_sel[0]
	# grade à esquerda
	grade_personagens(Rect2(22, 82, 562, 522), foco_sel, func(id: String) -> void:
		foco_sel = id
		if desbloqueado(id):
			if id in time_sel:
				if time_sel.size() > 1:
					time_sel.erase(id)
			elif time_sel.size() < tamanho_time:
				time_sel.append(id)
			else:
				time_sel[time_sel.size() - 1] = id
		mostrar_selecao())
	# prévia grande à direita
	painel(Rect2(600, 82, 658, 404))
	preview_personagem(foco_sel, Vector2(618, 96), true)
	# time escolhido dentro do painel
	rotulo("SEU TIME:", 20, Color(1, 0.85, 0.4), Vector2(892, 428))
	for i in tamanho_time:
		var px := 1004.0 + i * 76.0
		if i < time_sel.size():
			retrato_emoldurado(time_sel[i], Vector2(px, 420), 58, Color(0.95, 0.78, 0.38))
		else:
			painel(Rect2(px, 420, 58, 58), Color(0.05, 0.04, 0.12, 0.7))
			rotulo("?", 32, Color(0.8, 0.8, 0.9), Vector2(px, 430), null, 58)
	# miniaturas de cenário
	painel(Rect2(600, 498, 658, 106))
	rotulo("CENÁRIO: %s" % Dados.CENARIOS[cenario_sel], 21, Color(1, 0.85, 0.4), Vector2(618, 504))
	var cids := Dados.CENARIOS.keys()
	for i in cids.size():
		var cid: String = cids[i]
		var tx := 618.0 + i * 79.0
		var mold := Panel.new()
		mold.position = Vector2(tx - 3, 533)
		mold.size = Vector2(76, 60)
		mold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mold.add_theme_stylebox_override("panel", estilo_caixa(
			Color(0.72, 0.5, 0.08, 1) if cenario_sel == cid else Color(0.14, 0.12, 0.3, 0.95),
			8, Color(1, 0.88, 0.45) if cenario_sel == cid else Color(0.75, 0.68, 0.5, 0.7),
			4 if cenario_sel == cid else 2))
		conteudo_ui.add_child(mold)
		if cenario_sel == cid:
			var tw_m := mold.create_tween().set_loops()
			tw_m.tween_property(mold, "modulate", Color(1.25, 1.15, 0.9), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw_m.tween_property(mold, "modulate", Color.WHITE, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var tb := TextureButton.new()
		tb.texture_normal = tex("res://assets/stages/" + cid + ".png")
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
		tb.position = Vector2(tx, 536)
		tb.size = Vector2(70, 54)
		tb.pressed.connect(func() -> void:
			tocar("clique", 0.6)
			cenario_sel = cid
			mostrar_selecao())
		conteudo_ui.add_child(tb)
	# rodapé: dificuldade (popup) + lutar
	if modo_sel != "treino":
		var difs := ["Fácil", "Normal", "Difícil", "Lendário"]
		botao("🎚 Dificuldade: %s ▾" % difs[int(save.dificuldade)], Rect2(600, 620, 320, 82),
			func() -> void: popup_dificuldade(), Color(0.2, 0.16, 0.44, 0.97), 25)
	else:
		rotulo("🎯 O boneco de treino não ataca e regenera vida.", 21, Color.WHITE, Vector2(600, 648))
	var lutar := botao("⚔️ LUTAR!", Rect2(938, 620, 320, 82), func() -> void: iniciar_modo(), Color(0.62, 0.15, 0.14, 0.98), 40)
	var tw := lutar.create_tween().set_loops()
	tw.tween_property(lutar, "scale", Vector2.ONE * 1.03, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(lutar, "scale", Vector2.ONE, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	rotulo("Toque num bruxo para ver e escolher.\nCadeado = comprar na Loja.", 19, Color(0.92, 0.92, 1), Vector2(30, 638))

func preview_personagem(id: String, pos: Vector2, na_selecao: bool) -> void:
	var d: Array = Dados.LUTADORES[id]
	brilho_ui(pos + Vector2(-46, -26), 340, Color(d[7].r, d[7].g, d[7].b, 0.42))
	var pedestal := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(Vector2(cos(a) * 104, sin(a) * 20))
	pedestal.polygon = pts
	pedestal.color = Color(0.98, 0.8, 0.4, 0.32)
	pedestal.position = pos + Vector2(112, 302)
	conteudo_ui.add_child(pedestal)
	var spr := sprite_ui(id, pos, 300)
	if na_selecao and not desbloqueado(id):
		spr.modulate = Color(0.45, 0.45, 0.55)
	var nx := pos.x + 248.0
	rotulo(d[0], 36, Color(1, 0.88, 0.45), Vector2(nx, pos.y), null, 380)
	stats_personagem(id, Vector2(nx, pos.y + 58), 238.0)
	var feit := rotulo(feiticos_texto(id), 21, Color(0.94, 0.94, 1), Vector2(nx, pos.y + 204), null, 390)
	feit.size = Vector2(390, 118)
	feit.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if na_selecao and not desbloqueado(id):
		rotulo("🔒 %d moedas" % int(d[6]), 26, Color(1, 0.85, 0.4), Vector2(pos.x, pos.y + 302), null, 230)
		if true:
			botao("🛒 IR À LOJA", Rect2(pos.x + 18, pos.y + 336, 196, 52), func() -> void:
				foco_loja = id
				mostrar_loja(), Color(0.55, 0.38, 0.1, 0.97), 23)

func popup_dificuldade() -> void:
	var camada := Control.new()
	camada.set_anchors_preset(Control.PRESET_FULL_RECT)
	conteudo_ui.add_child(camada)
	veu_largo(camada, Color(0.02, 0.02, 0.07, 0.72))
	var p := Panel.new()
	p.position = Vector2(390, 180)
	p.size = Vector2(500, 380)
	p.add_theme_stylebox_override("panel", estilo_caixa(Color(0.09, 0.07, 0.22, 0.98), 22, Color(0.95, 0.78, 0.38), 3))
	camada.add_child(p)
	rotulo("🎚 DIFICULDADE DA IA", 34, Color(1, 0.85, 0.4), Vector2(390, 205), camada, 500)
	var difs := [["😊 Fácil", "para aprender"], ["😐 Normal", "duelo justo"], ["😤 Difícil", "IA agressiva"], ["👑 Lendário", "quase perfeita"]]
	for i in 4:
		var cor := Color(0.62, 0.4, 0.1, 0.97) if int(save.dificuldade) == i else Color(0.18, 0.14, 0.4, 0.97)
		var b := Button.new()
		b.text = "%s — %s" % [difs[i][0], difs[i][1]]
		b.position = Vector2(450, 268 + i * 68)
		b.size = Vector2(380, 56)
		b.add_theme_font_size_override("font_size", 25)
		b.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
		b.add_theme_stylebox_override("normal", estilo_caixa(cor, 14))
		b.add_theme_stylebox_override("hover", estilo_caixa(cor.lightened(0.2), 14))
		b.add_theme_stylebox_override("pressed", estilo_caixa(cor.lightened(0.35), 14))
		b.pressed.connect(func() -> void:
			tocar("clique", 0.7)
			save.dificuldade = i
			salvar()
			if tela == "selecao":
				mostrar_selecao()
			elif tela == "config":
				mostrar_config()
			else:
				camada.queue_free())
		camada.add_child(b)
	var fechar := Button.new()
	fechar.text = "✕"
	fechar.position = Vector2(828, 192)
	fechar.size = Vector2(48, 48)
	fechar.add_theme_font_size_override("font_size", 24)
	fechar.add_theme_stylebox_override("normal", estilo_caixa(Color(0.4, 0.14, 0.14, 0.97), 12))
	fechar.pressed.connect(func() -> void: camada.queue_free())
	camada.add_child(fechar)

func grade_personagens(area: Rect2, foco: String, ao_clicar: Callable) -> void:
	var cols := 5
	var cw := area.size.x / cols
	var ch := area.size.y / 5.0
	for i in Dados.ORDEM.size():
		var id: String = Dados.ORDEM[i]
		var dados: Array = Dados.LUTADORES[id]
		var x := area.position.x + (i % cols) * cw
		var y := area.position.y + (i / cols) * ch
		var sel := id in time_sel and tela == "selecao"
		var cor := Color(0.5, 0.36, 0.09, 0.97) if sel else Color(0.1, 0.08, 0.26, 0.92)
		var b := botao("", Rect2(x + 3, y + 3, cw - 6, ch - 6), func() -> void: ao_clicar.call(id), cor, 14)
		if id == foco:
			b.add_theme_stylebox_override("normal", estilo_caixa(Color(0.72, 0.5, 0.1, 0.98), 16, Color(1, 0.9, 0.45), 5))
			var tw_f := b.create_tween().set_loops()
			tw_f.tween_property(b, "modulate", Color(1.22, 1.14, 0.9), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw_f.tween_property(b, "modulate", Color.WHITE, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var tam := ch - 44.0
		var tr := retrato(id, Vector2((cw - 6 - tam) / 2.0, 4), tam, b)
		if not desbloqueado(id):
			tr.modulate = Color(0.38, 0.38, 0.45)
			rotulo("🔒%d" % int(dados[6]), 16, Color(1, 0.85, 0.4), Vector2(0, ch - 66), b, cw - 6)
		if sel:
			rotulo("★ TIME", 14, Color(0.55, 1, 0.6), Vector2(0, 5), b, cw - 6)
		var nome_curto: String = "Harry ★" if id == "harry_mestre" else String(dados[0]).split(" ")[0]
		rotulo(nome_curto, 15, Color.WHITE, Vector2(0, ch - 38), b, cw - 6)

func oponente_aleatorio(excluir: Array) -> String:
	var pool: Array = []
	for id in Dados.ORDEM:
		if not id in excluir:
			pool.append(id)
	return pool[rng.randi() % pool.size()]

func iniciar_modo() -> void:
	var inimigos: Array = []
	for i in tamanho_time:
		inimigos.append(oponente_aleatorio(time_sel + inimigos))
	cfg_luta = {"modo": modo_sel, "cenario": cenario_sel, "time": time_sel.duplicate(),
		"inimigos": inimigos, "dificuldade": int(save.dificuldade), "vitorias_seq": 0, "rodada": 0}
	if modo_sel == "treino":
		cfg_luta.dificuldade = -1
	iniciar_luta()

# ---------- loja / config / história ----------
func mostrar_loja() -> void:
	limpar()
	tela = "loja"
	fundo_tela("hogsmeade", 0.35)
	titulo_tela("🛒 LOJA DE PERSONAGENS", Rect2(18, 8, 560, 62), 36)
	painel(Rect2(858, 12, 248, 52), Color(0.06, 0.05, 0.16, 0.88))
	rotulo("🪙 %d MOEDAS" % int(save.moedas), 26, Color(1, 0.9, 0.55), Vector2(858, 20), null, 248)
	botao("⬅ Menu", Rect2(1120, 12, 135, 52), func() -> void: mostrar_menu(), Color(0.16, 0.12, 0.36, 0.95), 22)
	if not foco_loja in Dados.LUTADORES:
		foco_loja = "hermione"
	grade_personagens(Rect2(22, 82, 562, 522), foco_loja, func(id: String) -> void:
		foco_loja = id
		mostrar_loja())
	painel(Rect2(600, 82, 658, 404))
	preview_personagem(foco_loja, Vector2(618, 96), false)
	var preco := int(Dados.LUTADORES[foco_loja][6])
	var tem := desbloqueado(foco_loja)
	if tem:
		rotulo("✅ Você já tem este bruxo!", 27, Color(0.55, 1, 0.6), Vector2(624, 430))
		botao("⚔️ USAR NA BATALHA", Rect2(938, 620, 320, 82), func() -> void:
			if not foco_loja in time_sel:
				time_sel = [foco_loja]
			foco_sel = foco_loja
			modo_sel = "livre"
			mostrar_selecao(), Color(0.2, 0.45, 0.2, 0.97), 27)
	else:
		var pode := int(save.moedas) >= preco
		rotulo("Preço: 🪙 %d   •   Saldo: 🪙 %d" % [preco, int(save.moedas)], 27,
			Color(1, 0.9, 0.55) if pode else Color(1, 0.55, 0.45), Vector2(624, 430))
		botao("🛒 COMPRAR %d🪙" % preco, Rect2(938, 620, 320, 82), func() -> void:
			if int(save.moedas) >= preco and not desbloqueado(foco_loja):
				save.moedas = int(save.moedas) - preco
				save.desbloqueados.append(foco_loja)
				salvar()
				tocar("moeda")
				tocar("vitoria", 0.6)
				mostrar_loja()
			else:
				tocar("impacto", 0.6),
			Color(0.55, 0.38, 0.08, 0.98) if pode else Color(0.3, 0.28, 0.34, 0.95), 27)
	var dica := rotulo("Venha lutar para ganhar moedas e desbloquear todos!", 21, Color.WHITE, Vector2(600, 632), null, 320)
	dica.size = Vector2(320, 66)
	rotulo("Toque num bruxo para ver o destaque, stats e feitiços.", 20, Color(0.92, 0.92, 1), Vector2(30, 650))

func estilizar_campo(campo: LineEdit) -> void:
	campo.add_theme_stylebox_override("normal",
		estilo_caixa(Color(0.07, 0.06, 0.2, 0.97), 14, Color(0.92, 0.76, 0.36, 0.85), 2))
	campo.add_theme_stylebox_override("focus",
		estilo_caixa(Color(0.12, 0.1, 0.3, 0.98), 14, Color(1, 0.88, 0.45), 3))
	campo.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	campo.add_theme_color_override("font_placeholder_color", Color(0.75, 0.78, 0.9, 0.8))
	campo.add_theme_color_override("caret_color", Color(1, 0.88, 0.45))

func estilizar_slider(sl: HSlider) -> void:
	sl.add_theme_stylebox_override("slider", estilo_caixa(Color(0.08, 0.07, 0.22, 0.95), 10, Color(0.92, 0.76, 0.36, 0.8), 2))
	sl.add_theme_stylebox_override("grabber_area", estilo_caixa(Color(0.72, 0.5, 0.1, 0.97), 10, Color(0, 0, 0, 0), 0))
	sl.add_theme_stylebox_override("grabber_area_highlight", estilo_caixa(Color(0.85, 0.62, 0.14, 0.97), 10, Color(0, 0, 0, 0), 0))

func mostrar_config() -> void:
	limpar()
	tela = "config"
	fundo_tela("salao", 0.4)
	painel(Rect2(330, 58, 620, 604))
	titulo_tela("⚙️ CONFIGURAÇÕES", Rect2(370, 78, 540, 62), 38)
	rotulo("🎵 MÚSICA", 25, Color.WHITE, Vector2(392, 176))
	var sm := HSlider.new()
	sm.min_value = 0; sm.max_value = 1; sm.step = 0.05; sm.value = float(save.musica)
	sm.position = Vector2(560, 180); sm.size = Vector2(300, 40)
	sm.value_changed.connect(func(v: float) -> void:
		save.musica = v
		musica_player.volume_db = linear_to_db(maxf(0.001, v * 0.8))
		salvar())
	estilizar_slider(sm)
	conteudo_ui.add_child(sm)
	rotulo("🔊 EFEITOS", 25, Color.WHITE, Vector2(392, 242))
	var ss := HSlider.new()
	ss.min_value = 0; ss.max_value = 1; ss.step = 0.05; ss.value = float(save.sfx)
	ss.position = Vector2(560, 246); ss.size = Vector2(300, 40)
	ss.value_changed.connect(func(v: float) -> void:
		save.sfx = v
		salvar()
		tocar("feitico", 0.7))
	estilizar_slider(ss)
	conteudo_ui.add_child(ss)
	rotulo("🎚 DIFICULDADE DA IA", 25, Color.WHITE, Vector2(392, 310), null, 480)
	var difs := ["Fácil", "Normal", "Difícil", "Lendário"]
	for i in 4:
		var cor := Color(0.62, 0.4, 0.1, 0.97) if int(save.dificuldade) == i else Color(0.2, 0.16, 0.44, 0.95)
		botao(difs[i], Rect2(386 + i * 132, 352, 124, 56), func() -> void:
			save.dificuldade = i
			salvar()
			mostrar_config(), cor, 20)
	rotulo("🗣 VOZES", 25, Color.WHITE, Vector2(392, 434))
	var sv := HSlider.new()
	sv.min_value = 0; sv.max_value = 1; sv.step = 0.05; sv.value = float(save.get("vozes", 0.9))
	sv.position = Vector2(560, 438); sv.size = Vector2(300, 36)
	sv.value_changed.connect(func(v: float) -> void:
		save.vozes = v
		salvar()
		falar_id("harry", "especial"))
	estilizar_slider(sv)
	conteudo_ui.add_child(sv)
	var ajuda := rotulo("CONTROLES: ◀▶ mover (2 toques = dash) • ⬆ pulo • 👊 ataque (segurar = sopro) • 💥 pesado • Z especial (segurar = rajada, ⬆+Z = especial 2) • Z⚡ ultimate • 🛡 defesa • 🔋 carregar mana", 17, Color(0.9, 0.9, 1), Vector2(386, 492), null, 508)
	ajuda.size = Vector2(508, 62)
	botao("⬅ Voltar", Rect2(520, 566, 240, 64), func() -> void: mostrar_menu())

func mostrar_historia() -> void:
	limpar()
	tela = "historia"
	fundo_tela("patio", 0.3)
	sprite_ui("harry", Vector2(30, 330), 350)
	sprite_ui("voldemort", Vector2(985, 330), 350, true)
	titulo_tela("📖 MODO HISTÓRIA", Rect2(340, 14, 600, 66), 42)
	for i in Dados.HISTORIA.size():
		var cap: Array = Dados.HISTORIA[i]
		var liberado := i <= int(save.historia)
		var cor := Color(0.16, 0.12, 0.38, 0.96) if liberado else Color(0.12, 0.12, 0.18, 0.92)
		var texto: String = cap[0] if liberado else "🔒 " + cap[0]
		botao(texto, Rect2(315, 96 + i * 84, 650, 70), func() -> void:
			if liberado:
				iniciar_capitulo(i), cor, 26)
		retrato_emoldurado(cap[2], Vector2(255, 98 + i * 84), 64)
	botao("⬅ Voltar", Rect2(40, 620, 200, 62), func() -> void: mostrar_menu())

func iniciar_capitulo(i: int) -> void:
	var cap: Array = Dados.HISTORIA[i]
	cfg_luta = {"modo": "historia", "cenario": cap[1], "time": ["harry"], "inimigos": [cap[2]],
		"dificuldade": mini(3, i), "capitulo": i, "vitorias_seq": 0, "rodada": 0}
	mostrar_cutscene(cap[3], func() -> void: iniciar_luta())

func mostrar_cutscene(falas: Array, ao_fim: Callable, indice := 0) -> void:
	limpar()
	tela = "cutscene"
	fundo_tela(cfg_luta.get("cenario", "patio"), 0.08)
	if indice >= falas.size():
		ao_fim.call()
		return
	var fala: Array = falas[indice]
	var quem: String = fala[0]
	var lado_esq := indice % 2 == 0
	var px := 80.0 if lado_esq else 840.0
	var retr := retrato_emoldurado(quem, Vector2(px, 120), 360, Dados.LUTADORES[quem][7].lightened(0.25))
	retr.pivot_offset = Vector2(180, 180)
	retr.scale = Vector2.ONE * 0.7
	retr.modulate.a = 0.0
	var tw := retr.create_tween().set_parallel()
	tw.tween_property(retr, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(retr, "modulate:a", 1.0, 0.25)
	painel(Rect2(90, 515, 1100, 175))
	rotulo(Dados.LUTADORES[quem][0], 30, Color(1, 0.85, 0.4), Vector2(130, 530))
	rotulo(fala[1], 30, Color.WHITE, Vector2(130, 575), null, 1020)
	botao("Continuar ▶", Rect2(980, 618, 190, 55), func() -> void:
		mostrar_cutscene(falas, ao_fim, indice + 1), Color(0.62, 0.4, 0.1, 0.97), 22)
	botao("Pular ⏩", Rect2(90, 36, 170, 52), func() -> void: ao_fim.call(), Color(0.2, 0.16, 0.44, 0.92), 20)

# ---------- luta: criação e cenário ----------
func criar_lutador(id: String, lado: int, x: float) -> Lutador:
	var d: Array = Dados.LUTADORES[id]
	var l := Lutador.new()
	l.id = id
	l.nome = d[0]
	l.maxhp = float(d[1]); l.hp = l.maxhp
	l.vel = float(d[2]) * 1.12; l.poder = float(d[3]); l.magia = float(d[4])  # arena mais larga
	l.escala = float(d[5]); l.cor = d[7]
	l.lado = lado
	l.eh_jogador = lado == 0
	l.dir = 1 if lado == 0 else -1
	l.position = Vector2(x, CHAO)
	l.entrada_tipo = tipo_entrada(id)
	l.sombra = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * 58, sin(a) * 11))
	l.sombra.polygon = pts
	l.sombra.color = Color(0, 0, 0, 0.38)
	l.sombra.position.y = 5
	l.sombra.scale = Vector2.ONE * l.escala
	l.add_child(l.sombra)
	l.sprite = Sprite2D.new()
	l.sprite.texture = tex("res://assets/sprites/" + id + ".png")
	l.sprite.region_enabled = true
	l.folha_nova = l.sprite.texture.get_width() >= 3000
	l.frame_w = l.sprite.texture.get_width() / (19.0 if l.folha_nova else 8.0)
	l.frame_h = float(l.sprite.texture.get_height())
	l.escala_sprite = ALTURA_LUTADOR / l.frame_h * l.escala
	l.sprite.scale = Vector2.ONE * l.escala_sprite
	l.base_sprite_y = -l.frame_h * 0.5 * l.escala_sprite + 6.0 * l.escala
	l.sprite.position.y = l.base_sprite_y
	l.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.add_child(l.sprite)
	# vassoura (só aparece na entrada voando)
	l.vassoura = Polygon2D.new()
	l.vassoura.polygon = PackedVector2Array([Vector2(-95, 6), Vector2(70, -4), Vector2(78, 2),
		Vector2(-70, 12), Vector2(-118, 26), Vector2(-128, 2), Vector2(-112, -12)])
	l.vassoura.color = Color(0.45, 0.3, 0.16)
	l.vassoura.scale = Vector2.ONE * 0.8
	l.vassoura.position.y = -42.0 * l.escala
	l.vassoura.visible = false
	l.add_child(l.vassoura)
	l.escudo = Polygon2D.new()
	var epts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		epts.append(Vector2(cos(a) * 66, sin(a) * 102))
	l.escudo.polygon = epts
	l.escudo.color = Color(0.5, 0.85, 1.0, 0.26)
	l.escudo.position.y = -108.0 * l.escala
	l.escudo.visible = false
	l.add_child(l.escudo)
	l.anel_aura = Polygon2D.new()
	var apts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		apts.append(Vector2(cos(a) * 68, sin(a) * 16))
	l.anel_aura.polygon = apts
	l.anel_aura.color = Color(l.cor.r, l.cor.g, l.cor.b, 0.4)
	l.anel_aura.position.y = 2
	l.anel_aura.visible = false
	l.add_child(l.anel_aura)
	l.aura = CPUParticles2D.new()
	l.aura.amount = 150
	l.aura.lifetime = 0.52
	l.aura.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	l.aura.emission_sphere_radius = 44.0 * l.escala
	l.aura.direction = Vector2(0, -1)
	l.aura.spread = 17.0
	l.aura.gravity = Vector2(0, -420)  # chamas acelerando p/ cima
	l.aura.initial_velocity_min = 170.0
	l.aura.initial_velocity_max = 330.0
	l.aura.damping_min = 60.0
	l.aura.damping_max = 140.0
	l.aura.scale_amount_min = 3.2
	l.aura.scale_amount_max = 7.0
	var curva_aura := Curve.new()
	curva_aura.add_point(Vector2(0, 1))
	curva_aura.add_point(Vector2(0.55, 0.75))
	curva_aura.add_point(Vector2(1, 0.08))
	l.aura.scale_amount_curve = curva_aura
	var grad_aura := Gradient.new()
	grad_aura.set_color(0, Color(1, 1, 1, 0.95))
	grad_aura.set_color(1, Color(l.cor.r, l.cor.g, l.cor.b, 0.0))
	grad_aura.add_point(0.35, Color(l.cor.lightened(0.45).r, l.cor.lightened(0.45).g,
		l.cor.lightened(0.45).b, 0.85))
	l.aura.color_ramp = grad_aura
	l.aura.color = l.cor
	l.aura.position.y = -104.0 * l.escala
	l.aura.emitting = false
	l.add_child(l.aura)
	l.circulo = Node2D.new()
	l.circulo.position.y = 4
	l.circulo.visible = false
	for raio_c in [68.0, 50.0]:
		var anel_c := Line2D.new()
		var cpts := PackedVector2Array()
		for i in 33:
			var a2 := TAU * i / 32.0
			cpts.append(Vector2(cos(a2) * raio_c, sin(a2) * raio_c * 0.3))
		anel_c.points = cpts
		anel_c.width = 5.0
		anel_c.default_color = Color(l.cor.r, l.cor.g, l.cor.b, 0.95)
		l.circulo.add_child(anel_c)
	for i in 8:
		var runa := Label.new()
		runa.text = "✦"
		runa.add_theme_font_size_override("font_size", 21)
		runa.add_theme_color_override("font_color", l.cor.lightened(0.4))
		var a3 := TAU * i / 8.0
		runa.position = Vector2(cos(a3) * 59.0 - 8, sin(a3) * 18.0 - 13)
		l.circulo.add_child(runa)
	l.circulo.scale = Vector2.ONE * l.escala
	l.add_child(l.circulo)
	l.estrelas = Label.new()
	l.estrelas.text = "★  ★  ★"
	l.estrelas.add_theme_font_size_override("font_size", 27)
	l.estrelas.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	l.estrelas.position = Vector2(-42, -68)
	l.estrelas.pivot_offset = Vector2(42, 16)
	l.estrelas.visible = false
	l.add_child(l.estrelas)
	l.set_pose(0)
	mundo.add_child(l)
	return l

func camada_cenario(caminho: String, z: int, folga: float) -> Sprite2D:
	var t := tex_se_existir(caminho)
	if t == null:
		return null
	var s := Sprite2D.new()
	s.texture = t
	s.position = Vector2(W / 2, H / 2)
	# cobre a largura REAL (expandida) sem bordas pretas; folga p/ parallax
	var esc: float = maxf(largura_tela / float(t.get_width()),
		altura_tela / float(t.get_height())) * folga
	s.scale = Vector2.ONE * esc
	s.set_meta("folga", folga)
	s.z_index = z
	mundo.add_child(s)
	return s

func particulas_ambiente(cenario: String) -> void:
	var cfg := {
		"salao": [Color(1, 0.72, 0.35, 0.85), Vector2(0, -1), 16.0, 42],      # velas flutuantes
		"floresta": [Color(0.75, 1, 0.45, 0.9), Vector2(1, 0.15), 26.0, 46], # vaga-lumes
		"patio": [Color(0.55, 0.85, 0.4, 0.85), Vector2(0.4, 1), 42.0, 40],  # folhas
		"quadribol": [Color(0.9, 0.95, 1, 0.7), Vector2(1, 0.25), 70.0, 34], # vento
		"hogsmeade": [Color(1, 1, 1, 0.95), Vector2(0.25, 1), 55.0, 70],     # neve
		"camara": [Color(0.5, 1, 0.65, 0.8), Vector2(0, -1), 20.0, 40],      # poeira mágica
		"ministerio": [Color(1, 0.85, 0.45, 0.85), Vector2(0, -1), 18.0, 40], # poeira dourada
		"lago": [Color(0.6, 0.8, 1, 0.9), Vector2(0.3, -1), 22.0, 48],       # poeira mágica azul
	}
	var c: Array = cfg.get(cenario, cfg["lago"])
	var p := CPUParticles2D.new()
	p.amount = int(c[3])
	p.lifetime = 4.5
	p.preprocess = 4.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(largura_tela / 2, H / 2)
	p.position = Vector2(W / 2, H / 2)
	p.direction = c[1]
	p.spread = 38.0
	p.initial_velocity_min = float(c[2]) * 0.5
	p.initial_velocity_max = float(c[2])
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 2.2
	p.scale_amount_max = 4.6
	p.color = c[0]
	p.z_index = -8
	mundo.add_child(p)
	# segunda camada: partículas maiores e mais lentas (profundidade)
	var p2 := CPUParticles2D.new()
	p2.amount = maxi(8, int(c[3]) / 2)
	p2.lifetime = 6.5
	p2.preprocess = 6.5
	p2.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p2.emission_rect_extents = Vector2(largura_tela / 2, H / 2)
	p2.position = Vector2(W / 2, H / 2)
	p2.direction = c[1]
	p2.spread = 30.0
	p2.initial_velocity_min = float(c[2]) * 0.22
	p2.initial_velocity_max = float(c[2]) * 0.45
	p2.gravity = Vector2.ZERO
	p2.scale_amount_min = 4.5
	p2.scale_amount_max = 8.5
	p2.color = Color(c[0].r, c[0].g, c[0].b, c[0].a * 0.4)
	p2.z_index = -7
	mundo.add_child(p2)

func iniciar_luta() -> void:
	limpar()
	tela = "luta"
	tocar_musica("musica_batalha")
	var base := "res://assets/stages/" + String(cfg_luta.cenario)
	fundo = camada_cenario(base + ".png", -30, 1.1)
	fundo_mid = camada_cenario(base + "_mid.png", -20, 1.14)
	fundo_fg = camada_cenario(base + "_fg.png", 30, 1.18)
	particulas_ambiente(String(cfg_luta.cenario))
	bancos = [cfg_luta.time.slice(1), cfg_luta.inimigos.slice(1)]
	lutadores = [criar_lutador(cfg_luta.time[0], 0, entrada_x(0)), criar_lutador(cfg_luta.inimigos[0], 1, entrada_x(1))]
	tempo_luta = 99.0
	combo = [0, 0]
	combo_mostrado = [0, 0]
	hp_atrasado = [1.0, 1.0]
	assist_t = [5.0, 7.0]
	ko_por_tempo = false
	criar_hud()
	if cfg_luta.modo == "treino":
		# treino pula VS e entrada longa
		estado_luta = "prontos"
		entrada_t = 0.3
		entrada_fase = 2
		anunciar("🎯 TREINO — LUTEM!", Color(1, 0.85, 0.4), true)
		tocar("grito", 0.7)
	else:
		mostrar_vs()
	atualizar_hud()

# ---------- tela VS + entrada ----------
func mostrar_vs() -> void:
	estado_luta = "vs"
	vs_t = 1.7
	vs_camada = Control.new()
	vs_camada.set_anchors_preset(Control.PRESET_FULL_RECT)
	conteudo_ui.add_child(vs_camada)
	var bg := TextureRect.new()
	bg.texture = tex("res://assets/stages/" + String(cfg_luta.cenario) + ".png")
	bg.position = Vector2(-desloc_x, 0)
	bg.size = Vector2(largura_tela, altura_tela)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.45, 0.42, 0.6)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vs_camada.add_child(bg)
	# faixas diagonais dos lados
	for lado in 2:
		var faixa := Polygon2D.new()
		if lado == 0:
			faixa.polygon = PackedVector2Array([Vector2(0, 90), Vector2(660, 90), Vector2(520, 640), Vector2(0, 640)])
			faixa.color = Color(0.45, 0.1, 0.14, 0.88)
		else:
			faixa.polygon = PackedVector2Array([Vector2(620, 90), Vector2(W, 90), Vector2(W, 640), Vector2(760, 640)])
			faixa.color = Color(0.1, 0.28, 0.16, 0.88)
		vs_camada.add_child(faixa)
	var ids := [String(cfg_luta.time[0]), String(cfg_luta.inimigos[0])]
	for lado in 2:
		var destino_x := 95.0 if lado == 0 else 795.0
		var retr := retrato_emoldurado(ids[lado], Vector2(-420.0 if lado == 0 else W + 40.0, 130), 390,
			Dados.LUTADORES[ids[lado]][7].lightened(0.3), vs_camada)
		retr.create_tween().tween_property(retr, "position:x", destino_x, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var nome := rotulo(Dados.LUTADORES[ids[lado]][0], 42, Color.WHITE,
			Vector2(-420.0 if lado == 0 else W + 40.0, 535), vs_camada, 390)
		nome.create_tween().tween_property(nome, "position:x", destino_x, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# miniaturas do time
		var time_ids: Array = cfg_luta.time if lado == 0 else cfg_luta.inimigos
		for i in time_ids.size():
			retrato_emoldurado(time_ids[i], Vector2((110.0 if lado == 0 else 1090.0) + (i * 72.0 if lado == 0 else -i * 72.0), 28), 62, Color(0.95, 0.78, 0.38), vs_camada)
	var vs := rotulo("⚡VS⚡", 118, Color(1, 0.85, 0.35), Vector2(490, 270), vs_camada, 300)
	vs.size = Vector2(300, 150)
	vs.pivot_offset = Vector2(150, 75)
	vs.scale = Vector2.ONE * 0.2
	vs.modulate.a = 0.0
	var tw := vs.create_tween().set_parallel()
	tw.tween_property(vs, "scale", Vector2.ONE, 0.45).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(vs, "modulate:a", 1.0, 0.25).set_delay(0.3)
	rotulo("🏟 %s" % Dados.CENARIOS[cfg_luta.cenario], 30, Color(0.96, 0.94, 1), Vector2(340, 652), vs_camada, 600)
	rotulo("toque para pular", 20, Color(0.9, 0.9, 1, 0.85), Vector2(1040, 678), vs_camada, 220)
	tocar("grito")
	tocar("ultimate", 0.5)
	var pular := Button.new()
	pular.set_anchors_preset(Control.PRESET_FULL_RECT)
	pular.modulate.a = 0.0
	pular.pressed.connect(func() -> void: fim_vs())
	vs_camada.add_child(pular)

func fim_vs() -> void:
	if estado_luta != "vs":
		return
	if vs_camada and is_instance_valid(vs_camada):
		vs_camada.queue_free()
	vs_camada = null
	comecar_entrada()

func comecar_entrada() -> void:
	estado_luta = "entrada"
	entrada_t = 0.0
	entrada_fase = 0
	for lado in 2:
		preparar_entrada(lutadores[lado], lado * 0.4, 1.15)

func preparar_entrada(l: Lutador, atraso: float, dur: float) -> void:
	l.entrada_para = Vector2(entrada_x(l.lado), CHAO)
	l.entrada_atraso = atraso
	l.entrada_dur = dur
	l.entrada_p = 0.0
	l.entrada_frase_feita = false
	l.invuln_t = atraso + dur + 0.4
	match l.entrada_tipo:
		"vassoura":
			l.entrada_de = Vector2(arena_min() - 150.0 if l.lado == 0 else arena_max() + 150.0, 150.0)
			l.vassoura.visible = true
		"fenix":
			l.entrada_de = Vector2(l.entrada_para.x, -220.0)
		"fumaca_negra":
			l.entrada_de = Vector2(arena_min() - 170.0 if l.lado == 0 else arena_max() + 170.0, 300.0)
		"salto":
			l.entrada_de = Vector2(l.entrada_para.x + (240.0 if l.lado == 0 else -240.0), -260.0)
		_:
			l.entrada_de = l.entrada_para
	l.position = l.entrada_de
	l.set_pose(18)
	l.sprite.modulate.a = 0.0 if l.entrada_tipo == "aparatar" else 1.0

func atualizar_entrada(delta: float) -> void:
	entrada_t += delta
	var todos := true
	for l in lutadores:
		if l.entrada_frase_feita:
			continue
		var p := clampf((entrada_t - l.entrada_atraso) / l.entrada_dur, 0.0, 1.0)
		l.entrada_p = p
		if p < 1.0:
			todos = false
		if entrada_t < l.entrada_atraso:
			continue
		var suave: float = 1.0 - pow(1.0 - p, 2.0)
		match l.entrada_tipo:
			"aparatar":
				l.position = l.entrada_para
				l.sprite.modulate.a = clampf(p * 1.6, 0.0, 1.0)
				l.sprite.rotation = (1.0 - suave) * TAU * (1.0 if l.lado == 0 else -1.0)
				var esc: float = l.escala_sprite * (0.25 + 0.75 * suave)
				l.sprite.scale = Vector2(esc * (0.35 + 0.65 * absf(sin(p * PI * 2.2))), esc)
				if rng.randf() < delta * 26.0:
					particulas(l.position + Vector2(rng.randf_range(-42, 42), rng.randf_range(-185, -16)),
						Color(0.85, 0.85, 0.95, 0.9), 3, 90)
			"vassoura":
				l.position.x = lerpf(l.entrada_de.x, l.entrada_para.x, suave)
				l.position.y = lerpf(l.entrada_de.y, CHAO, suave * suave) - sin(p * PI) * 90.0
				l.sprite.rotation = (1.0 - p) * 0.35 * l.dir
				l.vassoura.rotation = -0.12 * l.dir
				if rng.randf() < delta * 30.0:
					particulas(l.position + Vector2(-l.dir * 70, -60), Color(0.9, 0.95, 1, 0.8), 2, 130)
			"fenix":
				l.position.x = l.entrada_para.x + sin(p * PI * 3.0) * 60.0 * (1.0 - p)
				l.position.y = lerpf(l.entrada_de.y, CHAO, suave)
				l.sprite.modulate = Color(1.25, 0.95, 0.7)
				if rng.randf() < delta * 55.0:
					particulas(l.position + Vector2(rng.randf_range(-48, 48), rng.randf_range(-195, -32)),
						Color(1, 0.55, 0.18), 4, 170)
			"fumaca_negra":
				l.position.x = lerpf(l.entrada_de.x, l.entrada_para.x, suave)
				l.position.y = lerpf(l.entrada_de.y, CHAO, suave) + sin(p * PI * 4.0) * 42.0 * (1.0 - p)
				l.sprite.modulate = Color(0.35, 0.32, 0.45, 0.45 + 0.55 * p)
				if rng.randf() < delta * 48.0:
					particulas(l.position + Vector2(rng.randf_range(-44, 44), rng.randf_range(-195, -24)),
						Color(0.12, 0.1, 0.18), 4, 120)
			"salto":
				l.position.x = lerpf(l.entrada_de.x, l.entrada_para.x, suave)
				l.position.y = lerpf(l.entrada_de.y, CHAO, p * p)
		ajustar_sombra(l)
		if p >= 1.0 and not l.entrada_frase_feita:
			l.entrada_frase_feita = true
			l.position = l.entrada_para
			l.sprite.rotation = 0.0
			l.sprite.scale = Vector2.ONE * l.escala_sprite
			l.sprite.modulate = Color.WHITE
			l.vassoura.visible = false
			l.set_pose(18)
			l.pose_t = 0.85
			poeira_chao(l.position, 16)
			shake = maxf(shake, 3.5 if l.entrada_tipo == "salto" else 1.6)
			tocar("dash" if l.entrada_tipo in ["vassoura", "fumaca_negra"] else "feitico", 0.65)
			falar(l, "entrada", frase(l.id, 0))
	if estado_luta == "entrada" and todos and entrada_fase == 0 and entrada_t > 1.8:
		entrada_fase = 1
		estado_luta = "prontos"
		entrada_t = 0.0
		anunciar("PRONTOS...", Color(1, 0.92, 0.6), true)
		tocar("carregar", 0.8)

func ajustar_sombra(l: Lutador) -> void:
	if not l.sombra:
		return
	var altura := clampf(CHAO - l.position.y, 0.0, 520.0)
	l.sombra.position.y = CHAO - l.position.y + 5.0
	var f := clampf(1.0 - altura / 700.0, 0.35, 1.0)
	l.sombra.scale = Vector2.ONE * l.escala * f
	l.sombra.color.a = 0.38 * f

func balao(l: Lutador, texto: String) -> void:
	var b := Label.new()
	b.text = texto
	b.add_theme_font_size_override("font_size", 23)
	b.add_theme_color_override("font_color", Color(0.12, 0.08, 0.2))
	var estilo := estilo_caixa(Color(1, 0.98, 0.92, 0.96), 16, Color(0.15, 0.1, 0.25), 3)
	estilo.content_margin_left = 14
	estilo.content_margin_right = 14
	estilo.content_margin_top = 9
	estilo.content_margin_bottom = 9
	b.add_theme_stylebox_override("normal", estilo)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size = Vector2(300, 86)
	b.position = Vector2(clampf(l.position.x - 150.0, arena_min() - 48.0, arena_max() - 252.0),
		maxf(120.0, l.position.y - 300.0 * l.escala))
	b.z_index = 40
	mundo.add_child(b)
	b.scale = Vector2.ONE * 0.5
	b.pivot_offset = Vector2(150, 86)
	b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	baloes.append({"no": b, "vida": 1.9})

func anunciar(texto: String, cor := Color(1, 0.85, 0.4), grande := false) -> void:
	if not anuncio or not is_instance_valid(anuncio):
		return
	anuncio.text = texto
	anuncio.add_theme_color_override("font_color", cor)
	anuncio.add_theme_font_size_override("font_size", 84 if grande else 52)
	anuncio.modulate.a = 1.0
	anuncio.pivot_offset = anuncio.size / 2.0
	anuncio.scale = Vector2.ONE * (0.35 if grande else 0.7)
	var tw := anuncio.create_tween()
	tw.tween_property(anuncio, "scale", Vector2.ONE * 1.12, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(anuncio, "scale", Vector2.ONE, 0.14)

# ---------- HUD ----------
func criar_hud() -> void:
	# HUD na raiz (tela real): barras esticam e retratos ficam nos cantos reais
	hud.hp0 = BarraChanfrada.new()
	hud.hp0.size = Vector2(478, 27)
	hud.hp0.cor = Color(0.35, 0.92, 0.42)
	raiz_ui.add_child(hud.hp0)
	hud.hp1 = BarraChanfrada.new()
	hud.hp1.size = Vector2(478, 27)
	hud.hp1.cor = Color(0.35, 0.92, 0.42)
	hud.hp1.invertida = true
	raiz_ui.add_child(hud.hp1)
	hud.mp0 = BarraChanfrada.new()
	hud.mp0.size = Vector2(330, 16)
	hud.mp0.cor = Color(0.12, 0.48, 1.0)
	hud.mp0.segmentada = true
	raiz_ui.add_child(hud.mp0)
	hud.mp1 = BarraChanfrada.new()
	hud.mp1.size = Vector2(330, 16)
	hud.mp1.cor = Color(0.78, 0.48, 1.0)
	hud.mp1.segmentada = true
	hud.mp1.invertida = true
	raiz_ui.add_child(hud.mp1)
	hud.retrato0 = retrato_emoldurado(lutadores[0].id, Vector2(14, 8), 58, Color(0.5, 0.9, 1), raiz_ui)
	hud.retrato1 = retrato_emoldurado(lutadores[1].id, Vector2(largura_tela - 72, 8), 58, Color(1, 0.55, 0.45), raiz_ui)
	hud.nome0 = rotulo(lutadores[0].nome, 18, Color.WHITE, Vector2(88, 58), raiz_ui)
	hud.nome1 = rotulo(lutadores[1].nome, 18, Color.WHITE, Vector2(744, 58), raiz_ui, 448)
	hud.nome1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.timer_fundo = Panel.new()
	hud.timer_fundo.size = Vector2(104, 62)
	hud.timer_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.timer_fundo.add_theme_stylebox_override("panel",
		estilo_caixa(Color(0.35, 0.1, 0.3, 0.96), 18, Color(1, 0.86, 0.42), 3))
	raiz_ui.add_child(hud.timer_fundo)
	hud.timer = rotulo("99", 40, Color(1, 0.92, 0.55), Vector2(590, 10), raiz_ui, 100)
	hud.combo_fundo0 = Panel.new()
	hud.combo_fundo0.size = Vector2(238, 64)
	hud.combo_fundo0.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.combo_fundo0.add_theme_stylebox_override("panel",
		estilo_caixa(Color(0.55, 0.22, 0.06, 0.88), 16, Color(1, 0.8, 0.4, 0.9), 2))
	hud.combo_fundo0.visible = false
	raiz_ui.add_child(hud.combo_fundo0)
	hud.combo_fundo1 = Panel.new()
	hud.combo_fundo1.size = Vector2(238, 64)
	hud.combo_fundo1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.combo_fundo1.add_theme_stylebox_override("panel",
		estilo_caixa(Color(0.5, 0.1, 0.16, 0.88), 16, Color(1, 0.65, 0.5, 0.9), 2))
	hud.combo_fundo1.visible = false
	raiz_ui.add_child(hud.combo_fundo1)
	hud.combo0 = rotulo("", 40, Color(1, 0.78, 0.3), Vector2(36, 150), raiz_ui, 300)
	hud.combo0.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud.combo1 = rotulo("", 40, Color(1, 0.55, 0.45), Vector2(944, 150), raiz_ui, 300)
	hud.combo1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.info = rotulo(info_modo(), 16, Color(0.95, 0.95, 1, 0.75), Vector2(490, 52), raiz_ui, 300)
	anuncio = rotulo("", 64, Color(1, 0.85, 0.4), Vector2(140, 238), raiz_ui, 1000)
	anuncio.size = Vector2(1000, 110)
	hud.banco_nos = []
	hud.pausa_btn = botao("⏸", Rect2(616, 70, 48, 44), func() -> void: alternar_pausa(),
		Color(0.32, 0.34, 0.36, 0.92), 20, raiz_ui)
	criar_controles()
	posicionar_hud()
	atualizar_banco_hud()
	trazer_conteudo_pra_frente()  # overlays (pausa/ult/VS) acima do HUD

## Posiciona o HUD conforme a largura real: em 20:9 as barras de vida
## esticam e retratos/combos/banco vão para os cantos reais da tela.
func posicionar_hud() -> void:
	if not hud.has("hp0"):
		return
	var centro := largura_tela / 2.0
	var hp_w := centro - 84.0 - 72.0
	var mp_w := hp_w * 0.69
	hud.hp0.position = Vector2(84, 12)
	hud.hp0.size = Vector2(hp_w, 27)
	hud.hp1.position = Vector2(centro + 72, 12)
	hud.hp1.size = Vector2(hp_w, 27)
	hud.mp0.position = Vector2(88, 43)
	hud.mp0.size = Vector2(mp_w, 16)
	hud.mp1.position = Vector2(largura_tela - 88 - mp_w, 43)
	hud.mp1.size = Vector2(mp_w, 16)
	hud.retrato0.position = Vector2(14, 8)
	hud.retrato1.position = Vector2(largura_tela - 72, 8)
	hud.nome0.position = Vector2(88, 58)
	hud.nome1.position = Vector2(centro + 76, 58)
	hud.nome1.size = Vector2(hp_w - 4, 30)
	hud.timer.position = Vector2(centro - 50, 10)
	if hud.has("timer_fundo"):
		hud.timer_fundo.position = Vector2(centro - 52, 4)
	if hud.has("combo_fundo0"):
		hud.combo_fundo0.position = Vector2(28, 142)
		hud.combo_fundo1.position = Vector2(largura_tela - 266, 142)
	hud.info.position = Vector2(centro - 150, 118)
	hud.combo0.position = Vector2(28, 150)
	hud.combo0.size = Vector2(238, 56)
	hud.combo1.position = Vector2(largura_tela - 266, 150)
	hud.combo1.size = Vector2(238, 56)
	anuncio.position = Vector2(centro - 500, 238)
	hud.pausa_btn.position = Vector2(centro - 22, 70)
	for barra in [hud.hp0, hud.hp1, hud.mp0, hud.mp1]:
		barra.queue_redraw()

func atualizar_banco_hud() -> void:
	if not hud.has("banco_nos"):
		return
	for n in hud.banco_nos:
		if is_instance_valid(n):
			n.queue_free()
	hud.banco_nos = []
	for lado in 2:
		for i in bancos[lado].size():
			var x: float = 88.0 + i * 48.0 if lado == 0 else largura_tela - 132.0 - i * 48.0
			var r := retrato_emoldurado(bancos[lado][i], Vector2(x, 84), 40,
				Color(0.5, 0.9, 1) if lado == 0 else Color(1, 0.55, 0.45), raiz_ui)
			hud.banco_nos.append(r)
			if lado == 0:
				var tb := Button.new()
				tb.position = Vector2(x, 84)
				tb.size = Vector2(40, 40)
				tb.modulate.a = 0.0
				tb.pressed.connect(func() -> void: trocar(0))
				raiz_ui.add_child(tb)
				hud.banco_nos.append(tb)

func info_modo() -> String:
	match cfg_luta.modo:
		"sobrevivencia": return "♾️ Sobrevivência — vitórias: %d" % int(cfg_luta.vitorias_seq)
		"torneio": return "🏆 Torneio — luta %d de 4" % (int(cfg_luta.rodada) + 1)
		"treino": return "🎯 Treino — ⏸ para sair"
		"historia": return Dados.HISTORIA[int(cfg_luta.capitulo)][0]
		"torneio_mp": return "🌐 Torneio MP × %s" % String(cfg_luta.get("nome_oponente", "IA"))
		"mp_net": return "🌐 Torneio MP — duelo online"
		_: return "%dv%d" % [cfg_luta.time.size(), cfg_luta.inimigos.size()]

func criar_controles() -> void:
	# HUD limpo v3.2: só o essencial. Dash=2 toques na direção, sopro=segurar 👊
	# ou ⬆+👊, rajada=segurar Z, especial 2=⬆+Z, trocar=tocar no banco (topo).
	# centros no espaço de design; posicionar_controles ancora nas bordas reais
	botao_touch("◀", Vector2(64, 642), 40, "esq", Color(0.12, 0.1, 0.3, 0.45))
	botao_touch("▶", Vector2(158, 642), 40, "dir", Color(0.12, 0.1, 0.3, 0.45))
	botao_touch("⬆", Vector2(111, 552), 36, "pulo", Color(0.12, 0.1, 0.3, 0.45))
	botao_touch("👊", Vector2(1206, 634), 52, "atq", Color(0.62, 0.24, 0.14, 0.55))
	botao_touch("💥", Vector2(1206, 522), 40, "pesado", Color(0.55, 0.3, 0.12, 0.5))
	botao_touch("🛡️", Vector2(1108, 652), 38, "defesa", Color(0.16, 0.36, 0.5, 0.5))
	botao_touch("Z", Vector2(1108, 548), 40, "esp", Color(0.38, 0.2, 0.62, 0.55))
	botao_touch("Z⚡", Vector2(1018, 622), 42, "ult", Color(0.66, 0.44, 0.06, 0.55))
	botao_touch("🔋", Vector2(1018, 522), 36, "carregar", Color(0.18, 0.42, 0.3, 0.5))
	posicionar_controles()

func botao_touch(texto: String, centro: Vector2, raio: float, chave: String, cor := Color(0.16, 0.12, 0.4, 0.85)) -> void:
	var b := Button.new()
	var icones := {"esq": "seta_esq", "dir": "seta_dir", "pulo": "seta_cima",
		"atq": "punho", "pesado": "explosao", "defesa": "escudo",
		"carregar": "energia", "ult": "raio"}
	var circulos := {"esq": "cinza", "dir": "cinza", "pulo": "azul",
		"atq": "vermelho", "pesado": "dourado", "defesa": "azul",
		"esp": "roxo", "ult": "dourado", "carregar": "verde"}
	b.text = "Z" if chave in ["esp", "ult"] else ""
	if icones.has(chave):
		var ti := tex_se_existir("res://assets/ui/icone_" + icones[chave] + ".png")
		if ti:
			b.icon = ti
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width",
				int(raio * (0.95 if chave == "ult" else 1.25)))
			b.add_theme_constant_override("h_separation", 2)
	b.position = centro - Vector2(raio, raio)
	b.size = Vector2(raio * 2, raio * 2)
	b.pivot_offset = Vector2(raio, raio)
	var fonte := 34 if raio >= 50 else 27
	if texto.length() > 9:
		fonte -= 4
	b.add_theme_font_size_override("font_size", fonte)
	b.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	b.add_theme_constant_override("shadow_offset_x", 1)
	b.add_theme_constant_override("shadow_offset_y", 1)
	var nome_circ: String = circulos.get(chave, "azul")
	var t_circ := tex_se_existir("res://assets/ui/circulo_" + nome_circ + ".png")
	var t_press := tex_se_existir("res://assets/ui/circulo_" + nome_circ + "_pressionado.png")
	if t_circ:
		var sn := StyleBoxTexture.new()
		sn.texture = t_circ
		sn.modulate_color = Color(1, 1, 1, 0.88)
		b.add_theme_stylebox_override("normal", sn)
		b.add_theme_stylebox_override("hover", sn)
		var sp := StyleBoxTexture.new()
		sp.texture = t_press if t_press else t_circ
		sp.modulate_color = Color(1.3, 1.22, 1.05, 1)
		b.add_theme_stylebox_override("pressed", sp)
	else:
		b.add_theme_stylebox_override("normal", estilo_caixa(cor, int(raio), Color(1, 0.88, 0.55, 0.75), 3))
		b.add_theme_stylebox_override("hover", estilo_caixa(cor, int(raio), Color(1, 0.88, 0.55, 0.75), 3))
		b.add_theme_stylebox_override("pressed", estilo_caixa(cor.lightened(0.45), int(raio), Color(1, 0.95, 0.65), 4))
	b.add_theme_stylebox_override("focus", estilo_caixa(Color(0, 0, 0, 0), int(raio), Color(0, 0, 0, 0), 0))
	b.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.09, 0.95))
	b.add_theme_constant_override("outline_size", 7)
	b.button_down.connect(func() -> void:
		botoes[chave] = true
		b.create_tween().tween_property(b, "scale", Vector2.ONE * 0.9, 0.06))
	b.button_up.connect(func() -> void:
		botoes[chave] = false
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	b.set_meta("centro_base", centro)
	b.set_meta("raio", raio)
	raiz_ui.add_child(b)
	botoes_ui[chave] = b

## Botões da esquerda ficam na borda esquerda real; os da direita, na direita.
func posicionar_controles() -> void:
	for chave in botoes_ui:
		var b: Button = botoes_ui[chave]
		if not is_instance_valid(b):
			continue
		var base: Vector2 = b.get_meta("centro_base")
		var raio: float = b.get_meta("raio")
		var cx := base.x if base.x < W / 2.0 else largura_tela - (W - base.x)
		b.position = Vector2(cx, base.y) - Vector2(raio, raio)

func tecla(codigos: Array) -> bool:
	for c in codigos:
		if Input.is_key_pressed(c):
			return true
	return false

func entrada_jogador() -> Dictionary:
	var dt := get_process_delta_time()
	var esq: bool = botoes.get("esq", false) or tecla([KEY_LEFT, KEY_A])
	var dir: bool = botoes.get("dir", false) or tecla([KEY_RIGHT, KEY_D])
	var pulo: bool = botoes.get("pulo", false) or tecla([KEY_UP, KEY_W, KEY_SPACE])
	var atq: bool = botoes.get("atq", false) or tecla([KEY_J])
	var z: bool = botoes.get("esp", false) or tecla([KEY_I, KEY_B])
	# dash: toque duplo na direção
	var dash := tecla([KEY_L, KEY_C])
	for par in [[esq, -1, "ant_esq"], [dir, 1, "ant_dir"]]:
		if par[0] and not gesto[par[2]]:
			var ult: float = gesto.ultimo_dir.get(par[1], -9.0)
			if tempo_global - ult < 0.32:
				dash = true
			gesto.ultimo_dir[par[1]] = tempo_global
		gesto[par[2]] = par[0]
	# sopro: segurar 👊 ou ⬆+👊
	gesto.atq_t = gesto.atq_t + dt if atq else 0.0
	var sopro := tecla([KEY_F, KEY_G]) or (pulo and atq)
	if atq and gesto.atq_t > 0.42 and not gesto.sopro_feito:
		sopro = true
		gesto.sopro_feito = true
	if not atq:
		gesto.sopro_feito = false
	# Z: toque=especial 1, ⬆+Z=especial 2, segurar=rajada
	gesto.z_t = gesto.z_t + dt if z else 0.0
	return {
		"esq": esq, "dir": dir, "pulo": pulo,
		"atq": atq and not sopro,
		"pesado": botoes.get("pesado", false) or tecla([KEY_K, KEY_X]),
		"dash": dash, "sopro": sopro,
		"rajada": (z and gesto.z_t > 0.38) or tecla([KEY_R, KEY_H]),
		"carregar": botoes.get("carregar", false) or tecla([KEY_U, KEY_V]),
		"esp1": z and not pulo and gesto.z_t <= 0.38,
		"esp2": (z and pulo) or tecla([KEY_O, KEY_N]),
		"ult": botoes.get("ult", false) or tecla([KEY_P, KEY_M]),
		"defesa": botoes.get("defesa", false) or tecla([KEY_S, KEY_DOWN, KEY_SHIFT]),
		"tag": tecla([KEY_T, KEY_TAB]),
	}

func alternar_pausa() -> void:
	if tela != "luta" or estado_luta in ["vs", "fim"]:
		return
	if pausado:
		fechar_pausa()
		return
	pausado = true
	botoes.clear()
	pausa_camada = Control.new()
	pausa_camada.set_anchors_preset(Control.PRESET_FULL_RECT)
	conteudo_ui.add_child(pausa_camada)
	veu_largo(pausa_camada, Color(0.02, 0.02, 0.07, 0.68))
	var p := Panel.new()
	p.position = Vector2(440, 170)
	p.size = Vector2(400, 390)
	p.add_theme_stylebox_override("panel", estilo_caixa(Color(0.09, 0.07, 0.22, 0.98), 22, Color(0.95, 0.78, 0.38), 3))
	pausa_camada.add_child(p)
	rotulo("⏸ PAUSA", 44, Color(1, 0.85, 0.4), Vector2(440, 195), pausa_camada, 400)
	var opcoes := [["▶ Continuar", func() -> void: fechar_pausa()],
		["🔁 Reiniciar luta", func() -> void: iniciar_luta()],
		["🏠 Menu principal", func() -> void: mostrar_menu()]]
	for i in opcoes.size():
		var b := Button.new()
		b.text = opcoes[i][0]
		b.position = Vector2(500, 275 + i * 88)
		b.size = Vector2(280, 70)
		b.add_theme_font_size_override("font_size", 27)
		b.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
		b.add_theme_stylebox_override("normal", estilo_caixa(Color(0.18, 0.14, 0.42, 0.97), 16))
		b.add_theme_stylebox_override("hover", estilo_caixa(Color(0.26, 0.2, 0.56, 0.97), 16))
		b.add_theme_stylebox_override("pressed", estilo_caixa(Color(0.34, 0.26, 0.68, 0.97), 16))
		var acao: Callable = opcoes[i][1]
		b.pressed.connect(func() -> void:
			tocar("clique", 0.7)
			acao.call())
		pausa_camada.add_child(b)

func fechar_pausa() -> void:
	pausado = false
	if pausa_camada and is_instance_valid(pausa_camada):
		pausa_camada.queue_free()
	pausa_camada = null

# ---------- loop principal ----------
func _process(delta: float) -> void:
	tempo_global += delta
	var vp := get_viewport_rect().size
	if absf(maxf(W, vp.x) - largura_tela) > 1.0 or absf(maxf(H, vp.y) - altura_tela) > 1.0:
		atualizar_largura_tela()
	if dev_logo_t >= 0.0 and tempo_global - dev_logo_t > 2.0:
		dev_logo_t = -1.0
		abrir_login_dev()
	if dev_fps:
		fps_rotulo.visible = true
		fps_rotulo.text = "FPS %d" % Engine.get_frames_per_second()
	else:
		fps_rotulo.visible = false
	if tela == "luta" and estado_luta == "luta" and hitstop_t <= 0:
		Engine.time_scale = dev_velocidade
	# sprites idle animados das telas fora da luta
	for i in range(anim_ui.size() - 1, -1, -1):
		var a: Dictionary = anim_ui[i]
		if not is_instance_valid(a.no):
			anim_ui.remove_at(i)
			continue
		a.t += delta
		var pose := int(a.t / 0.48) % 2
		if not a.nova:
			pose = 0
		a.atlas.region = Rect2(pose * a.fw, 0, a.fw, a.fh)
		a.no.position.y = a.base_y + sin(tempo_global * 2.4 + a.fase) * 4.0
	if tela != "luta" or lutadores.size() < 2:
		return
	if pausado:
		return
	var delta_real := delta / maxf(Engine.time_scale, 0.01)
	# hitstop / câmera lenta breve
	if hitstop_t > 0:
		hitstop_t -= delta_real
		if hitstop_t <= 0 and estado_luta != "ko":
			Engine.time_scale = 1.0
	if shake > 0:
		shake = maxf(0, shake - delta_real * 55.0)
		mundo.position = Vector2(desloc_x + rng.randf_range(-shake, shake), rng.randf_range(-shake, shake) * 0.7)
	else:
		mundo.position = Vector2(desloc_x, 0)
	if anuncio and is_instance_valid(anuncio) and anuncio.modulate.a > 0 and estado_luta == "luta":
		anuncio.modulate.a = maxf(0, anuncio.modulate.a - delta * 0.75)
	atualizar_parallax()
	atualizar_fantasmas(delta)
	atualizar_flutuantes(delta)
	atualizar_baloes(delta)
	match estado_luta:
		"vs":
			vs_t -= delta
			if vs_t <= 0:
				fim_vs()
			atualizar_hud(delta)
			return
		"entrada":
			atualizar_entrada(delta)
			atualizar_hud(delta)
			return
		"prontos":
			entrada_t += delta
			for l in lutadores:
				animar_idle(l, delta)
			if entrada_t >= 0.75 and entrada_fase == 1:
				entrada_fase = 2
				entrada_t = 0.0
				anunciar("⚔️ LUTEM! ⚔️", Color(1, 0.85, 0.4), true)
				tocar("grito")
				shake = maxf(shake, 4.0)
			elif entrada_fase == 2 and entrada_t >= 0.45:
				estado_luta = "luta"
				for l in lutadores:
					l.invuln_t = 0.0
			atualizar_hud(delta)
			return
		"entrada_rapida":
			atualizar_entrada(delta)
			for l in lutadores:
				if l.lado != entrada_rapida_lado and l.vivo:
					animar_idle(l, delta)
			if estado_luta == "entrada_rapida" and entrada_t > 1.35:
				estado_luta = "luta"
				for l in lutadores:
					l.invuln_t = 0.0
				anunciar("⚔️ LUTEM! ⚔️", Color(1, 0.85, 0.4), true)
				tocar("grito", 0.8)
			atualizar_hud(delta)
			return
		"ult":
			ult_t -= delta_real
			if ult_t <= 0:
				executar_ultimate()
			atualizar_hud(delta)
			return
		"ko", "celebracao":
			ko_t -= delta_real
			atualizar_ko(delta, delta_real)
			atualizar_projeteis(delta)
			atualizar_hud(delta)
			if ko_t <= 0:
				if estado_luta == "celebracao" or ko_por_tempo:
					Engine.time_scale = 1.0
					fim_da_luta(ko_vencedor)
				else:
					apos_ko()
			return
	if estado_luta != "luta":
		return
	tempo_luta -= delta
	if tempo_luta <= 0:
		tempo_luta = 0
		fim_por_tempo()
		return
	tag_cd = maxf(0, tag_cd - delta)
	if cfg_luta.modo == "mp_net":
		if mp.host:
			var lado_local := 0 if int(cfg_luta.get("peer_a", 1)) == 1 else 1
			controlar(lutadores[lado_local], lutadores[1 - lado_local], entrada_jogador(), delta)
			controlar(lutadores[1 - lado_local], lutadores[lado_local], mp.input_remoto, delta)
			mp.snap_t -= delta
			if mp.snap_t <= 0:
				mp.snap_t = 0.05
				var projs: Array = []
				for pr in projeteis:
					projs.append([pr.no.position.x, pr.no.position.y, pr.raio, pr.cor.to_html()])
				mp_snapshot.rpc([
					lutadores[0].position.x, lutadores[0].position.y, lutadores[0].hp, lutadores[0].mana, lutadores[0].pose, lutadores[0].dir,
					lutadores[1].position.x, lutadores[1].position.y, lutadores[1].hp, lutadores[1].mana, lutadores[1].pose, lutadores[1].dir,
					tempo_luta, projs])
		else:
			mp_input.rpc_id(1, entrada_jogador())
			var snap: Array = mp.get("snap", [])
			if snap.size() >= 14:
				for i in 2:
					var l: Lutador = lutadores[i]
					var bx := i * 6
					l.position = l.position.lerp(Vector2(float(snap[bx]), float(snap[bx + 1])), 0.55)
					l.hp = float(snap[bx + 2])
					l.mana = float(snap[bx + 3])
					l.dir = int(snap[bx + 5])
					l.set_pose(int(snap[bx + 4]))
					l.sprite.flip_h = l.dir < 0
					ajustar_sombra(l)
				tempo_luta = float(snap[12])
				var projs2: Array = snap[13]
				while mp.proj_nos.size() < projs2.size():
					var circulo_p := Polygon2D.new()
					var cpts := PackedVector2Array()
					for k in 14:
						var ang := TAU * k / 14.0
						cpts.append(Vector2(cos(ang), sin(ang)) * 16.0)
					circulo_p.polygon = cpts
					circulo_p.z_index = 12
					mundo.add_child(circulo_p)
					mp.proj_nos.append(circulo_p)
				for i in mp.proj_nos.size():
					var no_p: Polygon2D = mp.proj_nos[i]
					if i < projs2.size():
						no_p.visible = true
						no_p.position = Vector2(float(projs2[i][0]), float(projs2[i][1]))
						no_p.scale = Vector2.ONE * float(projs2[i][2]) / 16.0
						no_p.color = Color.html(String(projs2[i][3]))
					else:
						no_p.visible = false
			atualizar_hud(delta)
			return
	else:
		controlar(lutadores[0], lutadores[1], entrada_jogador(), delta)
		controlar_ia(lutadores[1], lutadores[0], delta)
	for i in 2:
		assist_t[i] -= delta
		if assist_t[i] <= 0:
			assist_t[i] = rng.randf_range(5.0, 8.0)
			assistencia(i)
		combo_t[i] -= delta
		if combo_t[i] <= 0:
			combo[i] = 0
	atualizar_projeteis(delta)
	atualizar_hud(delta)

func atualizar_parallax() -> void:
	if lutadores.size() < 2:
		return
	var foco: float = (lutadores[0].position.x + lutadores[1].position.x) / 2.0 - W / 2.0
	if fundo and is_instance_valid(fundo):
		fundo.position.x = W / 2 - foco * 0.025
	if fundo_mid and is_instance_valid(fundo_mid):
		fundo_mid.position.x = W / 2 - foco * 0.06
	if fundo_fg and is_instance_valid(fundo_fg):
		fundo_fg.position.x = W / 2 - foco * 0.11

func animar_idle(l: Lutador, delta: float) -> void:
	l.pose_t -= delta
	l.invuln_t = maxf(0.0, l.invuln_t - delta)
	l.idle_t += delta
	if l.pose_t <= 0:
		l.set_pose(0 if int(l.idle_t / 0.48) % 2 == 0 else 1)
	l.sprite.position.y = l.base_sprite_y + sin(tempo_global * 3.0 + l.lado * 1.7) * 3.0
	ajustar_sombra(l)

func atualizar_hud(delta := 0.0) -> void:
	if hud.is_empty() or lutadores.size() < 2:
		return
	for i in 2:
		var frac: float = lutadores[i].hp / lutadores[i].maxhp
		if frac < hp_atrasado[i] - 0.001:
			hp_atraso_t[i] += delta
			if hp_atraso_t[i] > 0.45:
				hp_atrasado[i] = maxf(frac, hp_atrasado[i] - delta * 0.32)
		else:
			hp_atrasado[i] = frac
			hp_atraso_t[i] = 0.0
	var hp0: BarraChanfrada = hud.hp0
	var hp1: BarraChanfrada = hud.hp1
	hp0.frac = lutadores[0].hp / lutadores[0].maxhp
	hp0.frac_atrasada = hp_atrasado[0]
	hp1.frac = lutadores[1].hp / lutadores[1].maxhp
	hp1.frac_atrasada = hp_atrasado[1]
	hp0.queue_redraw()
	hp1.queue_redraw()
	var mp0: BarraChanfrada = hud.mp0
	var mp1: BarraChanfrada = hud.mp1
	mp0.frac = lutadores[0].mana / 100.0
	mp1.frac = lutadores[1].mana / 100.0
	mp0.brilho = (0.5 + 0.5 * sin(tempo_global * 9.0)) if lutadores[0].mana >= 100 else 0.0
	mp1.brilho = (0.5 + 0.5 * sin(tempo_global * 9.0)) if lutadores[1].mana >= 100 else 0.0
	mp0.queue_redraw()
	mp1.queue_redraw()
	hud.timer.text = str(int(ceil(tempo_luta)))
	hud.timer.add_theme_color_override("font_color",
		Color(1, 0.4, 0.35) if tempo_luta <= 10.0 and int(tempo_global * 4.0) % 2 == 0 else Color(1, 0.9, 0.5))
	for i in 2:
		var rot: Label = hud.combo0 if i == 0 else hud.combo1
		var fundo_combo: Panel = hud.combo_fundo0 if i == 0 else hud.combo_fundo1
		fundo_combo.visible = combo[i] >= 3
		if combo[i] >= 3:
			rot.text = "%d HITS!" % combo[i]
			if combo[i] != combo_mostrado[i]:
				combo_mostrado[i] = combo[i]
				rot.pivot_offset = rot.size / 2.0
				rot.scale = Vector2.ONE * 1.55
				rot.create_tween().tween_property(rot, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			rot.text = ""
			combo_mostrado[i] = 0
	# botão de ultimate brilha com mana cheia; trocar apagado sem banco
	if botoes_ui.has("ult") and is_instance_valid(botoes_ui.ult):
		var cheio: bool = lutadores[0].mana >= 100
		botoes_ui.ult.modulate = Color(1.35, 1.2, 0.8) if cheio and int(tempo_global * 6.0) % 2 == 0 else Color.WHITE
	var alfa_controles := 1.0 if estado_luta == "luta" else 0.18
	for chave in botoes_ui:
		if is_instance_valid(botoes_ui[chave]):
			botoes_ui[chave].modulate.a = alfa_controles

# ---------- controle do lutador ----------
func controlar(l: Lutador, alvo: Lutador, ent: Dictionary, delta: float) -> void:
	if not l.vivo:
		return
	l.atk_cd = maxf(0, l.atk_cd - delta)
	l.sopro_cd = maxf(0, l.sopro_cd - delta)
	l.hurt_t = maxf(0, l.hurt_t - delta)
	l.invuln_t = maxf(0, l.invuln_t - delta)
	l.pose_t -= delta
	var no_chao := l.position.y >= CHAO - 1
	l.defendendo = bool(ent.get("defesa", false)) and no_chao and l.hurt_t <= 0
	l.escudo.visible = l.defendendo
	if l.defendendo:
		var pulso := 1.0 + sin(tempo_global * 10.0) * 0.04
		l.escudo.scale = Vector2.ONE * pulso * l.escala
	if dev_mana and l.eh_jogador:
		l.mana = 100.0
	l.carregando = bool(ent.get("carregar", false)) and no_chao and not l.defendendo and l.hurt_t <= 0
	# aura de chamas ao carregar; chamas menores quando o ultimate está pronto
	l.aura.emitting = l.carregando or (l.mana >= 100.0 and estado_luta == "luta")
	var qtd_aura := 110 if l.carregando else 44
	if l.aura.amount != qtd_aura:
		l.aura.amount = qtd_aura
	l.anel_aura.visible = l.carregando
	l.circulo.visible = l.carregando
	if l.carregando:
		l.circulo.rotation += delta * 2.6
	if l.carregando:
		l.mana = minf(100, l.mana + delta * 26)
		l.anel_aura.scale = Vector2.ONE * l.escala * (1.0 + sin(tempo_global * 14.0) * 0.16)
		shake = maxf(shake, 1.1)
		if rng.randf() < delta * 9.0:
			poeira_chao(l.position, 2)
		if rng.randf() < delta * 2.0:
			tocar("carga_crescente", 0.3)
	elif not bool(ent.get("rajada", false)):
		l.mana = minf(100, l.mana + delta * 3.2)
	var mov := 0
	if ent.get("esq", false): mov -= 1
	if ent.get("dir", false): mov += 1
	var rajando := bool(ent.get("rajada", false)) and l.mana > 1.0 and l.hurt_t <= 0 and not l.defendendo and not l.carregando
	if l.dash_t > 0:
		l.dash_t -= delta
		l.position.x += l.dash_dir * 1090.0 * delta
		l.fantasma_t -= delta
		if l.fantasma_t <= 0:
			l.fantasma_t = 0.032
			afterimage(l)
	elif mov != 0 and not l.defendendo and not l.carregando and not rajando and l.hurt_t <= 0:
		l.dir = mov
		l.position.x += mov * l.vel * delta
		if no_chao:
			l.andar_t += delta
			l.poeira_t -= delta
			if l.poeira_t <= 0:
				l.poeira_t = 0.24
				poeira_chao(l.position, 2)
	# empurrão físico (knockback / sopro)
	if absf(l.vx) > 1.0:
		l.position.x += l.vx * delta
		l.vx = move_toward(l.vx, 0.0, (1700.0 if no_chao else 500.0) * delta)
	if bool(ent.get("pulo", false)) and not l.get_meta("pulo_segurado", false) and l.hurt_t <= 0 and not l.defendendo:
		if no_chao:
			l.vy = -825
			l.pulos = 1
			poeira_chao(l.position, 6)
			tocar("pulo", 0.6)
		elif l.pulos < 2:
			l.vy = -720
			l.pulos = 2
			particulas(l.position + Vector2(0, -26), Color(0.8, 0.9, 1), 12, 140)
			tocar("pulo", 0.6)
	l.set_meta("pulo_segurado", bool(ent.get("pulo", false)))
	# gravidade + pouso
	if l.position.y < CHAO or l.vy < 0:
		var vy_antes := l.vy
		l.vy += 2060.0 * delta
		l.position.y += l.vy * delta
		if l.position.y >= CHAO:
			l.position.y = CHAO
			l.vy = 0
			l.pulos = 0
			if vy_antes > 520.0:
				poeira_chao(l.position, 12)
				achatamento(l)
	l.position.x = clampf(l.position.x, arena_min(), arena_max())
	if l.position.x <= arena_min() or l.position.x >= arena_max():
		l.vx = 0.0
	# ações (borda de subida)
	acao_borda(l, ent, "atq", func() -> void: atacar(l, alvo, false))
	acao_borda(l, ent, "pesado", func() -> void: atacar(l, alvo, true))
	acao_borda(l, ent, "dash", func() -> void: dash(l, alvo))
	acao_borda(l, ent, "sopro", func() -> void: sopro(l, alvo))
	acao_borda(l, ent, "esp1", func() -> void: especial(l, alvo, 0))
	acao_borda(l, ent, "esp2", func() -> void: especial(l, alvo, 1))
	acao_borda(l, ent, "ult", func() -> void: ultimate(l, alvo))
	if l.eh_jogador:
		acao_borda(l, ent, "tag", func() -> void: trocar(0))
	# rajada contínua (segurar)
	if rajando:
		l.dir = 1 if alvo.position.x >= l.position.x else -1
		l.rajada_t -= delta
		if l.rajada_t <= 0:
			l.rajada_t = 0.1
			l.mana = maxf(0.0, l.mana - 2.4)
			l.set_pose(12 if l.combo_idx % 2 == 0 else 8)
			l.combo_idx += 1
			l.pose_t = 0.12
			lancar_projetil(l, alvo, l.magia * 0.13, 930.0, 9.5, l.cor, "", false, 0.95)
			if rng.randf() < 0.5:
				tocar("feitico", 0.32)
	# pose final por prioridade
	no_chao = l.position.y >= CHAO - 1
	if l.hurt_t > 0:
		l.set_pose(15)
	elif l.pose_t > 0:
		pass  # mantém pose da ação
	elif l.defendendo:
		l.set_pose(14)
	elif l.carregando:
		l.set_pose(12)
	elif l.dash_t > 0:
		l.set_pose(7)
	elif not no_chao:
		l.set_pose(6)
	elif mov != 0:
		l.set_pose(2 + int(l.andar_t / 0.13) % 4)
	else:
		l.idle_t += delta
		l.set_pose(0 if int(l.idle_t / 0.48) % 2 == 0 else 1)
	l.sprite.flip_h = l.dir < 0
	l.sprite.position.y = l.base_sprite_y + (sin(tempo_global * 3.0 + l.lado * 1.7) * 3.0 if no_chao and mov == 0 and l.hurt_t <= 0 else 0.0)
	if l.hurt_t > 0.12:
		l.sprite.modulate = Color(1.5, 0.55, 0.5)
	elif l.invuln_t > 0 and estado_luta == "luta":
		l.sprite.modulate.a = 0.55 + 0.45 * absf(sin(tempo_global * 16.0))
	else:
		l.sprite.modulate = Color.WHITE
	ajustar_sombra(l)

func achatamento(l: Lutador) -> void:
	var base := l.escala_sprite
	l.sprite.scale = Vector2(base * 1.14, base * 0.84)
	var tw := l.sprite.create_tween()
	tw.tween_property(l.sprite, "scale", Vector2.ONE * base, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func afterimage(l: Lutador) -> void:
	var g := Sprite2D.new()
	g.texture = l.sprite.texture
	g.region_enabled = true
	g.region_rect = l.sprite.region_rect
	g.flip_h = l.sprite.flip_h
	g.scale = l.sprite.scale
	g.position = l.position + Vector2(0, l.base_sprite_y)
	g.modulate = Color(l.cor.r, l.cor.g, l.cor.b, 0.5)
	g.z_index = -2
	mundo.add_child(g)
	fantasmas.append({"no": g, "vida": 0.3, "vida_max": 0.3})

func atualizar_fantasmas(delta: float) -> void:
	for i in range(fantasmas.size() - 1, -1, -1):
		var f: Dictionary = fantasmas[i]
		f.vida -= delta
		if not is_instance_valid(f.no) or f.vida <= 0:
			if is_instance_valid(f.no):
				f.no.queue_free()
			fantasmas.remove_at(i)
			continue
		if f.has("vel"):
			f.no.position += f.vel * delta
			if not f.get("sem_gravidade", false):
				f.vel.y += 1250.0 * delta
			if f.has("giro"):
				f.no.rotation += float(f.giro) * delta
		f.no.modulate.a = float(f.get("alfa_max", 0.5)) * clampf(f.vida / f.vida_max, 0.0, 1.0)
		if f.no.has_meta("cresce"):
			var prog: float = 1.0 - clampf(f.vida / f.vida_max, 0.0, 1.0)
			f.no.scale = Vector2.ONE * lerpf(1.0, float(f.no.get_meta("cresce")), prog)
			f.no.modulate.a = float(f.get("alfa_max", 0.9)) * (1.0 - prog)

func acao_borda(l: Lutador, ent: Dictionary, chave: String, fn: Callable) -> void:
	var agora := bool(ent.get(chave, false))
	var antes := bool(l.get_meta("b_" + chave, false))
	l.set_meta("b_" + chave, agora)
	if agora and not antes:
		fn.call()

func dash(l: Lutador, alvo: Lutador) -> void:
	if l.atk_cd > 0 or l.hurt_t > 0:
		return
	l.atk_cd = 0.45
	l.dash_t = 0.22
	l.fantasma_t = 0.0
	# perseguição: dash em direção ao oponente se estiver longe
	l.dash_dir = signi(int(alvo.position.x - l.position.x)) if absf(alvo.position.x - l.position.x) > 205 else l.dir
	if l.dash_dir == 0:
		l.dash_dir = l.dir
	l.dir = l.dash_dir
	l.set_pose(7)
	l.pose_t = 0.24
	linhas_velocidade(l.position, l.dash_dir, l.cor)
	tocar("dash", 0.7)

func atacar(l: Lutador, alvo: Lutador, pesado: bool) -> void:
	if l.atk_cd > 0 or l.defendendo or l.carregando or not l.vivo or l.hurt_t > 0:
		return
	l.atk_cd = 0.62 if pesado else 0.34
	l.dir = 1 if alvo.position.x >= l.position.x else -1
	if pesado:
		l.set_pose(11)
	else:
		l.set_pose(8 + l.combo_idx % 3)
		l.combo_idx += 1
	l.pose_t = 0.24 if pesado else 0.2
	particulas(l.position + Vector2(l.dir * 84, -132), l.cor.lightened(0.35), 7, 210)
	tocar("grito", 0.45)
	var dist := absf(alvo.position.x - l.position.x)
	var alcance := 168.0 if pesado else 148.0
	if dist <= alcance and absf(alvo.position.y - l.position.y) < 150:
		var dano := l.poder * (1.05 if pesado else 0.55) * rng.randf_range(0.9, 1.15)
		aplicar_dano(alvo, dano, l, 300.0 if pesado else 140.0, pesado)
	else:
		particulas(l.position + Vector2(l.dir * 76, -120), l.cor, 6, 160)

func sopro(l: Lutador, alvo: Lutador) -> void:
	if l.sopro_cd > 0 or l.defendendo or l.carregando or not l.vivo or l.hurt_t > 0:
		return
	l.sopro_cd = 1.15
	l.dir = 1 if alvo.position.x >= l.position.x else -1
	l.set_pose(12)
	l.pose_t = 0.3
	tocar("dash", 0.9)
	# cone de vento
	for i in 16:
		var dist := rng.randf_range(42.0, 300.0)
		particulas(l.position + Vector2(l.dir * dist, -112 + rng.randf_range(-56, 56)),
			Color(0.85, 0.95, 1, 0.85), 1, 220)
	var dist_alvo := absf(alvo.position.x - l.position.x)
	if dist_alvo <= 325.0 and absf(alvo.position.y - l.position.y) < 178.0:
		aplicar_dano(alvo, 9.0, l, 560.0)
		anunciar("💨 SOPRO!", Color(0.8, 0.95, 1))

func especial(l: Lutador, alvo: Lutador, idx: int) -> void:
	var custo := 30.0 if idx == 0 else 45.0
	if l.atk_cd > 0 or l.mana < custo or not l.vivo or l.hurt_t > 0:
		return
	l.mana -= custo
	l.atk_cd = 0.55
	l.set_pose(12)
	l.pose_t = 0.32
	l.dir = 1 if alvo.position.x >= l.position.x else -1
	var nome_feitico: String = Dados.LUTADORES[l.id][8 + idx]
	anunciar(nome_feitico + "!", l.cor.lightened(0.35))
	falar(l, "especial")
	tocar("feitico" if idx == 0 else "feitico_pesado")
	anel_choque(l.position + Vector2(l.dir * 74, -120 * l.escala), l.cor, 76.0)
	lancar_projetil(l, alvo, l.magia * (0.85 if idx == 0 else 1.25), 865.0, 16.0, l.cor, nome_feitico)

func ultimate(l: Lutador, alvo: Lutador) -> void:
	if l.mana < 100 or estado_luta != "luta" or not l.vivo:
		return
	l.mana = 0
	l.set_pose(13)
	l.pose_t = 0.6
	estado_luta = "ult"
	ult_t = 1.25
	ult_pendente = {"atacante": l, "alvo": alvo}
	falar(l, "ultimate", Dados.LUTADORES[l.id][10] + "!")
	l.circulo.visible = true
	l.aura.emitting = true
	l.aura.amount = 140
	l.anel_aura.visible = true
	tocar("circulo_magico", 0.8)
	tocar("ultimate")
	shake = 8
	var camada := Control.new()
	camada.name = "ult_camada"
	camada.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	conteudo_ui.add_child(camada)
	var escurece := veu_largo(camada, Color(0.02, 0.01, 0.08, 0.0))
	escurece.create_tween().tween_property(escurece, "color:a", 0.58, 0.25)
	var faixa := ColorRect.new()
	faixa.position = Vector2(0, 248)
	faixa.size = Vector2(W, 224)
	faixa.color = Color(0.05, 0.03, 0.14, 0.9)
	camada.add_child(faixa)
	var retr := retrato(l.id, Vector2(-360.0 if l.lado == 0 else W, 185), 350, camada)
	retr.create_tween().tween_property(retr, "position:x", 110.0 if l.lado == 0 else 820.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rotulo(Dados.LUTADORES[l.id][10] + "!", 60, Color(1, 0.85, 0.35),
		Vector2(490 if l.lado == 0 else 50, 318), camada, 740)
	rotulo(l.nome, 32, Color.WHITE, Vector2(490 if l.lado == 0 else 50, 402), camada, 740)
	particulas(l.position + Vector2(0, -112), l.cor, 34, 300)

func executar_ultimate() -> void:
	var camada := conteudo_ui.get_node_or_null("ult_camada")
	if camada:
		camada.queue_free()
	estado_luta = "luta"
	var l: Lutador = ult_pendente.atacante
	var alvo: Lutador = ult_pendente.alvo
	if not is_instance_valid(l) or not is_instance_valid(alvo):
		return
	shake = 16
	l.circulo.visible = false
	l.aura.emitting = false
	l.anel_aura.visible = false
	tocar("explosao")
	tocar("vfx_feixe", 0.9)
	anel_choque(l.position + Vector2(0, -112), l.cor, 235.0)
	linhas_velocidade(l.position, l.dir, l.cor)
	l.set_pose(13)
	l.pose_t = 0.45
	# feixe grosso + projétil gigante
	var origem := l.position + Vector2(l.dir * 76, -124 * l.escala)
	var destino := alvo.position + Vector2(0, -100 * alvo.escala)
	var dirv := (destino - origem).normalized()
	var perp := Vector2(-dirv.y, dirv.x)
	# 3 camadas: brilho externo largo, corpo colorido, núcleo branco
	for camada_feixe in [[58.0, 78.0, Color(l.cor.r, l.cor.g, l.cor.b, 0.22), 14],
			[32.0, 48.0, Color(l.cor.r, l.cor.g, l.cor.b, 0.6), 15],
			[12.0, 19.0, Color(1, 1, 1, 0.88), 16]]:
		var feixe := Polygon2D.new()
		var larg_o: float = camada_feixe[0]
		var larg_d: float = camada_feixe[1]
		feixe.polygon = PackedVector2Array([origem + perp * larg_o, destino + perp * larg_d,
			destino - perp * larg_d, origem - perp * larg_o])
		feixe.color = camada_feixe[2]
		feixe.z_index = int(camada_feixe[3])
		mundo.add_child(feixe)
		fantasmas.append({"no": feixe, "vida": 0.42, "vida_max": 0.42, "alfa_max": 1.0})
	explosao_pixel(destino, l.cor, 0.85)
	anel_choque(destino, l.cor.lightened(0.3), 170.0)
	lancar_projetil(l, alvo, l.magia * 2.6, 1110.0, 48.0, l.cor.lightened(0.25), Dados.LUTADORES[l.id][10], true)
	particulas(origem, l.cor, 46, 360)

func lancar_projetil(l: Lutador, alvo: Lutador, dano: float, velocidade: float, raio: float, cor: Color, nome_feitico := "", ult := false, vida := 2.2) -> void:
	var no := Node2D.new()
	var centro := l.position + Vector2(l.dir * 74, -120 * l.escala)
	no.position = centro
	no.z_index = 12
	var alvo_pos := alvo.position + Vector2(0, -100 * alvo.escala)
	var dirv := (alvo_pos - centro).normalized()
	if dirv == Vector2.ZERO:
		dirv = Vector2(l.dir, 0)
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		pts.append(Vector2(cos(a), sin(a)) * raio)
	var brilho := Polygon2D.new()
	brilho.polygon = pts
	brilho.scale = Vector2.ONE * 2.1
	brilho.color = Color(cor.r, cor.g, cor.b, 0.3)
	no.add_child(brilho)
	var nucleo := Polygon2D.new()
	nucleo.polygon = pts
	nucleo.color = cor.lightened(0.4)
	no.add_child(nucleo)
	var miolo := Polygon2D.new()
	miolo.polygon = pts
	miolo.scale = Vector2.ONE * 0.45
	miolo.color = Color(1, 1, 1, 0.92)
	no.add_child(miolo)
	var rastro := CPUParticles2D.new()
	rastro.amount = 30 if ult else 20
	rastro.lifetime = 0.42
	rastro.direction = -dirv
	rastro.spread = 22.0
	rastro.initial_velocity_min = 50.0
	rastro.initial_velocity_max = 130.0
	rastro.scale_amount_min = 3.0
	rastro.scale_amount_max = 8.0 if ult else 6.0
	rastro.color = cor
	no.add_child(rastro)
	if nome_feitico.contains("Patrono") or nome_feitico.contains("Patronum"):
		var cervo := rotulo("🦌", 84, Color(0.85, 0.95, 1), Vector2(-42, -52), no)
		cervo.modulate.a = 0.95
	mundo.add_child(no)
	projeteis.append({"no": no, "vel": dirv * velocidade, "dano": dano, "lado": l.lado,
		"raio": raio, "cor": cor, "ult": ult, "vida": vida})

func atualizar_projeteis(delta: float) -> void:
	for i in range(projeteis.size() - 1, -1, -1):
		var p: Dictionary = projeteis[i]
		var no: Node2D = p.no
		if not is_instance_valid(no):
			projeteis.remove_at(i)
			continue
		no.position += p.vel * delta
		no.rotation += delta * 6.0
		p.vida -= delta
		var alvo: Lutador = lutadores[1 - int(p.lado)]
		var acertou: bool = alvo.vivo and no.position.distance_to(alvo.position + Vector2(0, -100 * alvo.escala)) < p.raio + 46.0
		if acertou:
			aplicar_dano(alvo, p.dano, lutadores[int(p.lado)], 380.0 if p.ult else 190.0, bool(p.ult))
			impacto_visual(no.position, p.cor, 82.0 if p.ult else 42.0)
			no.queue_free()
			projeteis.remove_at(i)
		elif p.vida <= 0 or no.position.x < arena_min() - 170 or no.position.x > arena_max() + 170 or no.position.y > CHAO + 36:
			particulas(no.position, p.cor, 9, 170)
			no.queue_free()
			projeteis.remove_at(i)

func aplicar_dano(alvo: Lutador, dano: float, atacante: Lutador, empurrao: float, forte := false) -> void:
	if not alvo.vivo or estado_luta in ["ko", "celebracao", "fim", "vs", "entrada", "ult"]:
		return
	if alvo.invuln_t > 0 and estado_luta == "luta":
		return
	if cfg_luta.modo == "treino" and alvo.lado == 1:
		dano = minf(dano, maxf(0.0, alvo.hp - 1.0))
	if dev_dano and atacante.eh_jogador:
		dano *= 5.0
	if dev_deus and alvo.eh_jogador:
		dano = 0.0
	var defendido := alvo.defendendo
	if defendido:
		dano *= 0.18
		tocar("defesa", 0.85)
		particulas(alvo.position + Vector2(0, -108), Color(0.6, 0.9, 1), 16, 240)
		impacto_visual(alvo.position + Vector2(-atacante.dir * 56, -112), Color(0.6, 0.9, 1), 34.0)
	else:
		if forte:
			falar(alvo, "dor")
			anel_choque(alvo.position + Vector2(0, -112), atacante.cor, 112.0)
		tocar("impacto", 0.9 if forte else 0.75)
		impacto_visual(alvo.position + Vector2(0, -112 * alvo.escala), atacante.cor, 54.0 if forte else 33.0)
	alvo.hp = maxf(0, alvo.hp - dano)
	alvo.hurt_t = 0.3 if not defendido else 0.1
	alvo.set_pose(15)
	alvo.pose_t = 0.28
	alvo.vx = atacante.dir * empurrao * (0.45 if defendido else 1.9)
	if forte and not defendido:
		alvo.vy = minf(alvo.vy, -260.0)
		hitstop(0.09)
	atacante.mana = minf(100, atacante.mana + 5)
	alvo.mana = minf(100, alvo.mana + 4)
	combo[atacante.lado] += 1
	combo_t[atacante.lado] = 1.6
	flutuante(alvo.position + Vector2(-32, -214 * alvo.escala), "-%d" % int(dano),
		Color(0.7, 0.9, 1) if defendido else Color(1, 0.85, 0.35))
	shake = maxf(shake, clampf(dano / 5.0, 3.0, 15.0))
	atualizar_hud()
	if alvo.hp <= 0:
		ko(alvo, atacante)

func hitstop(dur: float) -> void:
	if estado_luta == "ko":
		return
	Engine.time_scale = 0.06
	hitstop_t = dur

func flash_tela(cor: Color, alfa: float) -> void:
	var f := ColorRect.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.color = Color(cor.r, cor.g, cor.b, alfa)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz_ui.add_child(f)
	var tw := f.create_tween()
	tw.tween_property(f, "color:a", 0.0, 0.32)
	tw.tween_callback(f.queue_free)

func impacto_visual(pos: Vector2, cor: Color, raio: float) -> void:
	var estrela := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		var r := raio if i % 2 == 0 else raio * 0.38
		pts.append(Vector2(cos(a), sin(a)) * r)
	estrela.polygon = pts
	estrela.color = Color(1, 0.92, 0.6, 0.95)
	estrela.position = pos
	estrela.rotation = rng.randf() * TAU
	estrela.z_index = 25
	mundo.add_child(estrela)
	estrela.scale = Vector2.ONE * 0.4
	estrela.create_tween().tween_property(estrela, "scale", Vector2.ONE * 1.25, 0.16)
	fantasmas.append({"no": estrela, "vida": 0.2, "vida_max": 0.2, "alfa_max": 0.95})
	particulas(pos, cor.lightened(0.3), 18, 340)
	if raio >= 50.0:  # impacto forte: detritos pixel + fumaça
		explosao_pixel(pos, cor, raio / 82.0)

func flutuante(pos: Vector2, texto: String, cor: Color) -> void:
	var l := rotulo(texto, 36, cor, pos, mundo)
	l.z_index = 35
	flutuantes.append({"no": l, "vida": 0.85})

func atualizar_flutuantes(delta: float) -> void:
	for i in range(flutuantes.size() - 1, -1, -1):
		var f: Dictionary = flutuantes[i]
		if not is_instance_valid(f.no):
			flutuantes.remove_at(i)
			continue
		f.vida -= delta
		f.no.position.y -= 88 * delta
		f.no.modulate.a = clampf(f.vida / 0.85, 0, 1)
		if f.vida <= 0:
			f.no.queue_free()
			flutuantes.remove_at(i)

func atualizar_baloes(delta: float) -> void:
	for i in range(baloes.size() - 1, -1, -1):
		var b: Dictionary = baloes[i]
		if not is_instance_valid(b.no):
			baloes.remove_at(i)
			continue
		b.vida -= delta
		if b.vida < 0.4:
			b.no.modulate.a = clampf(b.vida / 0.4, 0, 1)
		if b.vida <= 0:
			b.no.queue_free()
			baloes.remove_at(i)

func particulas(pos: Vector2, cor: Color, qtd: int, velocidade: float) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = qtd
	p.one_shot = true
	p.explosiveness = 0.92
	p.lifetime = 0.55
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = velocidade * 0.4
	p.initial_velocity_max = velocidade
	p.gravity = Vector2(0, 520)
	p.scale_amount_min = 3.0
	p.scale_amount_max = 7.5
	p.color = cor
	p.z_index = 18
	p.emitting = true
	mundo.add_child(p)
	p.finished.connect(p.queue_free)

func poeira_chao(pos: Vector2, qtd: int) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(pos.x, CHAO - 4)
	p.amount = qtd
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 0.6
	p.direction = Vector2(0, -1)
	p.spread = 75.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 150.0
	p.gravity = Vector2(0, 130)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 9.0
	p.color = Color(0.82, 0.76, 0.66, 0.75)
	p.z_index = 6
	p.emitting = true
	mundo.add_child(p)
	p.finished.connect(p.queue_free)

func assistencia(lado: int) -> void:
	if bancos[lado].is_empty() or estado_luta != "luta":
		return
	var aliado_id: String = bancos[lado][0]
	var dono: Lutador = lutadores[lado]
	var alvo: Lutador = lutadores[1 - lado]
	var fantasma := Sprite2D.new()
	var folha := tex("res://assets/sprites/" + aliado_id + ".png")
	var nova := folha.get_width() >= 3000
	var fw := folha.get_width() / (19.0 if nova else 8.0)
	fantasma.texture = folha
	fantasma.region_enabled = true
	fantasma.region_rect = Rect2((12 if nova else 5) * fw, 0, fw, folha.get_height())
	fantasma.scale = Vector2.ONE * (ALTURA_LUTADOR / folha.get_height()) * 0.92
	fantasma.modulate.a = 0.78
	fantasma.flip_h = lado == 1
	fantasma.position = dono.position + Vector2(-dono.dir * 92, -102)
	fantasma.z_index = -1
	mundo.add_child(fantasma)
	anunciar("Assistência de %s!" % Dados.LUTADORES[aliado_id][0], Color(0.85, 0.95, 1))
	tocar("feitico", 0.7)
	var falso := Lutador.new()
	falso.id = aliado_id
	falso.lado = lado
	falso.dir = dono.dir
	falso.escala = 1.0
	falso.position = fantasma.position + Vector2(0, 102)
	falso.magia = float(Dados.LUTADORES[aliado_id][4])
	lancar_projetil(falso, alvo, falso.magia * 0.6, 825.0, 13.0, Dados.LUTADORES[aliado_id][7])
	falso.free()
	var tw := fantasma.create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(fantasma.queue_free)

func trocar(lado: int) -> void:
	if bancos[lado].is_empty() or tag_cd > 0 or estado_luta != "luta":
		return
	tag_cd = 1.2
	var atual: Lutador = lutadores[lado]
	var proximo_id: String = bancos[lado].pop_front()
	bancos[lado].append(atual.id)
	var novo := criar_lutador(proximo_id, lado, atual.position.x)
	novo.hp = novo.maxhp
	novo.mana = atual.mana
	novo.invuln_t = 0.7
	novo.set_pose(18)
	novo.pose_t = 0.45
	particulas(atual.position + Vector2(0, -104), atual.cor, 30, 300)
	particulas(novo.position + Vector2(0, -104), novo.cor, 30, 300)
	atual.queue_free()
	lutadores[lado] = novo
	hp_atrasado[lado] = 1.0
	anunciar("Vai, %s!" % novo.nome, Color(0.85, 0.95, 1))
	tocar("dash")
	tocar("feitico", 0.6)
	atualizar_nome_retrato_hud(lado)
	atualizar_banco_hud()
	atualizar_hud()

func atualizar_nome_retrato_hud(lado: int) -> void:
	var l: Lutador = lutadores[lado]
	if lado == 0:
		hud.nome0.text = l.nome
		hud.retrato0.get_meta("retrato").texture = tex("res://assets/portraits/" + l.id + ".png")
	else:
		hud.nome1.text = l.nome
		hud.retrato1.get_meta("retrato").texture = tex("res://assets/portraits/" + l.id + ".png")

# ---------- K.O. / vitória / derrota ----------
func ko(perdedor: Lutador, atacante: Lutador) -> void:
	var camada_ult := conteudo_ui.get_node_or_null("ult_camada")
	if camada_ult:
		camada_ult.queue_free()
	perdedor.vivo = false
	perdedor.aura.emitting = false
	perdedor.escudo.visible = false
	perdedor.defendendo = false
	perdedor.set_pose(15)
	perdedor.vx = atacante.dir * 640.0
	perdedor.vy = -640.0
	perdedor.quicou = 0
	estado_luta = "ko"
	ko_t = 3.0
	ko_vencedor = atacante.lado
	ko_por_tempo = false
	Engine.time_scale = 0.32
	hitstop_t = 0.55
	anunciar("💥 K.O.! 💥", Color(1, 0.45, 0.35), true)
	flash_tela(Color.WHITE, 0.75)
	falar(perdedor, "derrota")
	anel_choque(perdedor.position + Vector2(0, -112), Color(1, 0.85, 0.4), 285.0)
	tocar("explosao", 0.9)
	tocar("ko")
	shake = 17
	impacto_visual(perdedor.position + Vector2(0, -112), Color(1, 0.8, 0.4), 86.0)
	explosao_pixel(perdedor.position + Vector2(0, -112), Color(1, 0.8, 0.4), 1.25)
	particulas(perdedor.position + Vector2(0, -112), Color(1, 0.8, 0.4), 52, 420)
	atacante.set_pose(17)
	atacante.pose_t = 2.6

func atualizar_ko(delta: float, delta_real: float) -> void:
	# câmera lenta só no começo; depois volta ao normal p/ a celebração
	if hitstop_t <= 0 and Engine.time_scale < 1.0:
		Engine.time_scale = minf(1.0, Engine.time_scale + delta_real * 1.6)
	var perdedor: Lutador = lutadores[1 - ko_vencedor]
	var vencedor: Lutador = lutadores[ko_vencedor]
	if estado_luta == "ko" and not perdedor.vivo:
		# voo com física + quiques com poeira
		perdedor.vy += 2060.0 * delta
		perdedor.position.x += perdedor.vx * delta
		perdedor.position.y += perdedor.vy * delta
		perdedor.sprite.rotation = clampf(perdedor.vx * 0.0006, -0.5, 0.5) * (1.0 if perdedor.position.y < CHAO else 0.0)
		if perdedor.position.y >= CHAO:
			perdedor.position.y = CHAO
			if absf(perdedor.vy) > 330.0 and perdedor.quicou < 2:
				perdedor.quicou += 1
				perdedor.vy = -absf(perdedor.vy) * 0.42
				perdedor.vx *= 0.55
				poeira_chao(perdedor.position, 18)
				shake = maxf(shake, 5.0)
				tocar("impacto", 0.55)
			else:
				perdedor.vy = 0.0
				perdedor.vx = move_toward(perdedor.vx, 0.0, 900.0 * delta)
				perdedor.sprite.rotation = 0.0
				perdedor.set_pose(16)
				perdedor.estrelas.visible = true
		perdedor.position.x = clampf(perdedor.position.x, arena_min() - 6, arena_max() + 6)
		ajustar_sombra(perdedor)
	if perdedor.estrelas.visible:
		perdedor.estrelas.rotation = sin(tempo_global * 5.0) * 0.22
		perdedor.estrelas.position.y = -68.0 + sin(tempo_global * 6.0) * 5.0
	# vencedor comemora + frase
	if vencedor.vivo:
		vencedor.pose_t -= delta
		if vencedor.pose_t <= 0:
			vencedor.set_pose(17)
			vencedor.pose_t = 0.4
		vencedor.sprite.position.y = vencedor.base_sprite_y + absf(sin(tempo_global * 5.0)) * -7.0
		ajustar_sombra(vencedor)
		if ko_t < 2.35 and not vencedor.get_meta("frase_vitoria", false):
			vencedor.set_meta("frase_vitoria", true)
			falar(vencedor, "vitoria", frase(vencedor.id, 1))
			tocar("vitoria", 0.55)

func apos_ko() -> void:
	Engine.time_scale = 1.0
	hitstop_t = 0.0
	var perdedor: Lutador = lutadores[0] if not lutadores[0].vivo else lutadores[1]
	var lado := perdedor.lado
	if not bancos[lado].is_empty():
		var proximo_id: String = bancos[lado].pop_front()
		var novo := criar_lutador(proximo_id, lado, entrada_x(lado))
		novo.mana = 40
		perdedor.queue_free()
		lutadores[lado] = novo
		hp_atrasado[lado] = 1.0
		combo = [0, 0]
		atualizar_nome_retrato_hud(lado)
		atualizar_banco_hud()
		# entrada rápida do membro que entra
		estado_luta = "entrada_rapida"
		entrada_rapida_lado = lado
		entrada_t = 0.0
		entrada_fase = 0
		preparar_entrada(novo, 0.0, 0.75)
		anunciar("⚔️ %s entra!" % novo.nome, Color(0.9, 0.95, 1))
		atualizar_hud()
		return
	fim_da_luta(1 - lado)

func fim_por_tempo() -> void:
	var f0: float = lutadores[0].hp / lutadores[0].maxhp
	var f1: float = lutadores[1].hp / lutadores[1].maxhp
	ko_vencedor = 0 if f0 >= f1 else 1
	ko_por_tempo = true
	estado_luta = "celebracao"
	ko_t = 2.2
	anunciar("⏰ TEMPO!", Color(1, 0.9, 0.5), true)
	tocar("ko", 0.7)
	lutadores[ko_vencedor].set_pose(17)
	lutadores[ko_vencedor].pose_t = 2.0
	lutadores[1 - ko_vencedor].set_pose(15)
	lutadores[1 - ko_vencedor].pose_t = 2.0

func fim_da_luta(vencedor_lado: int) -> void:
	estado_luta = "fim"
	Engine.time_scale = 1.0
	if cfg_luta.modo in ["torneio_mp", "mp_net"]:
		_mp_reportar_fim(vencedor_lado)
		return
	var venceu := vencedor_lado == 0
	vencedor_id = lutadores[vencedor_lado].id if lutadores.size() > vencedor_lado else ""
	resultado_moedas = 0
	if venceu:
		save.vitorias = int(save.vitorias) + 1
		resultado_moedas = 120 + int(cfg_luta.dificuldade) * 60 + cfg_luta.time.size() * 40
		if cfg_luta.modo == "torneio":
			resultado_moedas += int(cfg_luta.rodada) * 80
		if cfg_luta.modo == "historia":
			resultado_moedas += 200
		save.moedas = int(save.moedas) + resultado_moedas
		tocar("vitoria")
		tocar("moeda")
	else:
		resultado_moedas = 25
		save.moedas = int(save.moedas) + resultado_moedas
		tocar("cura", 0.5)
	salvar()
	if cfg_luta.modo == "historia" and venceu:
		var cap: Array = Dados.HISTORIA[int(cfg_luta.capitulo)]
		if int(cfg_luta.capitulo) >= int(save.historia):
			save.historia = mini(Dados.HISTORIA.size() - 1, int(cfg_luta.capitulo) + 1)
			salvar()
		mostrar_cutscene(cap[4], func() -> void: mostrar_resultado(venceu))
		return
	mostrar_resultado(venceu)

func mostrar_resultado(venceu: bool) -> void:
	var modo: String = cfg_luta.modo
	if modo == "sobrevivencia" and venceu:
		cfg_luta.vitorias_seq = int(cfg_luta.vitorias_seq) + 1
		painel_resultado("🏆 Vitória %d!" % int(cfg_luta.vitorias_seq),
			"+%d moedas. O próximo oponente já vem aí..." % resultado_moedas,
			[["▶ Próximo oponente", func() -> void:
				cfg_luta.inimigos = [oponente_aleatorio(cfg_luta.time)]
				iniciar_luta()], ["Menu", func() -> void: mostrar_menu()]])
		return
	if modo == "torneio" and venceu and int(cfg_luta.rodada) < 3:
		painel_resultado("🏆 Você avançou!",
			"+%d moedas. Próxima luta do torneio: %d de 4." % [resultado_moedas, int(cfg_luta.rodada) + 2],
			[["▶ Próxima luta", func() -> void:
				cfg_luta.rodada = int(cfg_luta.rodada) + 1
				cfg_luta.dificuldade = mini(3, int(save.dificuldade) + int(cfg_luta.rodada))
				cfg_luta.inimigos = [oponente_aleatorio(cfg_luta.time)]
				iniciar_luta()], ["Menu", func() -> void: mostrar_menu()]])
		return
	var titulo := "🏆 VITÓRIA!" if venceu else "💀 DERROTA"
	if modo == "torneio" and venceu:
		titulo = "👑 CAMPEÃO DO TORNEIO!"
	if modo == "sobrevivencia":
		titulo = "♾️ Você venceu %d lutas!" % int(cfg_luta.vitorias_seq)
	var opcoes: Array = [["🔁 Revanche", func() -> void: iniciar_luta()]]
	if modo == "historia":
		opcoes.append(["📖 Capítulos", func() -> void: mostrar_historia()])
	else:
		opcoes.append(["Seleção", func() -> void: mostrar_selecao()])
	opcoes.append(["Menu", func() -> void: mostrar_menu()])
	painel_resultado(titulo, "+%d moedas 🪙  •  Saldo: %d" % [resultado_moedas, int(save.moedas)], opcoes)

func painel_resultado(titulo: String, texto: String, opcoes: Array) -> void:
	if tela != "luta":
		# veio da cutscene da história: monta fundo próprio
		limpar()
		tela = "resultado"
		fundo_tela(String(cfg_luta.get("cenario", "patio")), 0.25)
	else:
		botoes.clear()
	veu_largo(conteudo_ui, Color(0.02, 0.02, 0.08, 0.45))
	painel(Rect2(215, 120, 850, 470))
	if vencedor_id != "" and vencedor_id in Dados.LUTADORES:
		var retr := retrato_emoldurado(vencedor_id, Vector2(255, 165), 270, Color(1, 0.85, 0.4))
		retr.pivot_offset = Vector2(135, 135)
		retr.scale = Vector2.ONE * 0.6
		retr.create_tween().tween_property(retr, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		sprite_ui(vencedor_id, Vector2(548, 225), 215)
		rotulo(Dados.LUTADORES[vencedor_id][0], 26, Color(1, 0.92, 0.65), Vector2(245, 445), null, 290)
		var fr := rotulo("“%s”" % frase(vencedor_id, 1), 20, Color(0.94, 0.94, 1), Vector2(540, 448), null, 220)
		fr.size = Vector2(220, 64)
	var tit := rotulo(titulo, 48, Color(1, 0.85, 0.4), Vector2(720, 155), null, 330)
	tit.pivot_offset = Vector2(165, 40)
	tit.scale = Vector2.ONE * 0.4
	tit.create_tween().tween_property(tit, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rotulo(texto, 26, Color.WHITE, Vector2(720, 250), null, 330)
	rotulo("🪙 Saldo total: %d   •   🏆 Vitórias: %d" % [int(save.moedas), int(save.vitorias)],
		23, Color(1, 0.9, 0.55), Vector2(720, 340), null, 330)
	var largura_total := opcoes.size() * 205.0 - 15.0
	for i in opcoes.size():
		botao(opcoes[i][0], Rect2(640.0 - largura_total / 2.0 + i * 205.0, 505, 190, 66), opcoes[i][1],
			Color(0.62, 0.4, 0.1, 0.97) if i == 0 else Color(0.16, 0.12, 0.38, 0.97), 21)

# ---------- IA ----------
func controlar_ia(l: Lutador, alvo: Lutador, delta: float) -> void:
	var dif := int(cfg_luta.dificuldade)
	var ent := {"esq": false, "dir": false, "pulo": false, "atq": false, "pesado": false,
		"dash": false, "sopro": false, "rajada": false, "carregar": false, "esp1": false,
		"esp2": false, "ult": false, "defesa": false, "tag": false}
	if dif < 0:  # treino: boneco parado, regenera
		l.hp = minf(l.maxhp, l.hp + delta * 14)
		controlar(l, alvo, ent, delta)
		return
	l.ai_t -= delta
	var dist := alvo.position.x - l.position.x
	var adist := absf(dist)
	if l.ai_t <= 0:
		l.ai_t = [0.55, 0.38, 0.26, 0.17][dif] * rng.randf_range(0.8, 1.3)
		var agressao: float = [0.35, 0.55, 0.75, 0.92][dif]
		if l.mana >= 100 and rng.randf() < agressao:
			l.ai_acao = "ult"
		elif adist > 465:
			l.ai_acao = ["aproximar", "aproximar", "dash", "esp1", "carregar", "rajada"][rng.randi() % 6] if rng.randf() < agressao + 0.25 else "carregar"
		elif adist > 156:
			l.ai_acao = ["aproximar", "esp1", "esp2", "dash", "pulo", "rajada", "sopro"][rng.randi() % 7]
		else:
			l.ai_acao = ["atq", "atq", "pesado", "defesa", "recuar", "sopro"][rng.randi() % 6]
		if alvo.atk_cd > 0.25 and adist < 228 and rng.randf() < [0.1, 0.3, 0.55, 0.8][dif]:
			l.ai_acao = "defesa"
	match l.ai_acao:
		"aproximar":
			ent.esq = dist < 0
			ent.dir = dist > 0
		"recuar":
			ent.esq = dist > 0
			ent.dir = dist < 0
			ent.carregar = adist > 355
		"carregar": ent.carregar = true
		"defesa": ent.defesa = true
		"pulo":
			ent.pulo = true
			ent.esq = dist < 0
			ent.dir = dist > 0
		"atq": ent.atq = true
		"pesado": ent.pesado = true
		"dash": ent.dash = true
		"sopro": ent.sopro = true
		"rajada": ent.rajada = l.mana > 18.0
		"esp1": ent.esp1 = true
		"esp2": ent.esp2 = true
		"ult": ent.ult = true
	controlar(l, alvo, ent, delta)

# ---------- painel do desenvolvedor (só Jadsom) ----------
func abrir_login_dev() -> void:
	if dev_ativo:
		mostrar_painel_dev()
		return
	var camada := Control.new()
	camada.set_anchors_preset(Control.PRESET_FULL_RECT)
	conteudo_ui.add_child(camada)
	veu_largo(camada, Color(0.01, 0.01, 0.05, 0.78))
	var p := Panel.new()
	p.position = Vector2(440, 210)
	p.size = Vector2(400, 300)
	p.add_theme_stylebox_override("panel", estilo_caixa(Color(0.07, 0.06, 0.18, 0.98), 20, Color(0.95, 0.78, 0.38), 3))
	camada.add_child(p)
	rotulo("🔐 DESENVOLVEDOR", 32, Color(1, 0.85, 0.4), Vector2(440, 238), camada, 400)
	var campo := LineEdit.new()
	campo.secret = true
	campo.placeholder_text = "Senha do desenvolvedor"
	campo.position = Vector2(490, 310)
	campo.size = Vector2(300, 54)
	campo.add_theme_font_size_override("font_size", 24)
	estilizar_campo(campo)
	camada.add_child(campo)
	var erro := rotulo("", 20, Color(1, 0.5, 0.45), Vector2(440, 372), camada, 400)
	var entrar := Button.new()
	entrar.text = "Entrar"
	entrar.position = Vector2(540, 415)
	entrar.size = Vector2(200, 58)
	entrar.add_theme_font_size_override("font_size", 26)
	entrar.add_theme_stylebox_override("normal", estilo_caixa(Color(0.55, 0.38, 0.08, 0.98), 14))
	entrar.pressed.connect(func() -> void:
		if campo.text == SENHA_DEV:
			dev_ativo = true
			camada.queue_free()
			tocar("vitoria", 0.6)
			mostrar_painel_dev()
		else:
			erro.text = "Senha incorreta."
			tocar("impacto", 0.7))
	camada.add_child(entrar)
	var fechar := Button.new()
	fechar.text = "✕"
	fechar.position = Vector2(792, 222)
	fechar.size = Vector2(42, 42)
	fechar.pressed.connect(func() -> void: camada.queue_free())
	camada.add_child(fechar)
	campo.grab_focus()

func _dev_botao(camada: Control, texto: String, pos: Vector2, acao: Callable, ativo := false) -> void:
	var b := Button.new()
	b.text = ("✅ " if ativo else "") + texto
	b.position = pos
	b.size = Vector2(300, 52)
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	var cor := Color(0.16, 0.42, 0.2, 0.97) if ativo else Color(0.18, 0.14, 0.42, 0.97)
	b.add_theme_stylebox_override("normal", estilo_caixa(cor, 13))
	b.add_theme_stylebox_override("hover", estilo_caixa(cor.lightened(0.2), 13))
	b.add_theme_stylebox_override("pressed", estilo_caixa(cor.lightened(0.35), 13))
	b.pressed.connect(func() -> void:
		tocar("clique", 0.7)
		acao.call())
	camada.add_child(b)

func mostrar_painel_dev() -> void:
	var camada := Control.new()
	camada.set_anchors_preset(Control.PRESET_FULL_RECT)
	conteudo_ui.add_child(camada)
	veu_largo(camada, Color(0.01, 0.01, 0.05, 0.72))
	var p := Panel.new()
	p.position = Vector2(140, 55)
	p.size = Vector2(1000, 610)
	p.add_theme_stylebox_override("panel", estilo_caixa(Color(0.07, 0.06, 0.18, 0.98), 22, Color(0.95, 0.78, 0.38), 3))
	camada.add_child(p)
	rotulo("🛠️ PAINEL DO DESENVOLVEDOR — só para você, Jadsom", 34, Color(1, 0.85, 0.4), Vector2(140, 78), camada, 1000)
	var x1 := 185.0
	var x2 := 505.0
	var x3 := 825.0
	_dev_botao(camada, "🔓 Desbloquear todos", Vector2(x1, 140), func() -> void:
		save.desbloqueados = Dados.ORDEM.duplicate()
		salvar()
		tocar("moeda"))
	_dev_botao(camada, "🪙 +10.000 moedas", Vector2(x1, 205), func() -> void:
		save.moedas = int(save.moedas) + 10000
		salvar()
		tocar("moeda"))
	_dev_botao(camada, "🗑 Zerar save", Vector2(x1, 270), func() -> void:
		save = {"moedas": 500, "desbloqueados": ["harry", "ron"], "historia": 0,
			"musica": 0.7, "sfx": 0.9, "vozes": 0.9, "dificuldade": 1, "vitorias": 0, "nome_mp": "Bruxo"}
		salvar()
		camada.queue_free()
		mostrar_menu())
	_dev_botao(camada, "👑 Modo deus", Vector2(x1, 335), func() -> void:
		dev_deus = not dev_deus
		camada.queue_free()
		mostrar_painel_dev(), dev_deus)
	_dev_botao(camada, "🔋 Mana infinita", Vector2(x1, 400), func() -> void:
		dev_mana = not dev_mana
		camada.queue_free()
		mostrar_painel_dev(), dev_mana)
	_dev_botao(camada, "💥 Dano x5", Vector2(x1, 465), func() -> void:
		dev_dano = not dev_dano
		camada.queue_free()
		mostrar_painel_dev(), dev_dano)
	_dev_botao(camada, "🎭 Qualquer personagem/cenário", Vector2(x2, 140), func() -> void:
		dev_liberado = not dev_liberado
		camada.queue_free()
		mostrar_painel_dev(), dev_liberado)
	_dev_botao(camada, "⏩ Velocidade: %sx" % str(dev_velocidade), Vector2(x2, 205), func() -> void:
		var opcoes := [0.5, 1.0, 1.5, 2.0]
		dev_velocidade = opcoes[(opcoes.find(dev_velocidade) + 1) % opcoes.size()]
		Engine.time_scale = dev_velocidade
		camada.queue_free()
		mostrar_painel_dev())
	_dev_botao(camada, "📊 Mostrar FPS", Vector2(x2, 270), func() -> void:
		dev_fps = not dev_fps
		camada.queue_free()
		mostrar_painel_dev(), dev_fps)
	_dev_botao(camada, "✨ Testar VFX", Vector2(x2, 335), func() -> void:
		anel_choque(Vector2(640, 360), Color(1, 0.85, 0.4), 340.0)
		particulas(Vector2(640, 360), Color(0.7, 0.5, 1), 60, 420)
		flash_tela(Color(0.8, 0.7, 1), 0.35)
		tocar("explosao"))
	_dev_botao(camada, "🔊 Testar sons", Vector2(x2, 400), func() -> void:
		tocar("sino_torneio")
		tocar("circulo_magico", 0.8)
		tocar("vfx_feixe", 0.8))
	_dev_botao(camada, "🗣 Testar falas", Vector2(x2, 465), func() -> void:
		falar_id("voldemort", "ultimate")
		falar_id("harry", "especial"))
	rotulo("📖 Pular para capítulo:", 23, Color.WHITE, Vector2(x3, 140), camada, 300)
	for i in 6:
		var cap := i
		_dev_botao(camada, "Capítulo %d" % (cap + 1), Vector2(x3, 182 + cap * 62), func() -> void:
			camada.queue_free()
			iniciar_capitulo(cap))
	var fechar := Button.new()
	fechar.text = "✕ Fechar"
	fechar.position = Vector2(545, 585)
	fechar.size = Vector2(190, 56)
	fechar.add_theme_font_size_override("font_size", 24)
	fechar.add_theme_stylebox_override("normal", estilo_caixa(Color(0.5, 0.16, 0.14, 0.97), 14))
	fechar.pressed.connect(func() -> void:
		camada.queue_free()
		if tela == "menu":
			mostrar_menu())
	camada.add_child(fechar)

# ---------- torneio multiplayer (ENet) ----------
func _mp_meu_id() -> int:
	return multiplayer.get_unique_id() if mp.ativo else 1

func mostrar_mp(status := "") -> void:
	limpar()
	tela = "mp"
	fundo_tela("ministerio", 0.3)
	titulo_tela("🌐 TORNEIO MULTIPLAYER", Rect2(290, 16, 700, 64), 40)
	rotulo("Crie uma sala ou entre pelo IP do anfitrião (mesma Wi-Fi).", 22, Color.WHITE, Vector2(240, 82), null, 800)
	painel(Rect2(330, 130, 620, 470))
	rotulo("Seu nome:", 24, Color.WHITE, Vector2(380, 160))
	var campo_nome := LineEdit.new()
	campo_nome.text = String(save.get("nome_mp", "Bruxo"))
	campo_nome.position = Vector2(520, 152)
	campo_nome.size = Vector2(340, 50)
	campo_nome.max_length = 16
	campo_nome.add_theme_font_size_override("font_size", 26)
	estilizar_campo(campo_nome)
	conteudo_ui.add_child(campo_nome)
	rotulo("Bruxo:", 24, Color.WHITE, Vector2(380, 244))
	retrato_emoldurado(String(mp.personagem), Vector2(606, 222), 92)
	rotulo(Dados.LUTADORES[String(mp.personagem)][0], 24, Color(1, 0.9, 0.55), Vector2(380, 322), null, 520)
	botao("◀", Rect2(528, 238, 58, 58), func() -> void:
		_mp_ciclar_personagem(-1, campo_nome.text), Color(0.18, 0.14, 0.42, 0.97), 28)
	botao("▶", Rect2(718, 238, 58, 58), func() -> void:
		_mp_ciclar_personagem(1, campo_nome.text), Color(0.18, 0.14, 0.42, 0.97), 28)
	for i in 2:
		var tam := 4 if i == 0 else 8
		var cor := Color(0.62, 0.4, 0.1, 0.97) if int(mp.tamanho) == tam else Color(0.18, 0.14, 0.42, 0.97)
		botao("%d vagas" % tam, Rect2(470 + i * 180, 372, 160, 52), func() -> void:
			mp.tamanho = tam
			mostrar_mp(status), cor, 24)
	botao("🏠 CRIAR SALA", Rect2(380, 442, 250, 66), func() -> void:
		_mp_salvar_identidade(campo_nome.text)
		criar_sala_mp(), Color(0.16, 0.45, 0.24, 0.97), 25)
	var campo_ip := LineEdit.new()
	campo_ip.text = String(mp.ip)
	campo_ip.placeholder_text = "IP do anfitrião"
	campo_ip.position = Vector2(650, 442)
	campo_ip.size = Vector2(210, 66)
	campo_ip.add_theme_font_size_override("font_size", 24)
	estilizar_campo(campo_ip)
	conteudo_ui.add_child(campo_ip)
	botao("➡ ENTRAR", Rect2(650, 522, 210, 60), func() -> void:
		_mp_salvar_identidade(campo_nome.text)
		entrar_sala_mp(campo_ip.text.strip_edges()), Color(0.14, 0.34, 0.55, 0.97), 25)
	if status != "":
		rotulo(status, 22, Color(1, 0.75, 0.5), Vector2(240, 612), null, 800)
	botao("⬅ Menu", Rect2(40, 620, 200, 62), func() -> void: mostrar_menu())

func _mp_salvar_identidade(nome: String) -> void:
	mp.nome = nome.strip_edges() if nome.strip_edges() != "" else "Bruxo"
	save.nome_mp = mp.nome
	salvar()

func _mp_ciclar_personagem(passo: int, nome: String) -> void:
	_mp_salvar_identidade(nome)
	var pool: Array = []
	for id in Dados.ORDEM:
		if desbloqueado(id):
			pool.append(id)
	var idx := pool.find(String(mp.personagem))
	mp.personagem = pool[(idx + passo + pool.size()) % pool.size()]
	mostrar_mp()

func criar_sala_mp() -> void:
	var peer := ENetMultiplayerPeer.new()
	var erro := peer.create_server(7777, 7)
	if erro != OK:
		mostrar_mp("Não foi possível criar a sala (porta 7777 ocupada?).")
		return
	multiplayer.multiplayer_peer = peer
	mp.ativo = true
	mp.host = true
	mp.jogadores = {"1": {"nome": mp.nome, "personagem": mp.personagem}}
	mp.chave = []
	mp.chat = ["🏠 Sala criada! Passe seu IP para os amigos entrarem."]
	tocar("sino_torneio")
	mostrar_lobby_mp()

func entrar_sala_mp(ip: String) -> void:
	if ip == "":
		mostrar_mp("Digite o IP do anfitrião.")
		return
	mp.ip = ip
	var peer := ENetMultiplayerPeer.new()
	var erro := peer.create_client(ip, 7777)
	if erro != OK:
		mostrar_mp("IP inválido.")
		return
	multiplayer.multiplayer_peer = peer
	mp.ativo = true
	mp.host = false
	mp.jogadores = {}
	mp.chave = []
	mp.chat = ["Conectando em %s..." % ip]
	mostrar_lobby_mp()

func sair_mp() -> void:
	multiplayer.multiplayer_peer = null
	mp.ativo = false
	mp.host = false
	mp.luta_net = false
	mostrar_menu()

func _mp_conectado() -> void:
	registrar_mp.rpc_id(1, String(mp.nome), String(mp.personagem))

func _mp_falhou() -> void:
	mp.ativo = false
	multiplayer.multiplayer_peer = null
	mostrar_mp("Não conectou. Confira o IP e se estão na mesma Wi-Fi.")

func _mp_peer_conectado(_id: int) -> void:
	pass

func _mp_peer_desconectado(id: int) -> void:
	if mp.host:
		mp.jogadores.erase(str(id))
		mp.chat.append("Um jogador saiu da sala.")
		_mp_sincronizar()
	elif id == 1:
		mp.ativo = false
		mostrar_mp("O anfitrião encerrou a sala.")

@rpc("any_peer", "reliable")
func registrar_mp(nome: String, personagem: String) -> void:
	if not mp.host:
		return
	var id := multiplayer.get_remote_sender_id()
	mp.jogadores[str(id)] = {"nome": nome, "personagem": personagem}
	mp.chat.append("✨ %s entrou na sala!" % nome)
	tocar("moeda", 0.7)
	_mp_sincronizar()

@rpc("authority", "reliable")
func sincronizar_mp(jogadores: Dictionary, chave: Array, tamanho: int, chat: Array) -> void:
	mp.jogadores = jogadores
	mp.chave = chave
	mp.tamanho = tamanho
	mp.chat = chat
	if tela in ["mp", "lobby", "chave"]:
		if chave.is_empty():
			mostrar_lobby_mp()
		else:
			mostrar_chave_mp()

func _mp_sincronizar() -> void:
	if mp.host:
		sincronizar_mp.rpc(mp.jogadores, mp.chave, int(mp.tamanho), mp.chat)
		if tela in ["lobby", "chave"]:
			if mp.chave.is_empty():
				mostrar_lobby_mp()
			else:
				mostrar_chave_mp()

@rpc("any_peer", "reliable")
func enviar_chat_mp(texto: String) -> void:
	if not mp.host:
		return
	var id := str(multiplayer.get_remote_sender_id())
	var nome := String(mp.jogadores.get(id, {}).get("nome", "Bruxo"))
	mp.chat.append("%s: %s" % [nome, texto.left(80)])
	if mp.chat.size() > 30:
		mp.chat.pop_front()
	_mp_sincronizar()

func _mp_mandar_chat(texto: String) -> void:
	if texto.strip_edges() == "":
		return
	if mp.host:
		mp.chat.append("%s: %s" % [mp.nome, texto.left(80)])
		_mp_sincronizar()
	else:
		enviar_chat_mp.rpc_id(1, texto)

func mostrar_lobby_mp() -> void:
	limpar()
	tela = "lobby"
	fundo_tela("salao", 0.35)
	titulo_tela("🏰 LOBBY DO TORNEIO", Rect2(340, 12, 600, 60), 38)
	if mp.host:
		rotulo("Você é o anfitrião • porta 7777 • passe seu IP da Wi-Fi", 21, Color(0.9, 0.95, 1), Vector2(240, 72), null, 800)
	painel(Rect2(40, 115, 560, 430))
	rotulo("Jogadores (%d/%d):" % [mp.jogadores.size(), int(mp.tamanho)], 26, Color(1, 0.9, 0.55), Vector2(70, 132))
	var y := 178.0
	for id in mp.jogadores:
		var j: Dictionary = mp.jogadores[id]
		retrato_emoldurado(String(j.personagem), Vector2(70, y), 54)
		rotulo("%s%s" % [String(j.nome), " 👑" if id == "1" else ""], 25, Color.WHITE, Vector2(140, y + 4))
		rotulo(Dados.LUTADORES[String(j.personagem)][0], 20, Color(0.85, 0.88, 1), Vector2(140, y + 34))
		y += 66.0
		if y > 500.0:
			break
	painel(Rect2(640, 115, 600, 430))
	rotulo("💬 Chat", 26, Color(1, 0.9, 0.55), Vector2(670, 132))
	var ultimas: Array = mp.chat.slice(maxi(0, mp.chat.size() - 8))
	for i in ultimas.size():
		rotulo(String(ultimas[i]), 20, Color.WHITE, Vector2(670, 172 + i * 34), null, 550)
	var campo := LineEdit.new()
	campo.placeholder_text = "Mensagem..."
	campo.position = Vector2(670, 452)
	campo.size = Vector2(400, 52)
	campo.max_length = 80
	campo.add_theme_font_size_override("font_size", 22)
	estilizar_campo(campo)
	conteudo_ui.add_child(campo)
	botao("Enviar", Rect2(1082, 452, 130, 52), func() -> void: _mp_mandar_chat(campo.text), Color(0.18, 0.14, 0.42, 0.97), 22)
	var rapidas := ["Boa sorte! 🍀", "Que vença o melhor! ⚔️", "Estou pronto! 🔥"]
	for i in rapidas.size():
		var msg: String = rapidas[i]
		botao(msg, Rect2(670 + i * 190, 560, 180, 48), func() -> void: _mp_mandar_chat(msg), Color(0.14, 0.3, 0.34, 0.95), 17)
	if mp.host:
		botao("🏆 INICIAR TORNEIO", Rect2(120, 560, 400, 70), func() -> void: iniciar_torneio_mp(), Color(0.62, 0.4, 0.08, 0.98), 28)
	else:
		rotulo("Aguardando o anfitrião iniciar...", 24, Color(0.9, 0.92, 1), Vector2(120, 575))
	botao("⬅ Sair", Rect2(40, 645, 170, 56), func() -> void: sair_mp())

func iniciar_torneio_mp() -> void:
	if not mp.host:
		return
	var entradas: Array = []
	for id in mp.jogadores:
		var j: Dictionary = mp.jogadores[id]
		entradas.append({"nome": j.nome, "personagem": j.personagem, "peer": int(id)})
	var nomes_ia := ["IA Luna", "IA Draco", "IA Snape", "IA Ginny", "IA Neville", "IA Bellatrix", "IA Cedric"]
	var n_ia := 0
	while entradas.size() < int(mp.tamanho):
		entradas.append({"nome": nomes_ia[n_ia % nomes_ia.size()],
			"personagem": oponente_aleatorio([]), "peer": 0})
		n_ia += 1
	entradas.shuffle()
	var rodada: Array = []
	for i in range(0, entradas.size(), 2):
		rodada.append({"a": entradas[i], "b": entradas[i + 1], "vencedor": "", "vencedor_peer": 0, "vencedor_personagem": ""})
	mp.chave = [rodada]
	mp.chat.append("🏆 O torneio começou! Boa sorte a todos!")
	tocar("sino_torneio")
	tocar("torcida", 0.7)
	_mp_sincronizar()
	_processar_chave_mp()

func mostrar_chave_mp() -> void:
	limpar()
	tela = "chave"
	fundo_tela("quadribol", 0.35)
	titulo_tela("🏆 CHAVE DO TORNEIO", Rect2(340, 10, 600, 60), 38)
	var nomes_rodada := ["Primeira fase", "Semifinal", "FINAL"]
	for r in mp.chave.size():
		var x: float = 60.0 + float(r) * 420.0
		rotulo(nomes_rodada[mini(r, 2)] if mp.chave.size() > 1 or r > 0 else "Semifinal", 26, Color(1, 0.9, 0.55), Vector2(x, 82), null, 380)
		var rodada: Array = mp.chave[r]
		for i in rodada.size():
			var m: Dictionary = rodada[i]
			var y := 128.0 + i * 118.0
			painel(Rect2(x, y, 380, 104), Color(0.08, 0.06, 0.2, 0.92))
			for lado in 2:
				var e: Dictionary = m.a if lado == 0 else m.b
				retrato_emoldurado(String(e.personagem), Vector2(x + 12, y + 8 + lado * 50), 42)
				var venceu: bool = String(m.vencedor) == String(e.nome) and String(m.vencedor) != ""
				rotulo(("%s %s" % ["👑" if venceu else "•", String(e.nome)]), 22,
					Color(0.55, 1, 0.6) if venceu else Color.WHITE, Vector2(x + 66, y + 12 + lado * 50))
	var campeao := _mp_campeao()
	if campeao != "":
		rotulo("👑 CAMPEÃO: %s 👑" % campeao, 44, Color(1, 0.88, 0.4), Vector2(190, 600), null, 900)
		if mp.host:
			botao("🔁 Novo torneio", Rect2(490, 655, 300, 56), func() -> void:
				mp.chave = []
				_mp_sincronizar(), Color(0.62, 0.4, 0.08, 0.98), 24)
	else:
		rotulo("Aguardando a próxima luta...", 23, Color(0.92, 0.94, 1), Vector2(340, 640), null, 600)
	botao("⬅ Sair", Rect2(40, 645, 170, 56), func() -> void: sair_mp())

func _mp_campeao() -> String:
	if mp.chave.is_empty():
		return ""
	var ultima: Array = mp.chave[mp.chave.size() - 1]
	if ultima.size() == 1 and String(ultima[0].vencedor) != "":
		return String(ultima[0].vencedor)
	return ""

func _mp_partida_atual() -> Dictionary:
	for r in mp.chave.size():
		var rodada: Array = mp.chave[r]
		for i in rodada.size():
			if String(rodada[i].vencedor) == "":
				return {"rodada": r, "indice": i, "partida": rodada[i]}
	return {}

func _processar_chave_mp() -> void:
	if not mp.host or _mp_campeao() != "":
		return
	var atual := _mp_partida_atual()
	if atual.is_empty():
		# rodada completa: monta a próxima
		var ultima: Array = mp.chave[mp.chave.size() - 1]
		if ultima.size() <= 1:
			return
		var proxima: Array = []
		for i in range(0, ultima.size(), 2):
			proxima.append({
				"a": {"nome": ultima[i].vencedor, "personagem": ultima[i].vencedor_personagem, "peer": ultima[i].vencedor_peer},
				"b": {"nome": ultima[i + 1].vencedor, "personagem": ultima[i + 1].vencedor_personagem, "peer": ultima[i + 1].vencedor_peer},
				"vencedor": "", "vencedor_peer": 0, "vencedor_personagem": ""})
		mp.chave.append(proxima)
		mp.chat.append("🏆 Nova fase do torneio!")
		tocar("sino_torneio")
		_mp_sincronizar()
		atual = _mp_partida_atual()
	var m: Dictionary = atual.partida
	var a: Dictionary = m.a
	var b: Dictionary = m.b
	mp.chat.append("⚔️ %s × %s" % [String(a.nome), String(b.nome)])
	_mp_sincronizar()
	await get_tree().create_timer(1.6).timeout
	if not mp.ativo:
		return
	if int(a.peer) > 0 and int(b.peer) > 0:
		# humano × humano: netplay host-autoritativo
		var cenario: String = Dados.CENARIOS.keys()[rng.randi() % Dados.CENARIOS.size()]
		iniciar_luta_net_mp.rpc(String(a.personagem), String(b.personagem), cenario, int(a.peer), int(b.peer))
		_iniciar_luta_net(String(a.personagem), String(b.personagem), cenario, int(a.peer), int(b.peer))
	elif int(a.peer) > 0 or int(b.peer) > 0:
		var humano: Dictionary = a if int(a.peer) > 0 else b
		var ia: Dictionary = b if int(a.peer) > 0 else a
		if int(humano.peer) == 1:
			_iniciar_luta_mp_ia(String(humano.personagem), String(ia.personagem), String(ia.nome))
		else:
			iniciar_luta_ia_mp.rpc_id(int(humano.peer), String(humano.personagem), String(ia.personagem), String(ia.nome))
			mostrar_chave_mp()
	else:
		var vencedor: Dictionary = a if rng.randf() < 0.5 else b
		_registrar_vencedor_mp(String(vencedor.nome), 0, String(vencedor.personagem))

@rpc("authority", "reliable")
func iniciar_luta_ia_mp(personagem: String, oponente: String, nome_oponente: String) -> void:
	_iniciar_luta_mp_ia(personagem, oponente, nome_oponente)

func _iniciar_luta_mp_ia(personagem: String, oponente: String, nome_oponente: String) -> void:
	cfg_luta = {"modo": "torneio_mp", "cenario": Dados.CENARIOS.keys()[rng.randi() % Dados.CENARIOS.size()],
		"time": [personagem], "inimigos": [oponente], "dificuldade": 1,
		"vitorias_seq": 0, "rodada": 0, "nome_oponente": nome_oponente}
	tocar("sino_torneio")
	tocar("torcida", 0.6)
	iniciar_luta()

@rpc("authority", "reliable")
func iniciar_luta_net_mp(pa: String, pb: String, cenario: String, peer_a: int, peer_b: int) -> void:
	_iniciar_luta_net(pa, pb, cenario, peer_a, peer_b)

func _iniciar_luta_net(pa: String, pb: String, cenario: String, peer_a: int, peer_b: int) -> void:
	# lado 0 = jogador A (simulado pelo host), lado 1 = jogador B
	cfg_luta = {"modo": "mp_net", "cenario": cenario, "time": [pa], "inimigos": [pb],
		"dificuldade": 1, "vitorias_seq": 0, "rodada": 0, "peer_a": peer_a, "peer_b": peer_b}
	mp.luta_net = true
	mp.oponente_peer = peer_b if _mp_meu_id() == peer_a else peer_a
	mp.input_remoto = {}
	tocar("sino_torneio")
	tocar("torcida", 0.6)
	iniciar_luta()

@rpc("any_peer", "unreliable")
func mp_input(ent: Dictionary) -> void:
	if mp.host:
		mp.input_remoto = ent

@rpc("authority", "unreliable")
func mp_snapshot(snap: Array) -> void:
	mp["snap"] = snap

@rpc("authority", "reliable")
func mp_fim(vencedor_lado: int) -> void:
	if mp.host:
		return
	mp.luta_net = false
	estado_luta = "fim"
	Engine.time_scale = 1.0
	var meu_lado := 0 if int(cfg_luta.get("peer_a", 0)) == _mp_meu_id() else 1
	var venceu := vencedor_lado == meu_lado
	tocar("vitoria" if venceu else "ko", 0.8)
	painel_resultado("🏆 VITÓRIA!" if venceu else "💀 DERROTA",
		"Resultado enviado ao anfitrião do torneio.",
		[["🏆 Ver chave", func() -> void: mostrar_chave_mp()]])

@rpc("any_peer", "reliable")
func resultado_mp(nome_vencedor: String, peer_vencedor: int, personagem_vencedor: String) -> void:
	if mp.host:
		_registrar_vencedor_mp(nome_vencedor, peer_vencedor, personagem_vencedor)

func _registrar_vencedor_mp(nome: String, peer: int, personagem: String) -> void:
	var atual := _mp_partida_atual()
	if atual.is_empty():
		return
	var m: Dictionary = mp.chave[int(atual.rodada)][int(atual.indice)]
	m.vencedor = nome
	m.vencedor_peer = peer
	m.vencedor_personagem = personagem
	mp.chat.append("🏆 %s venceu a luta!" % nome)
	tocar("torcida", 0.8)
	_mp_sincronizar()
	if _mp_campeao() != "":
		tocar("sino_torneio")
		tocar("vitoria")
		return
	await get_tree().create_timer(1.2).timeout
	_processar_chave_mp()

func _mp_reportar_fim(vencedor_lado: int) -> void:
	# chamado por fim_da_luta nos modos de torneio multiplayer
	if cfg_luta.modo == "torneio_mp":
		var venceu := vencedor_lado == 0
		var nome_v: String = String(mp.nome) if venceu else String(cfg_luta.get("nome_oponente", "IA"))
		var peer_v: int = _mp_meu_id() if venceu else 0
		var pers_v: String = String(cfg_luta.time[0]) if venceu else String(cfg_luta.inimigos[0])
		if mp.host:
			_registrar_vencedor_mp(nome_v, peer_v, pers_v)
		else:
			resultado_mp.rpc_id(1, nome_v, peer_v, pers_v)
		painel_resultado("🏆 VITÓRIA!" if venceu else "💀 DERROTA",
			"Resultado enviado ao anfitrião do torneio.",
			[["🏆 Ver chave", func() -> void: mostrar_chave_mp()]])
	elif cfg_luta.modo == "mp_net" and mp.host:
		mp.luta_net = false
		mp_fim.rpc(vencedor_lado)
		var venceu_host := vencedor_lado == (0 if int(cfg_luta.get("peer_a", 1)) == 1 else 1)
		var atual := _mp_partida_atual()
		if not atual.is_empty():
			var m: Dictionary = atual.partida
			var e: Dictionary = m.a if venceu_host else m.b
			_registrar_vencedor_mp(String(e.nome), int(e.peer), String(e.personagem))
		painel_resultado("🏆 VITÓRIA!" if venceu_host else "💀 DERROTA",
			"Resultado enviado ao anfitrião do torneio.",
			[["🏆 Ver chave", func() -> void: mostrar_chave_mp()]])
