extends RefCounted
## Catálogo do grimório de Sumarius.
## Gera programaticamente 120 magias (8 categorias x 15), cada uma com
## requisito de desbloqueio e exclusividade de alinhamento.
## As 16 primeiras marcadas como "conjuravel" têm efeito real no jogo;
## as demais são entradas do grimório (desbloqueáveis e equipáveis como
## variação elemental do efeito base da categoria).

const CATEGORIAS := ["Ataque", "Defesa", "Cura", "Ilusão", "Invocação", "Controle de Área", "Mobilidade", "Supremo"]
const ELEMENTOS := ["Fogo", "Gelo", "Raio", "Luz", "Sombra", "Natureza", "Arcano", "Vento"]
const CORES := {
	"Fogo": Color(1.0, 0.45, 0.15),
	"Gelo": Color(0.55, 0.85, 1.0),
	"Raio": Color(1.0, 0.9, 0.35),
	"Luz": Color(1.0, 0.95, 0.75),
	"Sombra": Color(0.55, 0.3, 0.9),
	"Natureza": Color(0.4, 0.9, 0.45),
	"Arcano": Color(0.85, 0.45, 1.0),
	"Vento": Color(0.8, 1.0, 0.95),
}

# Nomes-base por categoria (15 cada = 120 magias). Nomes originais do jogo.
const NOMES := {
	"Ataque": ["Lança Ígnea", "Fragmento Glacial", "Arco Voltaico", "Dardo Radiante", "Garra Umbral", "Espinho Selvagem", "Seta Arcana", "Lâmina de Vento", "Bola de Brasas", "Estilhaço Polar", "Descarga Celeste", "Julgamento Solar", "Mordida do Vazio", "Chicote de Raízes", "Pulso Etéreo"],
	"Defesa": ["Muralha de Chamas", "Égide de Gelo", "Campo Estático", "Escudo da Aurora", "Véu Sombrio", "Casca de Carvalho", "Barreira Rúnica", "Redoma de Brisa", "Armadura de Cinzas", "Espelho Congelado", "Para-raios Vivo", "Manto Sagrado", "Pele de Obsidiana", "Muro de Espinhos", "Cúpula Prismática"],
	"Cura": ["Toque Restaurador", "Orvalho Vital", "Sopro Revigorante", "Bênção da Aurora", "Drenar Essência", "Seiva Curativa", "Restauração Arcana", "Brisa Medicinal", "Cauterizar Feridas", "Água da Fonte Fria", "Pulso Estimulante", "Luz Reparadora", "Pacto de Sangue", "Broto Renovador", "Transfusão Etérea"],
	"Ilusão": ["Miragem Ardente", "Reflexo Glacial", "Ecos Elétricos", "Duplo Radiante", "Sombra Gêmea", "Vulto da Mata", "Imagem Espelhada", "Voz do Vento", "Fumaça Enganadora", "Névoa Polar", "Faíscas Distratoras", "Aparição Sagrada", "Terror Ancestral", "Camuflagem Verde", "Labirinto Mental"],
	"Invocação": ["Espírito da Brasa", "Lobo de Gelo", "Falcão Voltaico", "Guardião Radiante", "Servo Umbral", "Enxame Selvagem", "Golem Rúnico", "Elemental da Brisa", "Salamandra Menor", "Urso Polar Etéreo", "Serpente de Raios", "Sentinela da Aurora", "Cão do Abismo", "Dríade Combatente", "Familiar Arcano"],
	"Controle de Área": ["Chuva de Meteoros Menores", "Tempestade de Granizo", "Círculo Voltaico", "Nova Radiante", "Eclipse Local", "Floresta Instantânea", "Vórtice Arcano", "Furacão Contido", "Mar de Lava", "Congelamento Total", "Rede de Raios", "Domínio da Aurora", "Zona do Vazio", "Raízes Aprisionantes", "Singularidade Menor"],
	"Mobilidade": ["Passo Flamejante", "Deslize Glacial", "Salto Voltaico", "Asas da Aurora", "Passo Sombrio", "Corrida Selvagem", "Teleporte Curto", "Impulso de Vento", "Trilha de Brasas", "Patins de Gelo", "Relâmpago Pessoal", "Elevação Sagrada", "Fenda Umbral", "Salto de Raízes", "Dobra Etérea"],
	"Supremo": ["Coração de Vulcan", "Zero Absoluto", "Ira dos Céus", "Aurora Eterna", "Noite de Merlin", "Despertar da Floresta", "Colapso Arcano", "Olho da Tempestade", "Erupção Primordial", "Inverno Sem Fim", "Julgamento Final", "Sol Nascente", "Abismo Vivo", "Mãe Natureza", "Fim dos Tempos"],
}

