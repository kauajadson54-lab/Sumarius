class_name Dados
extends RefCounted
## Elenco, cenários e história do Sumarius 2D (jogo de fã, arte original).

# id: nome, vida, velocidade, poder, magia, escala, preço, cor, esp1, esp2, ultimate
# v3.5: equilíbrio revisado (chefes fortes mas justos; Harry Mestre da Morte o mais forte)
const LUTADORES := {
	"harry": ["Harry Potter", 520, 330, 52, 58, 1.0, 0, Color(0.85,0.25,0.3), "Expelliarmus", "Stupefy", "Expecto Patronum"],
	"ron": ["Ron Weasley", 545, 320, 52, 52, 1.0, 0, Color(0.95,0.55,0.2), "Slugulus Eructo", "Stupefy", "Xadrez de Bruxo"],
	"hermione": ["Hermione Granger", 505, 325, 48, 72, 1.0, 300, Color(0.75,0.45,0.85), "Petrificus Totalus", "Incendio", "Tempestade de Livros"],
	"ginny": ["Ginny Weasley", 500, 345, 55, 56, 1.0, 350, Color(0.95,0.4,0.25), "Bat-Bogey Hex", "Reducto", "Fúria da Fênix"],
	"luna": ["Luna Lovegood", 495, 340, 48, 66, 1.0, 400, Color(0.55,0.75,1.0), "Confundo", "Glacius", "Nargles Dançantes"],
	"neville": ["Neville Longbottom", 585, 306, 55, 52, 1.02, 400, Color(0.4,0.8,0.45), "Herbivicus", "Diffindo", "Espada de Gryffindor"],
	"draco": ["Draco Malfoy", 510, 340, 53, 60, 1.0, 500, Color(0.3,0.75,0.5), "Serpensortia", "Sectumsempra", "Fogo Maldito"],
	"cedric": ["Cedric Diggory", 530, 350, 54, 58, 1.0, 550, Color(0.95,0.8,0.3), "Lumos Maxima", "Stupefy", "Brilho do Campeão"],
	"fred": ["Fred Weasley", 505, 355, 56, 54, 1.0, 600, Color(0.95,0.6,0.25), "Fogos de Artifício", "Bombarda", "Dragão de Fogo Weasley"],
	"george": ["George Weasley", 505, 355, 56, 54, 1.0, 600, Color(0.9,0.5,0.3), "Pântano Portátil", "Bombarda", "Caos das Gemialidades"],
	"dobby": ["Dobby", 465, 415, 48, 70, 0.68, 700, Color(0.85,0.8,0.65), "Estalo de Dedos", "Levioso", "Liberdade de Dobby"],
	"sirius": ["Sirius Black", 560, 345, 60, 62, 1.03, 900, Color(0.6,0.6,0.7), "Confringo", "Stupefy", "Almofadinhas Ataca"],
	"lupin": ["Remus Lupin", 550, 340, 58, 64, 1.02, 900, Color(0.75,0.65,0.45), "Riddikulus", "Expulso", "Luar do Lobisomem"],
	"mcgonagall": ["Minerva McGonagall", 570, 320, 58, 76, 1.02, 1100, Color(0.25,0.7,0.45), "Transfiguração", "Piertotum Locomotor", "Exército de Estátuas"],
	"hagrid": ["Rúbeo Hagrid", 765, 272, 66, 44, 1.38, 1200, Color(0.7,0.5,0.3), "Guarda-Chuva Rosa", "Cabeçada de Gigante", "Canino, o Cão"],
	"moody": ["Alastor Moody", 590, 310, 62, 68, 1.03, 1300, Color(0.55,0.75,0.9), "Vigilância Constante", "Incarcerous", "Olho Mágico Total"],
	"umbridge": ["Dolores Umbridge", 525, 312, 52, 66, 0.95, 1300, Color(0.98,0.6,0.8), "Decreto Educacional", "Incarcerous", "Centauros Furiosos"],
	"lucius": ["Lucius Malfoy", 550, 330, 60, 68, 1.03, 1500, Color(0.35,0.8,0.55), "Bengala Serpente", "Crucio", "Marca Negra"],
	"bellatrix": ["Bellatrix Lestrange", 555, 348, 64, 72, 1.0, 1800, Color(0.65,0.3,0.85), "Crucio", "Sectumsempra", "Avada Kedavra"],
	"snape": ["Severus Snape", 580, 335, 64, 80, 1.03, 2000, Color(0.35,0.65,0.45), "Sectumsempra", "Legilimens", "Sempre (Patrono Corça)"],
	"tom": ["Tom Riddle Jovem", 555, 355, 62, 80, 1.0, 2400, Color(0.3,0.85,0.55), "Basilisco Chamado", "Crucio", "Diário Amaldiçoado"],
	"albus_jovem": ["Dumbledore Jovem", 590, 342, 64, 85, 1.04, 2800, Color(0.55,0.45,0.95), "Chamas Azuis", "Transfiguração Maior", "Fênix de Fogo"],
	"dumbledore": ["Alvo Dumbledore", 625, 322, 66, 91, 1.06, 3500, Color(0.6,0.5,1.0), "Fogo de Fawkes", "Esfera de Água", "Luz da Varinha das Varinhas"],
	"voldemort": ["Lord Voldemort", 610, 350, 68, 92, 1.05, 4000, Color(0.4,0.95,0.5), "Crucio", "Fogo Maldito", "Avada Kedavra"],
	"harry_mestre": ["Harry, Mestre da Morte", 645, 372, 70, 90, 1.04, 6000, Color(1.0,0.85,0.35), "Expelliarmus Supremo", "Patrono Gigante", "Relíquias da Morte"],
}
const ORDEM := ["harry","ron","hermione","ginny","luna","neville","draco","cedric","fred","george","dobby","sirius","lupin","mcgonagall","hagrid","moody","umbridge","lucius","bellatrix","snape","tom","albus_jovem","dumbledore","voldemort","harry_mestre"]

