extends Node2D
## Sumarius 2D — luta estilo Z Legends 3 com personagens de Harry Potter.
## Jogo de fã, não comercial e não oficial. Arte e sons originais por código.
const Dados = preload("res://scripts/data.gd")
const W := 1280.0
const H := 720.0
const CHAO := 605.0

var save := {"moedas": 500, "desbloqueados": ["harry", "ron"], "historia": 0,
	"musica": 0.7, "sfx": 0.9, "dificuldade": 1, "vitorias": 0}
var tela := "menu"
var ui: CanvasLayer
var raiz_ui: Control
var mundo: Node2D
var tex_cache := {}
var musica_player: AudioStreamPlayer
var sfx_players: Array = []
var sfx_idx := 0
var rng := RandomNumberGenerator.new()

# seleção
var modo_sel := "livre"
var tamanho_time := 1
var time_sel: Array = ["harry"]
var cenario_sel := "patio"

# batalha
var lutadores: Array = []          # [jogador ativo, inimigo ativo]
var bancos: Array = [[], []]       # ids restantes de cada lado
var projeteis: Array = []
var flutuantes: Array = []
var estado_luta := ""
var tempo_luta := 99.0
var intro_t := 0.0
var ko_t := 0.0
var ult_t := 0.0
var ult_pendente := {}
var shake := 0.0
var combo := [0, 0]
var combo_t := [0.0, 0.0]
var botoes := {}
var cfg_luta := {}
var assist_t := [5.0, 7.0]
var tag_cd := 0.0
var hud := {}
var anuncio: Label
var fundo: Sprite2D
var resultado_moedas := 0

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
	var vy := 0.0
	var pulos := 0
	var lado := 0
	var eh_jogador := false
	var defendendo := false
	var carregando := false
	var dash_t := 0.0
	var dash_dir := 1
	var atk_cd := 0.0
	var hurt_t := 0.0
	var pose_t := 0.0
	var pose := 0
	var ai_t := 0.0
	var ai_acao := "parado"
	var vivo := true
	var sprite: Sprite2D
	var escudo: Polygon2D
	var aura: CPUParticles2D
	func set_pose(p: int) -> void:
		pose = p
		if sprite:
			sprite.region_rect = Rect2(p * 96, 0, 96, 128)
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
	musica_player = AudioStreamPlayer.new()
	add_child(musica_player)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)
	mostrar_menu()

# ---------- utilidades ----------
func tex(caminho: String) -> Texture2D:
	if not tex_cache.has(caminho):
		tex_cache[caminho] = load(caminho)
	return tex_cache[caminho]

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
		c.queue_free()
	for c in mundo.get_children():
		c.queue_free()
	lutadores.clear()
	projeteis.clear()
	flutuantes.clear()
	hud.clear()
	estado_luta = ""
	Engine.time_scale = 1.0

func rotulo(texto: String, tamanho: int, cor: Color, pos: Vector2, pai: Node = null, largura := 0.0) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.position = pos
	if largura > 0:
		l.size = Vector2(largura, tamanho * 1.6)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(pai if pai else raiz_ui).add_child(l)
	return l

func botao(texto: String, ret: Rect2, acao: Callable, cor := Color(0.16, 0.12, 0.32, 0.95), fonte := 26) -> Button:
	var b := Button.new()
	b.text = texto
	b.position = ret.position
	b.size = ret.size
	b.add_theme_font_size_override("font_size", fonte)
	b.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor
	estilo.border_color = Color(0.9, 0.75, 0.35)
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(14)
	b.add_theme_stylebox_override("normal", estilo)
	var estilo2 := estilo.duplicate()
	estilo2.bg_color = cor.lightened(0.25)
	b.add_theme_stylebox_override("hover", estilo2)
	b.add_theme_stylebox_override("pressed", estilo2)
	b.pressed.connect(func() -> void:
		tocar("clique", 0.7)
		acao.call())
	raiz_ui.add_child(b)
	return b

func painel(ret: Rect2, cor := Color(0.08, 0.06, 0.18, 0.88)) -> Panel:
	var p := Panel.new()
	p.position = ret.position
	p.size = ret.size
	var e := StyleBoxFlat.new()
	e.bg_color = cor
	e.border_color = Color(0.9, 0.75, 0.35, 0.9)
	e.set_border_width_all(3)
	e.set_corner_radius_all(18)
	p.add_theme_stylebox_override("panel", e)
	raiz_ui.add_child(p)
	return p

func fundo_tela(cenario: String, escurecer := 0.25) -> void:
	var tr := TextureRect.new()
	tr.texture = tex("res://assets/stages/" + cenario + ".png")
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.modulate = Color(1 - escurecer, 1 - escurecer, 1 - escurecer)
	raiz_ui.add_child(tr)

func retrato(id: String, pos: Vector2, tam: float, pai: Node = null) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex("res://assets/portraits/" + id + ".png")
	tr.position = pos
	tr.size = Vector2(tam, tam)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	(pai if pai else raiz_ui).add_child(tr)
	return tr

func desbloqueado(id: String) -> bool:
	return id in save.desbloqueados