static func catalogo() -> Array:
	var lista: Array = []
	var indice := 0
	for categoria in CATEGORIAS:
		var nomes: Array = NOMES[categoria]
		for i in nomes.size():
			var elemento: String = ELEMENTOS[(indice + i) % ELEMENTOS.size()]
			var alinhamento := "Neutro"
			if elemento == "Luz":
				alinhamento = "Luz"
			elif elemento == "Sombra":
				alinhamento = "Sombra"
			elif elemento == "Fogo" and categoria in ["Ataque", "Supremo", "Controle de Área"]:
				alinhamento = "Vulcan"
			var requisito := "nivel"
			match indice % 5:
				0:
					requisito = "nivel"
				1:
					requisito = "treino"
				2:
					requisito = "missao"
				3:
					requisito = "dominio"
				4:
					requisito = "honra"
			lista.append({
				"id": indice,
				"nome": nomes[i],
				"categoria": categoria,
				"elemento": elemento,
				"cor": CORES[elemento],
				"custo_mana": 8 + (indice % 7) * 4 + (18 if categoria == "Supremo" else 0),
				"cooldown": 0.6 + float(indice % 5) * 0.5 + (6.0 if categoria == "Supremo" else 0.0),
				"dano": 12 + (indice % 9) * 4 + (60 if categoria == "Supremo" else 0),
				"nivel_min": 1 + indice / 10,
				"requisito": requisito,
				"alinhamento": alinhamento,
				"conjuravel": indice < 16 or categoria == "Supremo",
			})
			indice += 1
	return lista

static func varinhas() -> Array:
	# Varinhas especiais: madeira + núcleo, desbloqueio por honra/cristais.
	return [
		{"nome": "Varinha de Carvalho e Crina", "madeira": "Carvalho", "nucleo": "Crina de corcel alado", "honra_min": -100, "cristais": 0, "bonus_dano": 1.0, "cor": Color(0.55, 0.38, 0.22)},
		{"nome": "Varinha de Salgueiro e Pena", "madeira": "Salgueiro", "nucleo": "Pena de fênix menor", "honra_min": -50, "cristais": 30, "bonus_dano": 1.12, "cor": Color(0.75, 0.6, 0.35)},
		{"nome": "Varinha de Ébano e Coração", "madeira": "Ébano", "nucleo": "Fibra de coração de dragão", "honra_min": -25, "cristais": 80, "bonus_dano": 1.25, "cor": Color(0.2, 0.15, 0.12)},
		{"nome": "Varinha de Teixo e Sombra", "madeira": "Teixo", "nucleo": "Essência de sombra ancestral", "honra_min": -100, "cristais": 150, "bonus_dano": 1.4, "cor": Color(0.35, 0.2, 0.45)},
		{"nome": "Varinha de Azevinho e Aurora", "madeira": "Azevinho", "nucleo": "Luz da primeira aurora", "honra_min": 50, "cristais": 150, "bonus_dano": 1.4, "cor": Color(0.95, 0.85, 0.55)},
		{"nome": "Varinha de Sabugueiro Real", "madeira": "Sabugueiro", "nucleo": "Núcleo de cristal de Sumarius", "honra_min": -100, "cristais": 400, "bonus_dano": 1.7, "cor": Color(0.9, 0.9, 0.95)},
	]

static func titulo_honra(honra: int) -> String:
	if honra >= 75:
		return "Arquimago da Luz"
	if honra >= -25:
		return "Conjurador de Vulcan"
	return "Merlin (Sombra Ancestral)"

static func multiplicador_honra(honra: int) -> float:
	# Extremos de alinhamento batem mais forte; o centro é equilibrado.
	return 1.0 + float(absi(honra)) / 200.0