const CENARIOS := {
	"patio": "Pátio de Hogwarts", "salao": "Salão Principal", "floresta": "Floresta Proibida",
	"quadribol": "Campo de Quadribol", "hogsmeade": "Hogsmeade", "camara": "Câmara Secreta",
	"ministerio": "Ministério da Magia", "lago": "Lago Negro à Noite",
}

# capítulos: título, cenário, oponente, falas antes [[quem, texto]...], falas depois
const HISTORIA := [
	["Cap. 1 — O Desafio no Pátio", "patio", "draco",
	 [["harry","Draco, não precisamos resolver tudo em duelo..."],["draco","Com medo, Potter? O pátio inteiro está olhando."],["harry","Então que vença o melhor bruxo. Varinhas a postos!"]],
	 [["draco","Isso não acabou, Potter..."],["harry","Nunca acaba, Draco. Mas hoje eu venci."]]],
	["Cap. 2 — Aulas na Floresta", "floresta", "luna",
	 [["luna","Os nargles disseram que você viria treinar aqui, Harry."],["harry","Treino amigável, Luna. Sem machucar ninguém."],["luna","Amigável... mas vou dar o meu melhor!"]],
	 [["luna","Foi divertido. Os nargles aplaudiram."],["harry","Você é mais forte do que parece, Luna."]]],
	["Cap. 3 — Neve em Hogsmeade", "hogsmeade", "bellatrix",
	 [["bellatrix","Ora, ora... o menino que sobreviveu, sozinho na neve."],["harry","Bellatrix! Não vou deixar você machucar ninguém aqui."],["bellatrix","Então tente me parar, querido!"]],
	 [["bellatrix","Impossível... eu, derrotada por uma criança?!"],["harry","Não sou mais criança."]]],
	["Cap. 4 — O Professor Misterioso", "camara", "snape",
	 [["snape","Potter. Sua arrogância continua maior que seu talento."],["harry","Professor Snape... por que sempre me odeia?"],["snape","Defenda-se. Mostre o que aprendeu."]],
	 [["snape","Hmph. Talvez haja esperança para você afinal."],["harry","Isso foi... um elogio, professor?"]]],
	["Cap. 5 — O Diretor", "salao", "dumbledore",
	 [["dumbledore","Harry, antes da batalha final, preciso ver se está pronto."],["harry","Professor Dumbledore, eu... não quero lutar com o senhor."],["dumbledore","Não tema. Um duelo de mestre e aluno, apenas."]],
	 [["dumbledore","Magnífico, Harry. Você está pronto."],["harry","Obrigado, professor. Não vou decepcionar."]]],
	["Cap. 6 — A Batalha Final", "lago", "voldemort",
	 [["voldemort","Harry Potter. O menino que sobreviveu... vem morrer."],["harry","Acabou, Tom. Hoje a luz vence a escuridão."],["voldemort","Avada Kedavra aguarda você!"]],
	 [["voldemort","Não... como pode..."],["harry","Porque eu nunca lutei sozinho. É o fim."]]],
]