# ---------- menu ----------
func mostrar_menu() -> void:
	limpar()
	tela = "menu"
	tocar_musica("musica_menu")
	fundo_tela("lago", 0.15)
	rotulo("SUMARIUS 2D", 84, Color(1, 0.85, 0.4), Vector2(240, 36), null, 800)
	rotulo("Lendas de Hogwarts — duelos de bruxos", 30, Color(0.95, 0.9, 1), Vector2(240, 132), null, 800)
	rotulo("🪙 %d moedas   •   🏆 %d vitórias" % [int(save.moedas), int(save.vitorias)], 26, Color(1, 0.9, 0.55), Vector2(340, 178), null, 600)
	var modos := [
		["⚔️ BATALHA LIVRE", "livre"], ["📖 HISTÓRIA", "historia"], ["♾️ SOBREVIVÊNCIA", "sobrevivencia"],
		["🏆 TORNEIO", "torneio"], ["🎯 TREINO", "treino"], ["🛒 LOJA DE PERSONAGENS", "loja"],
		["⚙️ CONFIGURAÇÕES", "config"],
	]
	for i in modos.size():
		var m: Array = modos[i]
		var col := i % 2
		var lin := i / 2
		var x := 250.0 + col * 410.0
		var y := 240.0 + lin * 92.0
		if i == modos.size() - 1:
			x = 455.0
		botao(m[0], Rect2(x, y, 380, 76), func() -> void:
			modo_sel = m[1]
			if m[1] == "loja":
				mostrar_loja()
			elif m[1] == "config":
				mostrar_config()
			elif m[1] == "historia":
				mostrar_historia()
			else:
				mostrar_selecao())
	rotulo("Jogo de fã, não comercial e não oficial. Arte e sons originais.", 19, Color(0.85, 0.85, 0.95, 0.9), Vector2(240, 678), null, 800)

# ---------- seleção ----------
func mostrar_selecao() -> void:
	limpar()
	tela = "selecao"
	fundo_tela("salao", 0.35)
	var titulos := {"livre": "BATALHA LIVRE", "sobrevivencia": "SOBREVIVÊNCIA", "torneio": "TORNEIO", "treino": "TREINO"}
	rotulo(titulos.get(modo_sel, "BATALHA"), 44, Color(1, 0.85, 0.4), Vector2(40, 14))
	rotulo("🪙 %d" % int(save.moedas), 30, Color(1, 0.9, 0.55), Vector2(1120, 20))
	if modo_sel == "livre":
		for i in 3:
			var n := i + 1
			var cor := Color(0.55, 0.35, 0.1, 0.95) if tamanho_time == n else Color(0.16, 0.12, 0.32, 0.95)
			botao("%dv%d" % [n, n], Rect2(430 + i * 120, 16, 105, 52), func() -> void:
				tamanho_time = n
				while time_sel.size() > n:
					time_sel.pop_back()
				mostrar_selecao(), cor, 26)
	else:
		tamanho_time = 1
		while time_sel.size() > 1:
			time_sel.pop_back()
	rotulo("Escolha %d lutador(es) do seu time:" % tamanho_time, 24, Color.WHITE, Vector2(40, 76))
	grade_personagens(Rect2(30, 112, 860, 470), func(id: String) -> void:
		if not desbloqueado(id):
			mostrar_loja()
			return
		if id in time_sel:
			if time_sel.size() > 1:
				time_sel.erase(id)
		elif time_sel.size() < tamanho_time:
			time_sel.append(id)
		else:
			time_sel[time_sel.size() - 1] = id
		mostrar_selecao())
	# painel lateral: time + cenário + lutar
	painel(Rect2(915, 112, 335, 470))
	rotulo("SEU TIME", 26, Color(1, 0.85, 0.4), Vector2(935, 122), null, 295)
	for i in time_sel.size():
		var id: String = time_sel[i]
		retrato(id, Vector2(935 + i * 105, 158), 95)
		rotulo(Dados.LUTADORES[id][0], 16, Color.WHITE, Vector2(925 + i * 105, 256), null, 115)
	rotulo("CENÁRIO", 24, Color(1, 0.85, 0.4), Vector2(935, 300), null, 295)
	var cids := Dados.CENARIOS.keys()
	for i in cids.size():
		var cid: String = cids[i]
		var cor := Color(0.55, 0.35, 0.1, 0.95) if cenario_sel == cid else Color(0.2, 0.16, 0.4, 0.95)
		botao(Dados.CENARIOS[cid], Rect2(930 + (i % 2) * 162, 338 + (i / 2) * 56, 155, 48),
			func() -> void:
				cenario_sel = cid
				mostrar_selecao(), cor, 15)
	botao("⚔️ LUTAR!", Rect2(935, 600, 295, 80), func() -> void: iniciar_modo(), Color(0.6, 0.15, 0.15, 0.97), 36)
	botao("⬅ Voltar", Rect2(40, 620, 200, 62), func() -> void: mostrar_menu())

func grade_personagens(area: Rect2, ao_clicar: Callable) -> void:
	var cols := 7
	var cw := area.size.x / cols
	var ch := area.size.y / 4.0
	for i in Dados.ORDEM.size():
		var id: String = Dados.ORDEM[i]
		var dados: Array = Dados.LUTADORES[id]
		var x := area.position.x + (i % cols) * cw
		var y := area.position.y + (i / cols) * ch
		var sel := id in time_sel and tela == "selecao"
		var cor := Color(0.55, 0.4, 0.1, 0.95) if sel else Color(0.1, 0.08, 0.24, 0.9)
		var b := botao("", Rect2(x + 3, y + 3, cw - 6, ch - 6), func() -> void: ao_clicar.call(id), cor, 14)
		var tr := retrato(id, Vector2(8, 4), ch - 42, b)
		tr.position = Vector2((cw - 6 - (ch - 42)) / 2.0, 4)
		if not desbloqueado(id):
			tr.modulate = Color(0.35, 0.35, 0.4)
			rotulo("🔒 %d🪙" % int(dados[6]), 16, Color(1, 0.85, 0.4), Vector2(0, ch - 62), b, cw - 6)
		rotulo(dados[0], 14, Color.WHITE, Vector2(0, ch - 36), b, cw - 6)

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
	rotulo("🛒 LOJA DE PERSONAGENS", 42, Color(1, 0.85, 0.4), Vector2(40, 14))
	rotulo("🪙 %d moedas — vença lutas para ganhar mais!" % int(save.moedas), 26, Color(1, 0.9, 0.55), Vector2(700, 24))
	grade_personagens(Rect2(30, 84, 1220, 500), func(id: String) -> void:
		var preco := int(Dados.LUTADORES[id][6])
		if desbloqueado(id):
			return
		if int(save.moedas) >= preco:
			save.moedas = int(save.moedas) - preco
			save.desbloqueados.append(id)
			salvar()
			tocar("moeda")
			mostrar_loja()
		else:
			tocar("impacto", 0.6))
	botao("⬅ Voltar", Rect2(40, 620, 200, 62), func() -> void: mostrar_menu())
	rotulo("Toque num personagem com cadeado para comprar.", 22, Color.WHITE, Vector2(300, 635), null, 700)

func mostrar_config() -> void:
	limpar()
	tela = "config"
	fundo_tela("salao", 0.4)
	painel(Rect2(340, 90, 600, 520))
	rotulo("⚙️ CONFIGURAÇÕES", 40, Color(1, 0.85, 0.4), Vector2(340, 115), null, 600)
	rotulo("Música", 26, Color.WHITE, Vector2(400, 200))
	var sm := HSlider.new()
	sm.min_value = 0; sm.max_value = 1; sm.step = 0.05; sm.value = float(save.musica)
	sm.position = Vector2(540, 205); sm.size = Vector2(320, 40)
	sm.value_changed.connect(func(v: float) -> void:
		save.musica = v
		musica_player.volume_db = linear_to_db(maxf(0.001, v * 0.8))
		salvar())
	raiz_ui.add_child(sm)
	rotulo("Efeitos", 26, Color.WHITE, Vector2(400, 270))
	var ss := HSlider.new()
	ss.min_value = 0; ss.max_value = 1; ss.step = 0.05; ss.value = float(save.sfx)
	ss.position = Vector2(540, 275); ss.size = Vector2(320, 40)
	ss.value_changed.connect(func(v: float) -> void:
		save.sfx = v
		salvar()
		tocar("feitico", 0.7))
	raiz_ui.add_child(ss)
	rotulo("Dificuldade da IA", 26, Color.WHITE, Vector2(400, 345), null, 480)
	var difs := ["Fácil", "Normal", "Difícil", "Lendário"]
	for i in 4:
		var cor := Color(0.55, 0.35, 0.1, 0.95) if int(save.dificuldade) == i else Color(0.2, 0.16, 0.4, 0.95)
		botao(difs[i], Rect2(390 + i * 132, 395, 124, 56), func() -> void:
			save.dificuldade = i
			salvar()
			mostrar_config(), cor, 20)
	botao("⬅ Voltar", Rect2(520, 500, 240, 66), func() -> void: mostrar_menu())

func mostrar_historia() -> void:
	limpar()
	tela = "historia"
	fundo_tela("patio", 0.35)
	rotulo("📖 MODO HISTÓRIA", 44, Color(1, 0.85, 0.4), Vector2(40, 18))
	for i in Dados.HISTORIA.size():
		var cap: Array = Dados.HISTORIA[i]
		var liberado := i <= int(save.historia)
		var cor := Color(0.16, 0.12, 0.32, 0.95) if liberado else Color(0.12, 0.12, 0.16, 0.9)
		var texto: String = cap[0] if liberado else "🔒 " + cap[0]
		botao(texto, Rect2(290, 100 + i * 82, 700, 68), func() -> void:
			if liberado:
				iniciar_capitulo(i), cor, 26)
	botao("⬅ Voltar", Rect2(40, 620, 200, 62), func() -> void: mostrar_menu())

func iniciar_capitulo(i: int) -> void:
	var cap: Array = Dados.HISTORIA[i]
	cfg_luta = {"modo": "historia", "cenario": cap[1], "time": ["harry"], "inimigos": [cap[2]],
		"dificuldade": mini(3, i), "capitulo": i, "vitorias_seq": 0, "rodada": 0}
	mostrar_cutscene(cap[3], func() -> void: iniciar_luta())

func mostrar_cutscene(falas: Array, ao_fim: Callable, indice := 0) -> void:
	limpar()
	tela = "cutscene"
	fundo_tela(cfg_luta.get("cenario", "patio"), 0.1)
	if indice >= falas.size():
		ao_fim.call()
		return
	var fala: Array = falas[indice]
	var quem: String = fala[0]
	var lado_esq := indice % 2 == 0
	var px := 90.0 if lado_esq else 830.0
	retrato(quem, Vector2(px, 150), 360)
	painel(Rect2(90, 520, 1100, 165))
	rotulo(Dados.LUTADORES[quem][0], 30, Color(1, 0.85, 0.4), Vector2(130, 535))
	rotulo(fala[1], 30, Color.WHITE, Vector2(130, 580), null, 1020)
	botao("Continuar ▶", Rect2(980, 615, 190, 55), func() -> void:
		mostrar_cutscene(falas, ao_fim, indice + 1), Color(0.55, 0.35, 0.1, 0.95), 22)
	botao("Pular ⏩", Rect2(90, 40, 170, 52), func() -> void: ao_fim.call(), Color(0.2, 0.16, 0.4, 0.9), 20)