# tipo de animação de entrada por personagem (padrão: "aparatar")
const ENTRADAS := {
	"harry": "vassoura", "ron": "vassoura", "ginny": "vassoura", "cedric": "vassoura",
	"fred": "vassoura", "george": "vassoura",
	"dumbledore": "fenix", "albus_jovem": "fenix",
	"voldemort": "fumaca_negra", "bellatrix": "fumaca_negra", "tom": "fumaca_negra",
	"lucius": "fumaca_negra",
	"hagrid": "salto", "dobby": "salto",
}

# frases [entrada, vitória] dos principais; resto usa FRASES_PADRAO
const FRASES := {
	"harry": ["Não vou recuar. Varinha a postos!", "A luz sempre vence no fim."],
	"ron": ["Eita... tá, eu consigo! Por Gryffindor!", "Viu só? Eu disse que conseguia!"],
	"hermione": ["Já li tudo sobre duelos. Vamos começar.", "Conhecimento é a melhor magia."],
	"ginny": ["Sai da frente, que eu sou rápida!", "Nem viu de onde veio, né?"],
	"luna": ["Os nargles disseram que hoje é um bom dia.", "Foi divertido. Os nargles aplaudiram."],
	"neville": ["Eu... eu não tenho mais medo!", "Isso foi por todos nós!"],
	"draco": ["Você vai se arrepender de me enfrentar.", "Como esperado de um Malfoy."],
	"cedric": ["Que vença o melhor, com honra.", "Um duelo justo. Obrigado."],
	"fred": ["Prepare-se para o espetáculo!", "E o público vai ao delírio!"],
	"george": ["Trouxe uns truques da loja...", "Gemialidades agradece a preferência!"],
	"dobby": ["Dobby veio ajudar Harry Potter!", "Dobby é um elfo livre e vitorioso!"],
	"sirius": ["Senti falta de uma boa briga!", "O Almofadinhas ainda morde!"],
	"lupin": ["Calma... respire... e duela.", "Controle é tudo, meu jovem."],
	"mcgonagall": ["Comportem-se. Ou enfrentem as consequências.", "Cinco pontos para Gryffindor."],
	"hagrid": ["Não devia ter mexido comigo!", "Isso aí! Ninguém mexe com meus amigos!"],
	"moody": ["VIGILÂNCIA CONSTANTE!", "Nunca baixe a guarda. Nunca."],
	"umbridge": ["Hem, hem. Ordem e disciplina!", "O Ministério aprova este resultado."],
	"lucius": ["Você sabe com quem está falando?", "A pureza sempre prevalece."],
	"bellatrix": ["Ora, ora... quer brincar comigo?", "HAHAHA! Que delícia!"],
	"snape": ["Sua arrogância será sua ruína.", "Hmph. Previsível."],
	"tom": ["Eu sou o futuro, e você é passado.", "A grandeza aguarda os poderosos."],
	"albus_jovem": ["O fogo azul sempre encontra o caminho.", "A chama não se apaga tão fácil."],
	"dumbledore": ["Não tema a escuridão, meu jovem.", "O amor é a magia mais poderosa."],
	"voldemort": ["Você ousa desafiar Lord Voldemort?", "Ninguém escapa da morte... ninguém."],
	"harry_mestre": ["Eu domino as Relíquias. E não tenho medo.", "Nem a morte me detém agora."],
}
const FRASES_PADRAO := ["Prepare-se para o duelo!", "A vitória é minha!"]