# ---------- luta ----------
func criar_lutador(id: String, lado: int, x: float) -> Lutador:
	var d: Array = Dados.LUTADORES[id]
	var l := Lutador.new()
	l.id = id
	l.nome = d[0]
	l.maxhp = float(d[1]); l.hp = l.maxhp
	l.vel = float(d[2]); l.poder = float(d[3]); l.magia = float(d[4])
	l.escala = float(d[5]); l.cor = d[7]
	l.lado = lado
	l.eh_jogador = lado == 0
	l.dir = 1 if lado == 0 else -1
	l.position = Vector2(x, CHAO)
	var sombra := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * 52, sin(a) * 11))
	sombra.polygon = pts
	sombra.color = Color(0, 0, 0, 0.35)
	sombra.position.y = 4
	l.add_child(sombra)
	l.sprite = Sprite2D.new()
	l.sprite.texture = tex("res://assets/sprites/" + id + ".png")
	l.sprite.region_enabled = true
	l.sprite.scale = Vector2.ONE * 1.55 * l.escala
	l.sprite.position.y = -98.0 * l.escala
	l.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.add_child(l.sprite)
	l.escudo = Polygon2D.new()
	var epts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		epts.append(Vector2(cos(a) * 62, sin(a) * 88))
	l.escudo.polygon = epts
	l.escudo.color = Color(0.5, 0.85, 1.0, 0.30)
	l.escudo.position.y = -100
	l.escudo.visible = false
	l.add_child(l.escudo)
	l.aura = CPUParticles2D.new()
	l.aura.amount = 42
	l.aura.lifetime = 0.55
	l.aura.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	l.aura.emission_sphere_radius = 46.0
	l.aura.direction = Vector2(0, -1)
	l.aura.spread = 35.0
	l.aura.initial_velocity_min = 90.0
	l.aura.initial_velocity_max = 190.0
	l.aura.scale_amount_min = 3.0
	l.aura.scale_amount_max = 6.0
	l.aura.color = l.cor
	l.aura.position.y = -95
	l.aura.emitting = false
	l.add_child(l.aura)
	l.set_pose(0)
	mundo.add_child(l)
	return l

func iniciar_luta() -> void:
	limpar()
	tela = "luta"
	tocar_musica("musica_batalha")
	fundo = Sprite2D.new()
	fundo.texture = tex("res://assets/stages/" + cfg_luta.cenario + ".png")
	fundo.position = Vector2(W / 2, H / 2)
	fundo.scale = Vector2(1.06, 1.06)
	mundo.add_child(fundo)
	bancos = [cfg_luta.time.slice(1), cfg_luta.inimigos.slice(1)]
	lutadores = [criar_lutador(cfg_luta.time[0], 0, 330), criar_lutador(cfg_luta.inimigos[0], 1, 950)]
	tempo_luta = 99.0
	combo = [0, 0]
	assist_t = [5.0, 7.0]
	estado_luta = "intro"
	intro_t = 1.6
	criar_hud()
	anunciar("⚔️ LUTEM! ⚔️")
	tocar("grito")

func anunciar(texto: String, cor := Color(1, 0.85, 0.4)) -> void:
	if anuncio:
		anuncio.text = texto
		anuncio.add_theme_color_override("font_color", cor)
		anuncio.modulate.a = 1.0

func barra(pos: Vector2, tam: Vector2, cor: Color, invertida: bool) -> Dictionary:
	var fundo_b := ColorRect.new()
	fundo_b.position = pos
	fundo_b.size = tam
	fundo_b.color = Color(0.05, 0.05, 0.1, 0.85)
	raiz_ui.add_child(fundo_b)
	var frente := ColorRect.new()
	frente.position = pos + Vector2(3, 3)
	frente.size = tam - Vector2(6, 6)
	frente.color = cor
	raiz_ui.add_child(frente)
	return {"fundo": fundo_b, "frente": frente, "pos": pos + Vector2(3, 3),
		"tam": tam - Vector2(6, 6), "inv": invertida}

func atualizar_barra(b: Dictionary, frac: float) -> void:
	frac = clampf(frac, 0.0, 1.0)
	var frente: ColorRect = b.frente
	frente.size.x = b.tam.x * frac
	if b.inv:
		frente.position.x = b.pos.x + b.tam.x * (1.0 - frac)

func criar_hud() -> void:
	hud.hp0 = barra(Vector2(105, 22), Vector2(430, 30), Color(0.35, 0.9, 0.4), false)
	hud.hp1 = barra(Vector2(745, 22), Vector2(430, 30), Color(0.9, 0.35, 0.35), true)
	hud.mp0 = barra(Vector2(105, 56), Vector2(340, 18), Color(0.35, 0.65, 1.0), false)
	hud.mp1 = barra(Vector2(835, 56), Vector2(340, 18), Color(0.75, 0.45, 1.0), true)
	retrato(lutadores[0].id, Vector2(18, 12), 78)
	retrato(lutadores[1].id, Vector2(1184, 12), 78)
	hud.nome0 = rotulo(lutadores[0].nome, 22, Color.WHITE, Vector2(105, 76))
	hud.nome1 = rotulo(lutadores[1].nome, 22, Color.WHITE, Vector2(745, 76), null, 430)
	hud.nome1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.timer = rotulo("99", 44, Color(1, 0.9, 0.5), Vector2(590, 14), null, 100)
	hud.combo = rotulo("", 34, Color(1, 0.75, 0.3), Vector2(60, 150))
	hud.info = rotulo(info_modo(), 22, Color(0.95, 0.95, 1), Vector2(440, 84), null, 400)
	anuncio = rotulo("", 64, Color(1, 0.85, 0.4), Vector2(190, 240), null, 900)
	botao("✕", Rect2(1212, 100, 56, 52), func() -> void: mostrar_menu(), Color(0.35, 0.12, 0.12, 0.9), 26)
	# controles touch
	botao_touch("◀", Rect2(24, 596, 92, 92), "esq")
	botao_touch("▶", Rect2(128, 596, 92, 92), "dir")
	botao_touch("⬆", Rect2(76, 492, 92, 92), "pulo")
	var acoes := [["ATQ", "atq"], ["PESADO", "pesado"], ["DASH", "dash"],
		["CARREGAR", "carregar"], ["ESP 1", "esp1"], ["ESP 2", "esp2"],
		["DEFESA", "defesa"], ["ULTIMATE", "ult"], ["TROCAR", "tag"]]
	for i in acoes.size():
		var x := 872.0 + (i % 3) * 132.0
		var y := 404.0 + (i / 3) * 104.0
		var cor := Color(0.6, 0.35, 0.05, 0.92) if acoes[i][1] == "ult" else Color(0.16, 0.12, 0.38, 0.88)
		botao_touch(acoes[i][0], Rect2(x, y, 122, 94), acoes[i][1], cor)

func info_modo() -> String:
	match cfg_luta.modo:
		"sobrevivencia": return "♾️ Sobrevivência — vitórias: %d" % int(cfg_luta.vitorias_seq)
		"torneio": return "🏆 Torneio — luta %d de 4" % (int(cfg_luta.rodada) + 1)
		"treino": return "🎯 Treino — aperte ✕ para sair"
		"historia": return Dados.HISTORIA[int(cfg_luta.capitulo)][0]
		_: return "%dv%d" % [cfg_luta.time.size(), cfg_luta.inimigos.size()]

func botao_touch(texto: String, ret: Rect2, chave: String, cor := Color(0.16, 0.12, 0.38, 0.88)) -> void:
	var b := Button.new()
	b.text = texto
	b.position = ret.position
	b.size = ret.size
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	var e := StyleBoxFlat.new()
	e.bg_color = cor
	e.border_color = Color(0.9, 0.75, 0.35, 0.85)
	e.set_border_width_all(3)
	e.set_corner_radius_all(46)
	b.add_theme_stylebox_override("normal", e)
	var e2 := e.duplicate()
	e2.bg_color = cor.lightened(0.35)
	b.add_theme_stylebox_override("pressed", e2)
	b.add_theme_stylebox_override("hover", e)
	b.button_down.connect(func() -> void: botoes[chave] = true)
	b.button_up.connect(func() -> void: botoes[chave] = false)
	raiz_ui.add_child(b)

func tecla(codigos: Array) -> bool:
	for c in codigos:
		if Input.is_key_pressed(c):
			return true
	return false

func entrada_jogador() -> Dictionary:
	return {
		"esq": botoes.get("esq", false) or tecla([KEY_LEFT, KEY_A]),
		"dir": botoes.get("dir", false) or tecla([KEY_RIGHT, KEY_D]),
		"pulo": botoes.get("pulo", false) or tecla([KEY_UP, KEY_W, KEY_SPACE]),
		"atq": botoes.get("atq", false) or tecla([KEY_J, KEY_Z]),
		"pesado": botoes.get("pesado", false) or tecla([KEY_K, KEY_X]),
		"dash": botoes.get("dash", false) or tecla([KEY_L, KEY_C]),
		"carregar": botoes.get("carregar", false) or tecla([KEY_U, KEY_V]),
		"esp1": botoes.get("esp1", false) or tecla([KEY_I, KEY_B]),
		"esp2": botoes.get("esp2", false) or tecla([KEY_O, KEY_N]),
		"ult": botoes.get("ult", false) or tecla([KEY_P, KEY_M]),
		"defesa": botoes.get("defesa", false) or tecla([KEY_S, KEY_DOWN, KEY_SHIFT]),
		"tag": botoes.get("tag", false) or tecla([KEY_T, KEY_TAB]),
	}

func _process(delta: float) -> void:
	if tela != "luta" or lutadores.size() < 2:
		return
	if shake > 0:
		shake = maxf(0, shake - delta * 60)
		mundo.position = Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake))
	else:
		mundo.position = Vector2.ZERO
	if anuncio and anuncio.modulate.a > 0 and estado_luta == "luta":
		anuncio.modulate.a = maxf(0, anuncio.modulate.a - delta * 0.8)
	if estado_luta == "intro":
		intro_t -= delta
		if intro_t <= 0:
			estado_luta = "luta"
		atualizar_hud()
		return
	if estado_luta == "ult":
		ult_t -= delta
		if ult_t <= 0:
			executar_ultimate()
		return
	if estado_luta == "ko":
		ko_t -= delta
		atualizar_projeteis(delta)
		if ko_t <= 0:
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
	var ent := entrada_jogador()
	controlar(lutadores[0], lutadores[1], ent, delta)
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
	atualizar_flutuantes(delta)
	if fundo:
		fundo.position.x = W / 2 + (640.0 - lutadores[0].position.x) * 0.03
	atualizar_hud()

func atualizar_hud() -> void:
	if hud.is_empty() or lutadores.size() < 2:
		return
	atualizar_barra(hud.hp0, lutadores[0].hp / lutadores[0].maxhp)
	atualizar_barra(hud.hp1, lutadores[1].hp / lutadores[1].maxhp)
	atualizar_barra(hud.mp0, lutadores[0].mana / 100.0)
	atualizar_barra(hud.mp1, lutadores[1].mana / 100.0)
	hud.timer.text = str(int(ceil(tempo_luta)))
	var c := maxi(combo[0], combo[1])
	hud.combo.text = ("%d HITS!" % c) if c >= 2 else ""

func controlar(l: Lutador, alvo: Lutador, ent: Dictionary, delta: float) -> void:
	if not l.vivo:
		return
	l.atk_cd = maxf(0, l.atk_cd - delta)
	l.hurt_t = maxf(0, l.hurt_t - delta)
	l.pose_t -= delta
	l.mana = minf(100, l.mana + delta * 3.2)
	var no_chao := l.position.y >= CHAO - 1
	l.defendendo = bool(ent.defesa) and no_chao
	l.escudo.visible = l.defendendo
	l.carregando = bool(ent.carregar) and no_chao and not l.defendendo
	l.aura.emitting = l.carregando
	if l.carregando:
		l.mana = minf(100, l.mana + delta * 26)
		if rng.randf() < delta * 2:
			tocar("carregar", 0.35)
	var mov := 0
	if ent.esq: mov -= 1
	if ent.dir: mov += 1
	if l.dash_t > 0:
		l.dash_t -= delta
		l.position.x += l.dash_dir * 950.0 * delta
		if rng.randf() < 0.7:
			particulas(l.position + Vector2(0, -90), l.cor, 2, 60)
	elif mov != 0 and not l.defendendo and not l.carregando and l.hurt_t <= 0:
		l.dir = mov
		l.position.x += mov * l.vel * delta
		if no_chao and l.pose_t <= 0:
			l.set_pose(1 if l.pose != 1 else 2)
			l.pose_t = 0.16
	elif no_chao and l.hurt_t <= 0 and l.pose_t <= 0:
		l.set_pose(6 if l.hurt_t > 0 else 0)
	if ent.pulo and not l.get_meta("pulo_segurado", false):
		if no_chao:
			l.vy = -880
			l.pulos = 1
			tocar("pulo", 0.6)
		elif l.pulos < 2:
			l.vy = -760
			l.pulos = 2
			particulas(l.position + Vector2(0, -30), Color(0.8, 0.9, 1), 10, 120)
			tocar("pulo", 0.6)
	l.set_meta("pulo_segurado", bool(ent.pulo))
	# gravidade
	if l.position.y < CHAO or l.vy < 0:
		l.vy += 2200.0 * delta
		l.position.y += l.vy * delta
		if l.position.y >= CHAO:
			l.position.y = CHAO
			l.vy = 0
			l.pulos = 0
		elif l.hurt_t <= 0:
			l.set_pose(3)
	l.position.x = clampf(l.position.x, 70, 1210)
	# ações (borda de subida)
	acao_borda(l, alvo, ent, "atq", func() -> void: atacar(l, alvo, false))
	acao_borda(l, alvo, ent, "pesado", func() -> void: atacar(l, alvo, true))
	acao_borda(l, alvo, ent, "dash", func() -> void: dash(l, alvo))
	acao_borda(l, alvo, ent, "esp1", func() -> void: especial(l, alvo, 0))
	acao_borda(l, alvo, ent, "esp2", func() -> void: especial(l, alvo, 1))
	acao_borda(l, alvo, ent, "ult", func() -> void: ultimate(l, alvo))
	if l.eh_jogador:
		acao_borda(l, alvo, ent, "tag", func() -> void: trocar(0))
	if l.hurt_t > 0:
		l.set_pose(6)
	elif l.pose_t <= 0 and no_chao and mov == 0:
		l.set_pose(0)
	l.sprite.flip_h = l.dir < 0

func acao_borda(l: Lutador, _alvo: Lutador, ent: Dictionary, chave: String, fn: Callable) -> void:
	var agora := bool(ent.get(chave, false))
	var antes := bool(l.get_meta("b_" + chave, false))
	l.set_meta("b_" + chave, agora)
	if agora and not antes:
		fn.call()

func dash(l: Lutador, alvo: Lutador) -> void:
	if l.atk_cd > 0:
		return
	l.atk_cd = 0.45
	l.dash_t = 0.22
	# perseguição: dash em direção ao oponente se estiver longe
	l.dash_dir = signi(int(alvo.position.x - l.position.x)) if absf(alvo.position.x - l.position.x) > 240 else l.dir
	if l.dash_dir == 0:
		l.dash_dir = l.dir
	l.dir = l.dash_dir
	tocar("dash", 0.7)

func atacar(l: Lutador, alvo: Lutador, pesado: bool) -> void:
	if l.atk_cd > 0 or l.defendendo or l.carregando or not l.vivo:
		return
	l.atk_cd = 0.62 if pesado else 0.34
	l.set_pose(4)
	l.pose_t = 0.22
	tocar("grito", 0.45)
	var dist := absf(alvo.position.x - l.position.x)
	var alcance := 175.0 if pesado else 150.0
	if dist <= alcance and absf(alvo.position.y - l.position.y) < 150:
		var dano := l.poder * (1.05 if pesado else 0.55) * rng.randf_range(0.9, 1.15)
		aplicar_dano(alvo, dano, l, 260.0 if pesado else 120.0)
	else:
		# golpe de varinha à distância curta vira faísca
		particulas(l.position + Vector2(l.dir * 80, -120), l.cor, 5, 140)

func especial(l: Lutador, alvo: Lutador, idx: int) -> void:
	var custo := 30.0 if idx == 0 else 45.0
	if l.atk_cd > 0 or l.mana < custo or not l.vivo:
		return
	l.mana -= custo
	l.atk_cd = 0.55
	l.set_pose(5)
	l.pose_t = 0.3
	l.dir = 1 if alvo.position.x >= l.position.x else -1
	var nome_feitico: String = Dados.LUTADORES[l.id][8 + idx]
	anunciar(nome_feitico + "!", l.cor.lightened(0.3))
	tocar("feitico")
	lancar_projetil(l, alvo, l.magia * (0.85 if idx == 0 else 1.25), 760.0, 17.0, l.cor, nome_feitico)

func ultimate(l: Lutador, alvo: Lutador) -> void:
	if l.mana < 100 or estado_luta != "luta" or not l.vivo:
		return
	l.mana = 0
	l.set_pose(5)
	l.pose_t = 0.5
	estado_luta = "ult"
	ult_t = 1.25
	ult_pendente = {"atacante": l, "alvo": alvo}
	tocar("ultimate")
	shake = 7
	# cutscene de ultimate: retrato grande + nome
	var camada := Control.new()
	camada.name = "ult_camada"
	camada.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz_ui.add_child(camada)
	var faixa := ColorRect.new()
	faixa.position = Vector2(0, 250)
	faixa.size = Vector2(W, 220)
	faixa.color = Color(0.05, 0.03, 0.12, 0.88)
	camada.add_child(faixa)
	retrato(l.id, Vector2(120 if l.lado == 0 else 800, 190), 340, camada)
	rotulo(Dados.LUTADORES[l.id][10] + "!", 58, Color(1, 0.85, 0.35),
		Vector2(480 if l.lado == 0 else 60, 320), camada, 740)
	rotulo(l.nome, 30, Color.WHITE, Vector2(480 if l.lado == 0 else 60, 400), camada, 740)

func executar_ultimate() -> void:
	var camada := raiz_ui.get_node_or_null("ult_camada")
	if camada:
		camada.queue_free()
	estado_luta = "luta"
	var l: Lutador = ult_pendente.atacante
	var alvo: Lutador = ult_pendente.alvo
	if not is_instance_valid(l) or not is_instance_valid(alvo):
		return
	shake = 14
	lancar_projetil(l, alvo, l.magia * 2.6, 980.0, 42.0, l.cor.lightened(0.25), Dados.LUTADORES[l.id][10], true)
	particulas(l.position + Vector2(l.dir * 90, -130), l.cor, 40, 320)

func lancar_projetil(l: Lutador, alvo: Lutador, dano: float, velocidade: float, raio: float, cor: Color, nome_feitico := "", ult := false) -> void:
	var no := Node2D.new()
	var centro := l.position + Vector2(l.dir * 85, -135 * l.escala)
	no.position = centro
	var alvo_pos := alvo.position + Vector2(0, -110 * alvo.escala)
	var dirv := (alvo_pos - centro).normalized()
	if dirv == Vector2.ZERO:
		dirv = Vector2(l.dir, 0)
	var nucleo := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(Vector2(cos(a), sin(a)) * raio)
	nucleo.polygon = pts
	nucleo.color = cor.lightened(0.35)
	no.add_child(nucleo)
	var brilho := Polygon2D.new()
	brilho.polygon = pts
	brilho.scale = Vector2.ONE * 1.9
	brilho.color = Color(cor.r, cor.g, cor.b, 0.30)
	no.add_child(brilho)
	var rastro := CPUParticles2D.new()
	rastro.amount = 26
	rastro.lifetime = 0.4
	rastro.direction = -dirv
	rastro.spread = 24.0
	rastro.initial_velocity_min = 40.0
	rastro.initial_velocity_max = 110.0
	rastro.scale_amount_min = 3.0
	rastro.scale_amount_max = 7.0
	rastro.color = cor
	no.add_child(rastro)
	if nome_feitico.contains("Patrono") or nome_feitico.contains("Patronum"):
		var cervo := rotulo("🦌", 64, Color(0.85, 0.95, 1), Vector2(-32, -40), no)
		cervo.modulate.a = 0.95
	mundo.add_child(no)
	projeteis.append({"no": no, "vel": dirv * velocidade, "dano": dano, "lado": l.lado,
		"raio": raio, "cor": cor, "ult": ult, "vida": 2.2})

func atualizar_projeteis(delta: float) -> void:
	for i in range(projeteis.size() - 1, -1, -1):
		var p: Dictionary = projeteis[i]
		var no: Node2D = p.no
		if not is_instance_valid(no):
			projeteis.remove_at(i)
			continue
		no.position += p.vel * delta
		p.vida -= delta
		var alvo: Lutador = lutadores[1 - int(p.lado)]
		var acertou: bool = alvo.vivo and no.position.distance_to(alvo.position + Vector2(0, -110 * alvo.escala)) < p.raio + 52.0
		if acertou:
			aplicar_dano(alvo, p.dano, lutadores[int(p.lado)], 340.0 if p.ult else 170.0)
			particulas(no.position, p.cor, 34 if p.ult else 18, 300)
			no.queue_free()
			projeteis.remove_at(i)
		elif p.vida <= 0 or no.position.x < -80 or no.position.x > W + 80 or no.position.y > CHAO + 30:
			particulas(no.position, p.cor, 8, 160)
			no.queue_free()
			projeteis.remove_at(i)

func aplicar_dano(alvo: Lutador, dano: float, atacante: Lutador, empurrao: float) -> void:
	if not alvo.vivo or estado_luta == "ko":
		return
	if cfg_luta.modo == "treino" and alvo.lado == 1:
		dano = minf(dano, maxf(0.0, alvo.hp - 1.0))
	var defendido := alvo.defendendo
	if defendido:
		dano *= 0.18
		tocar("defesa", 0.8)
		particulas(alvo.position + Vector2(0, -110), Color(0.6, 0.9, 1), 12, 200)
	else:
		tocar("impacto", 0.85)
	alvo.hp = maxf(0, alvo.hp - dano)
	alvo.hurt_t = 0.28 if not defendido else 0.1
	alvo.position.x = clampf(alvo.position.x + atacante.dir * empurrao * 0.14, 70, 1210)
	atacante.mana = minf(100, atacante.mana + 5)
	alvo.mana = minf(100, alvo.mana + 4)
	combo[atacante.lado] += 1
	combo_t[atacante.lado] = 1.6
	flutuante(alvo.position + Vector2(-30, -215 * alvo.escala), "-%d" % int(dano),
		Color(0.7, 0.9, 1) if defendido else Color(1, 0.85, 0.35))
	shake = maxf(shake, 4.0)
	atualizar_hud()
	if alvo.hp <= 0:
		ko(alvo)

func flutuante(pos: Vector2, texto: String, cor: Color) -> void:
	var l := rotulo(texto, 34, cor, pos, mundo)
	flutuantes.append({"no": l, "vida": 0.85})

func atualizar_flutuantes(delta: float) -> void:
	for i in range(flutuantes.size() - 1, -1, -1):
		var f: Dictionary = flutuantes[i]
		f.vida -= delta
		f.no.position.y -= 85 * delta
		f.no.modulate.a = clampf(f.vida / 0.85, 0, 1)
		if f.vida <= 0:
			f.no.queue_free()
			flutuantes.remove_at(i)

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
	p.scale_amount_max = 7.0
	p.color = cor
	p.emitting = true
	mundo.add_child(p)
	var t := get_tree().create_timer(0.8)
	t.timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())

func assistencia(lado: int) -> void:
	if bancos[lado].is_empty() or estado_luta != "luta":
		return
	var aliado_id: String = bancos[lado][0]
	var dono: Lutador = lutadores[lado]
	var alvo: Lutador = lutadores[1 - lado]
	var fantasma := Sprite2D.new()
	fantasma.texture = tex("res://assets/sprites/" + aliado_id + ".png")
	fantasma.region_enabled = true
	fantasma.region_rect = Rect2(5 * 96, 0, 96, 128)
	fantasma.scale = Vector2.ONE * 1.4
	fantasma.modulate.a = 0.75
	fantasma.flip_h = lado == 1
	fantasma.position = dono.position + Vector2(-dono.dir * 95, -95)
	mundo.add_child(fantasma)
	anunciar("Assistência de %s!" % Dados.LUTADORES[aliado_id][0], Color(0.85, 0.95, 1))
	tocar("feitico", 0.7)
	var falso := Lutador.new()
	falso.id = aliado_id
	falso.lado = lado
	falso.dir = dono.dir
	falso.escala = 1.0
	falso.position = fantasma.position + Vector2(0, 95)
	falso.magia = float(Dados.LUTADORES[aliado_id][4])
	lancar_projetil(falso, alvo, falso.magia * 0.6, 720.0, 14.0, Dados.LUTADORES[aliado_id][7])
	var t := get_tree().create_timer(0.65)
	t.timeout.connect(func() -> void:
		if is_instance_valid(fantasma):
			fantasma.queue_free())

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
	particulas(atual.position + Vector2(0, -100), atual.cor, 26, 260)
	atual.queue_free()
	lutadores[lado] = novo
	anunciar("Vai, %s!" % novo.nome, Color(0.85, 0.95, 1))
	tocar("dash")
	# atualiza retrato/nome do HUD
	if lado == 0:
		hud.nome0.text = novo.nome
	else:
		hud.nome1.text = novo.nome
	atualizar_hud()

func ko(perdedor: Lutador) -> void:
	perdedor.vivo = false
	perdedor.set_pose(7)
	perdedor.aura.emitting = false
	estado_luta = "ko"
	ko_t = 1.5
	Engine.time_scale = 0.35
	anunciar("💥 K.O.! 💥", Color(1, 0.45, 0.35))
	tocar("ko")
	shake = 16
	particulas(perdedor.position + Vector2(0, -110), Color(1, 0.8, 0.4), 46, 380)

func apos_ko() -> void:
	Engine.time_scale = 1.0
	var perdedor: Lutador = lutadores[0] if not lutadores[0].vivo else lutadores[1]
	var lado := perdedor.lado
	if not bancos[lado].is_empty():
		var proximo_id: String = bancos[lado].pop_front()
		var novo := criar_lutador(proximo_id, lado, 330 if lado == 0 else 950)
		novo.mana = 40
		perdedor.queue_free()
		lutadores[lado] = novo
		if lado == 0:
			hud.nome0.text = novo.nome
		else:
			hud.nome1.text = novo.nome
		estado_luta = "intro"
		intro_t = 1.1
		anunciar("⚔️ LUTEM! ⚔️")
		atualizar_hud()
		return
	fim_da_luta(1 - lado)

func fim_por_tempo() -> void:
	var f0: float = lutadores[0].hp / lutadores[0].maxhp
	var f1: float = lutadores[1].hp / lutadores[1].maxhp
	anunciar("⏰ TEMPO!", Color(1, 0.9, 0.5))
	fim_da_luta(0 if f0 >= f1 else 1)

func fim_da_luta(vencedor_lado: int) -> void:
	estado_luta = "fim"
	Engine.time_scale = 1.0
	var venceu := vencedor_lado == 0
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
	painel_resultado(titulo, "+%d moedas 🪙  •  Saldo: %d" % [resultado_moedas, int(save.moedas)],
		[["🔁 Revanche", func() -> void: iniciar_luta()],
		 ["Seleção", func() -> void: mostrar_selecao()],
		 ["Menu", func() -> void: mostrar_menu()]])

func painel_resultado(titulo: String, texto: String, opcoes: Array) -> void:
	painel(Rect2(340, 190, 600, 330))
	rotulo(titulo, 48, Color(1, 0.85, 0.4), Vector2(340, 215), null, 600)
	rotulo(texto, 26, Color.WHITE, Vector2(370, 290), null, 540)
	for i in opcoes.size():
		botao(opcoes[i][0], Rect2(400 + i * 175, 420, 165, 64), opcoes[i][1],
			Color(0.55, 0.35, 0.1, 0.95) if i == 0 else Color(0.16, 0.12, 0.32, 0.95), 20)

# ---------- IA ----------
func controlar_ia(l: Lutador, alvo: Lutador, delta: float) -> void:
	var dif := int(cfg_luta.dificuldade)
	var ent := {"esq": false, "dir": false, "pulo": false, "atq": false, "pesado": false,
		"dash": false, "carregar": false, "esp1": false, "esp2": false, "ult": false,
		"defesa": false, "tag": false}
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
		elif adist > 420:
			l.ai_acao = ["aproximar", "aproximar", "dash", "esp1", "carregar"][rng.randi() % 5] if rng.randf() < agressao + 0.25 else "carregar"
		elif adist > 170:
			l.ai_acao = ["aproximar", "esp1", "esp2", "dash", "pulo"][rng.randi() % 5]
		else:
			l.ai_acao = ["atq", "atq", "pesado", "defesa", "recuar"][rng.randi() % 5]
		if alvo.atk_cd > 0.25 and adist < 260 and rng.randf() < [0.1, 0.3, 0.55, 0.8][dif]:
			l.ai_acao = "defesa"
	match l.ai_acao:
		"aproximar":
			ent.esq = dist < 0
			ent.dir = dist > 0
		"recuar":
			ent.esq = dist > 0
			ent.dir = dist < 0
			ent.carregar = adist > 320
		"carregar": ent.carregar = true
		"defesa": ent.defesa = true
		"pulo":
			ent.pulo = true
			ent.esq = dist < 0
			ent.dir = dist > 0
		"atq": ent.atq = true
		"pesado": ent.pesado = true
		"dash": ent.dash = true
		"esp1": ent.esp1 = true
		"esp2": ent.esp2 = true
		"ult": ent.ult = true
	controlar(l, alvo, ent, delta)
