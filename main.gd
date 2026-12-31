extends Node2D
# Entrega Turbinada — v6 noite e chuva (Godot 4)
# Dia -> entardecer -> noite com chuva conforme os pontos sobem.
# Não precisa de nenhuma imagem.
# Controles: setas esquerda/direita, A/D, ou tocar/clicar na metade da tela.

const LARGURA := 540.0
const ALTURA := 960.0
const FAIXAS := [136.0, 270.0, 404.0]
const Y_JOGADOR := 800.0
const CORES_CARROS := [
	Color(0.85, 0.20, 0.20), Color(0.95, 0.55, 0.10),
	Color(0.55, 0.25, 0.80), Color(0.15, 0.70, 0.55),
	Color(0.90, 0.85, 0.20), Color(0.85, 0.85, 0.88),
]

const VANS := [
	{"nome": "Van Azul", "cor": Color(0.10, 0.45, 0.95), "preco": 0},
	{"nome": "Van Vermelha", "cor": Color(0.85, 0.20, 0.20), "preco": 30},
	{"nome": "Van Verde", "cor": Color(0.15, 0.70, 0.35), "preco": 60},
	{"nome": "Van Roxa", "cor": Color(0.55, 0.25, 0.80), "preco": 100},
	{"nome": "Van Dourada", "cor": Color(0.95, 0.75, 0.10), "preco": 200},
	{"nome": "VAN GOD", "cor": Color(0.98, 0.97, 0.92), "preco": 500},
]

var faixa := 1
var x_jogador := 270.0
var inclinacao := 0.0
var velocidade := 420.0
var rolagem := 0.0
var pontos := 0
var combustivel := 100.0
var estado := "menu"  # "menu", "jogando" ou "fim"
var recorde := 0
var novo_recorde := false
var moedas := 0
var moedas_partida := 0
var van_atual := 0
var vans_desbloqueadas: Array = [true, false, false, false, false, false]
var van_mostrada := 0
var tempo_spawn := 0.0
var tempo_cenario := 0.0

var itens: Array = []
var cenario: Array = []
var gotas: Array = []  # chuva: {x, y, velocidade}
var fase_atual := "dia"  # {"tipo": "arvore"/"casa"/"poste", "x": float, "y": float, "cor": Color}

var rotulo_pontos: Label
var rotulo_fim: Label
var rotulo_menu: Label
var rotulo_garagem: Label
var tocadores: Array = []
var som_encomenda: AudioStreamWAV
var som_combustivel: AudioStreamWAV
var som_batida: AudioStreamWAV
var som_faixa: AudioStreamWAV
var som_inicio: AudioStreamWAV


func _ready() -> void:
	randomize()
	_carregar_recorde()
	_preparar_sons()
	for i in 130:
		gotas.append({"x": randf_range(0.0, LARGURA), "y": randf_range(0.0, ALTURA), "v": randf_range(650.0, 950.0)})
	rotulo_pontos = Label.new()
	rotulo_pontos.position = Vector2(16, 10)
	rotulo_pontos.add_theme_font_size_override("font_size", 30)
	rotulo_pontos.add_theme_color_override("font_color", Color.WHITE)
	rotulo_pontos.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	rotulo_pontos.add_theme_constant_override("shadow_offset_x", 2)
	rotulo_pontos.add_theme_constant_override("shadow_offset_y", 2)
	add_child(rotulo_pontos)

	rotulo_fim = Label.new()
	rotulo_fim.position = Vector2(60, 315)
	rotulo_fim.size = Vector2(LARGURA - 120, 320)
	rotulo_fim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo_fim.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo_fim.add_theme_font_size_override("font_size", 34)
	rotulo_fim.add_theme_color_override("font_color", Color.WHITE)
	rotulo_fim.visible = false
	add_child(rotulo_fim)

	rotulo_menu = Label.new()
	rotulo_menu.position = Vector2(40, 225)
	rotulo_menu.size = Vector2(LARGURA - 80, 400)
	rotulo_menu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo_menu.add_theme_font_size_override("font_size", 32)
	rotulo_menu.add_theme_color_override("font_color", Color.WHITE)
	add_child(rotulo_menu)
	_atualizar_menu()

	rotulo_garagem = Label.new()
	rotulo_garagem.position = Vector2(40, 150)
	rotulo_garagem.size = Vector2(LARGURA - 80, 500)
	rotulo_garagem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo_garagem.add_theme_font_size_override("font_size", 32)
	rotulo_garagem.add_theme_color_override("font_color", Color.WHITE)
	rotulo_garagem.visible = false
	add_child(rotulo_garagem)


func _unhandled_input(event: InputEvent) -> void:
	if estado == "garagem":
		_input_garagem(event)
		return
	if estado == "menu" or estado == "fim":
		if event is InputEventKey and event.pressed and event.keycode == KEY_G:
			_abrir_garagem()
			return
		if event is InputEventMouseButton and event.pressed and event.position.y > 830.0:
			_abrir_garagem()
			return
	if estado != "jogando":
		if event is InputEventMouseButton and event.pressed:
			_reiniciar()
		if event is InputEventKey and event.pressed:
			_reiniciar()
		return
	var faixa_antes := faixa
	if event.is_action_pressed("ui_left"):
		faixa = maxi(0, faixa - 1)
	elif event.is_action_pressed("ui_right"):
		faixa = mini(2, faixa + 1)
	elif event is InputEventMouseButton and event.pressed:
		if event.position.x < LARGURA / 2.0:
			faixa = maxi(0, faixa - 1)
		else:
			faixa = mini(2, faixa + 1)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_A:
			faixa = maxi(0, faixa - 1)
		elif event.keycode == KEY_D:
			faixa = mini(2, faixa + 1)
	if faixa != faixa_antes:
		_tocar(som_faixa)


func _process(delta: float) -> void:
	if estado == "jogando":
		velocidade += delta * 6.0
		rolagem = fmod(rolagem + velocidade * delta, 120.0)
		var x_antigo := x_jogador
		x_jogador = lerpf(x_jogador, FAIXAS[faixa], delta * 10.0)
		inclinacao = lerpf(inclinacao, clampf((x_jogador - x_antigo) * 0.004, -0.12, 0.12), delta * 8.0)
		combustivel -= delta * 2.2
		if combustivel <= 0.0:
			_fim_de_jogo("Acabou o combustível!")

		tempo_spawn -= delta
		if tempo_spawn <= 0.0:
			tempo_spawn = randf_range(0.55, 0.95)
			_gerar_item()

		tempo_cenario -= delta
		if tempo_cenario <= 0.0:
			tempo_cenario = randf_range(0.25, 0.6)
			_gerar_cenario()

		var restantes: Array = []
		for item in itens:
			item["y"] += velocidade * delta
			if item["y"] > ALTURA + 80.0:
				continue
			var mesma_faixa: bool = absf(FAIXAS[item["faixa"]] - x_jogador) < 55.0
			var perto: bool = absf(item["y"] - Y_JOGADOR) < 75.0
			if mesma_faixa and perto:
				match item["tipo"]:
					"carro":
						_fim_de_jogo("Bateu!")
						restantes.append(item)
					"encomenda":
						pontos += 10
						moedas_partida += 1
						_tocar(som_encomenda)
					"combustivel":
						combustivel = minf(100.0, combustivel + 35.0)
						_tocar(som_combustivel)
				continue
			restantes.append(item)
		itens = restantes

		var cenario_restante: Array = []
		for obj in cenario:
			obj["y"] += velocidade * delta
			if obj["y"] < ALTURA + 90.0:
				cenario_restante.append(obj)
		cenario = cenario_restante

	if estado == "menu" or estado == "garagem":
		rolagem = fmod(rolagem + 140.0 * delta, 120.0)
	# Fase do dia conforme os pontos
	if pontos >= 200:
		fase_atual = "noite_chuva"
	elif pontos >= 100:
		fase_atual = "entardecer"
	else:
		fase_atual = "dia"
	# Chuva caindo
	if fase_atual == "noite_chuva" and estado == "jogando":
		for gota in gotas:
			gota["y"] += gota["v"] * delta
			gota["x"] -= 90.0 * delta
			if gota["y"] > ALTURA:
				gota["y"] = -20.0
				gota["x"] = randf_range(0.0, LARGURA + 80.0)
	var nome_fase := ""
	if fase_atual == "entardecer":
		nome_fase = "  Entardecer"
	elif fase_atual == "noite_chuva":
		nome_fase = "  Noite chuvosa"
	rotulo_pontos.text = "Pontos: %d%s" % [pontos, nome_fase]
	rotulo_pontos.visible = estado == "jogando" or estado == "fim"
	queue_redraw()


func _gerar_item() -> void:
	var sorteio := randf()
	var tipo := "carro"
	if sorteio > 0.85:
		tipo = "combustivel"
	elif sorteio > 0.55:
		tipo = "encomenda"
	itens.append({
		"tipo": tipo,
		"faixa": randi() % 3,
		"y": -80.0,
		"cor": CORES_CARROS[randi() % CORES_CARROS.size()],
	})


func _gerar_cenario() -> void:
	var lado_esquerdo := randf() < 0.5
	var x := randf_range(8.0, 48.0) if lado_esquerdo else randf_range(492.0, 532.0)
	var sorteio := randf()
	var tipo := "arvore"
	if sorteio > 0.82:
		tipo = "casa"
	elif sorteio > 0.68:
		tipo = "poste"
	elif sorteio > 0.40:
		tipo = "ipe_rosa"
	cenario.append({"tipo": tipo, "x": x, "y": -70.0})


func _fim_de_jogo(motivo: String) -> void:
	estado = "fim"
	_tocar(som_batida)
	novo_recorde = pontos > recorde
	if novo_recorde:
		recorde = pontos
		_salvar_recorde()
	moedas += moedas_partida
	_salvar_progresso()
	var texto := motivo + "\nPontos: %d\nRecorde: %d\nMoedas: +%d (total %d)" % [pontos, recorde, moedas_partida, moedas]
	if novo_recorde:
		texto += "\nNOVO RECORDE!"
	texto += "\n\nToque pra de novo\n\n[G] ou toque aqui\nembaixo: GARAGEM"
	rotulo_fim.text = texto
	rotulo_fim.visible = true


func _atualizar_menu() -> void:
	rotulo_menu.text = "ENTREGA\nTURBINADA\n\nRecorde: %d\nMoedas: %d\n\nDesvie dos carros,\npegue as encomendas\ne nao fique sem\ncombustivel!\n\nToque pra comecar\n\n[G] ou toque aqui\nembaixo: GARAGEM" % [recorde, moedas]


func _carregar_recorde() -> void:
	var arquivo := FileAccess.open("user://progresso.txt", FileAccess.READ)
	if arquivo:
		var linhas := arquivo.get_as_text().split("\n")
		arquivo.close()
		if linhas.size() >= 1:
			recorde = int(linhas[0])
		if linhas.size() >= 2:
			moedas = int(linhas[1])
		if linhas.size() >= 3:
			van_atual = clampi(int(linhas[2]), 0, VANS.size() - 1)
		if linhas.size() >= 4:
			for i in mini(linhas[3].length(), VANS.size()):
				vans_desbloqueadas[i] = linhas[3][i] == "1"
		return
	# Compatibilidade com a versao anterior (so recorde)
	var antigo := FileAccess.open("user://recorde.txt", FileAccess.READ)
	if antigo:
		recorde = int(antigo.get_as_text())
		antigo.close()


func _salvar_recorde() -> void:
	_salvar_progresso()


func _salvar_progresso() -> void:
	var desbloqueadas := ""
	for liberada in vans_desbloqueadas:
		desbloqueadas += "1" if liberada else "0"
	var arquivo := FileAccess.open("user://progresso.txt", FileAccess.WRITE)
	if arquivo:
		arquivo.store_string("%d\n%d\n%d\n%s" % [recorde, moedas, van_atual, desbloqueadas])
		arquivo.close()


func _abrir_garagem() -> void:
	estado = "garagem"
	van_mostrada = van_atual
	rotulo_menu.visible = false
	rotulo_fim.visible = false
	rotulo_garagem.visible = true
	_atualizar_garagem()
	_tocar(som_faixa)


func _fechar_garagem() -> void:
	estado = "menu"
	rotulo_garagem.visible = false
	rotulo_menu.visible = true
	_atualizar_menu()


func _atualizar_garagem() -> void:
	var van: Dictionary = VANS[van_mostrada]
	var situacao := ""
	if van_mostrada == van_atual:
		situacao = "USANDO AGORA"
	elif vans_desbloqueadas[van_mostrada]:
		situacao = "Desbloqueada!\nEnter ou toque no meio\npra usar"
	else:
		situacao = "Preco: %d moedas\nEnter ou toque no meio\npra comprar" % van["preco"]
	rotulo_garagem.text = "GARAGEM\n\nMoedas: %d\n\n\n\n\n\n%s\n\n%s\n\n< setas ou toque\nnas laterais >\n\n[G] ou toque embaixo\npra voltar" % [moedas, van["nome"], situacao]


func _input_garagem(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_G or event.keycode == KEY_ESCAPE:
			_fechar_garagem()
		elif event.keycode == KEY_LEFT or event.keycode == KEY_A:
			van_mostrada = maxi(0, van_mostrada - 1)
			_atualizar_garagem()
			_tocar(som_faixa)
		elif event.keycode == KEY_RIGHT or event.keycode == KEY_D:
			van_mostrada = mini(VANS.size() - 1, van_mostrada + 1)
			_atualizar_garagem()
			_tocar(som_faixa)
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			_comprar_ou_usar_van()
	elif event is InputEventMouseButton and event.pressed:
		if event.position.y > 830.0:
			_fechar_garagem()
		elif event.position.x < LARGURA * 0.33:
			van_mostrada = maxi(0, van_mostrada - 1)
			_atualizar_garagem()
			_tocar(som_faixa)
		elif event.position.x > LARGURA * 0.67:
			van_mostrada = mini(VANS.size() - 1, van_mostrada + 1)
			_atualizar_garagem()
			_tocar(som_faixa)
		else:
			_comprar_ou_usar_van()


func _comprar_ou_usar_van() -> void:
	if vans_desbloqueadas[van_mostrada]:
		van_atual = van_mostrada
		_salvar_progresso()
		_tocar(som_inicio)
	else:
		var preco: int = VANS[van_mostrada]["preco"]
		if moedas >= preco:
			moedas -= preco
			vans_desbloqueadas[van_mostrada] = true
			van_atual = van_mostrada
			_salvar_progresso()
			_tocar(som_combustivel)
		else:
			_tocar(som_batida)
	_atualizar_garagem()


func _reiniciar() -> void:
	_tocar(som_inicio)
	faixa = 1
	x_jogador = 270.0
	velocidade = 420.0
	pontos = 0
	moedas_partida = 0
	combustivel = 100.0
	itens.clear()
	estado = "jogando"
	rotulo_fim.visible = false
	rotulo_menu.visible = false
	rotulo_garagem.visible = false


func _preparar_sons() -> void:
	for i in 6:
		var tocador := AudioStreamPlayer.new()
		add_child(tocador)
		tocadores.append(tocador)
	som_encomenda = _gerar_tom([880.0, 1320.0], 0.09, 0.5)
	som_combustivel = _gerar_tom([520.0, 660.0, 880.0], 0.09, 0.5)
	som_faixa = _gerar_tom([300.0], 0.05, 0.25)
	som_inicio = _gerar_tom([660.0, 880.0, 1100.0], 0.08, 0.45)
	som_batida = _gerar_ruido(0.45, 0.7)


func _tocar(som: AudioStreamWAV) -> void:
	for tocador in tocadores:
		if not tocador.playing:
			tocador.stream = som
			tocador.play()
			return


func _gerar_tom(frequencias: Array, duracao_cada: float, volume: float) -> AudioStreamWAV:
	var taxa := 22050
	var total := int(taxa * duracao_cada * frequencias.size())
	var dados := PackedByteArray()
	dados.resize(total)
	for i in total:
		var indice_nota := mini(int(i / (taxa * duracao_cada)), frequencias.size() - 1)
		var frequencia: float = frequencias[indice_nota]
		var tempo_na_nota := fmod(float(i) / taxa, duracao_cada)
		var envelope := 1.0 - (tempo_na_nota / duracao_cada) * 0.7
		var amostra := sin(TAU * frequencia * float(i) / taxa) * volume * envelope
		dados[i] = int(clampf(128.0 + amostra * 127.0, 0.0, 255.0))
	var som := AudioStreamWAV.new()
	som.format = AudioStreamWAV.FORMAT_8_BITS
	som.mix_rate = taxa
	som.data = dados
	return som


func _gerar_ruido(duracao: float, volume: float) -> AudioStreamWAV:
	var taxa := 22050
	var total := int(taxa * duracao)
	var dados := PackedByteArray()
	dados.resize(total)
	var anterior := 0.0
	for i in total:
		var envelope := 1.0 - float(i) / float(total)
		anterior = lerpf(anterior, randf_range(-1.0, 1.0), 0.25)
		var grave := sin(TAU * 70.0 * float(i) / taxa) * 0.6
		var amostra := (anterior * 0.7 + grave) * volume * envelope
		dados[i] = int(clampf(128.0 + amostra * 127.0, 0.0, 255.0))
	var som := AudioStreamWAV.new()
	som.format = AudioStreamWAV.FORMAT_8_BITS
	som.mix_rate = taxa
	som.data = dados
	return som


func _draw() -> void:
	# Grama com faixas alternadas rolando
	draw_rect(Rect2(0, 0, LARGURA, ALTURA), Color(0.14, 0.48, 0.22))
	var y_grama := -120.0 + rolagem
	while y_grama < ALTURA:
		draw_rect(Rect2(0, y_grama, 70, 60), Color(0.17, 0.55, 0.26))
		draw_rect(Rect2(470, y_grama, 70, 60), Color(0.17, 0.55, 0.26))
		y_grama += 120.0

	# Cenário lateral
	for obj in cenario:
		_desenhar_cenario(obj["tipo"], obj["x"], obj["y"])

	# Asfalto
	draw_rect(Rect2(70, 0, 400, ALTURA), Color(0.18, 0.18, 0.20))
	# Meio-fio vermelho e branco rolando
	var y_fio := -80.0 + fmod(rolagem * 1.5, 80.0)
	var alterna := false
	while y_fio < ALTURA:
		var cor_fio := Color(0.85, 0.20, 0.20) if alterna else Color.WHITE
		draw_rect(Rect2(62, y_fio, 8, 40), cor_fio)
		draw_rect(Rect2(470, y_fio, 8, 40), cor_fio)
		y_fio += 40.0
		alterna = not alterna
	# Linhas tracejadas entre as faixas
	for x_linha in [203.0, 337.0]:
		var y := -120.0 + rolagem
		while y < ALTURA:
			draw_rect(Rect2(x_linha - 4, y, 8, 60), Color(1, 0.85, 0.2))
			y += 120.0

	# Itens
	for item in itens:
		var x: float = FAIXAS[item["faixa"]]
		var y: float = item["y"]
		match item["tipo"]:
			"carro":
				_desenhar_carro(x, y, item["cor"], false)
			"encomenda":
				_desenhar_encomenda(x, y)
			"combustivel":
				_desenhar_combustivel(x, y)

	# Jogador (van de entrega)
	_desenhar_carro(x_jogador, Y_JOGADOR, VANS[van_atual]["cor"], true, van_atual == VANS.size() - 1)

	# Clima: entardecer / noite com chuva
	if fase_atual == "entardecer" and estado == "jogando":
		draw_rect(Rect2(0, 0, LARGURA, ALTURA), Color(0.95, 0.45, 0.15, 0.18))
	elif fase_atual == "noite_chuva" and estado == "jogando":
		draw_rect(Rect2(0, 0, LARGURA, ALTURA), Color(0.04, 0.07, 0.22, 0.48))
		# Facho do farol da van
		draw_colored_polygon(PackedVector2Array([
			Vector2(x_jogador - 24, Y_JOGADOR - 52),
			Vector2(x_jogador + 24, Y_JOGADOR - 52),
			Vector2(x_jogador + 85, Y_JOGADOR - 330),
			Vector2(x_jogador - 85, Y_JOGADOR - 330),
		]), Color(1, 0.95, 0.65, 0.16))
		# Reflexo molhado sob a van
		draw_rect(Rect2(x_jogador - 30, Y_JOGADOR + 58, 60, 46), Color(1, 0.95, 0.65, 0.10))
		# Gotas de chuva
		for gota in gotas:
			draw_line(Vector2(gota["x"], gota["y"]), Vector2(gota["x"] - 5, gota["y"] + 22), Color(0.75, 0.85, 1, 0.55), 2.0)

	# HUD: barra de combustível
	draw_rect(Rect2(0, 0, LARGURA, 52), Color(0, 0, 0, 0.35))
	var largura_barra := 180.0
	var fracao := clampf(combustivel / 100.0, 0.0, 1.0)
	draw_rect(Rect2(330, 16, largura_barra, 20), Color(0, 0, 0, 0.5))
	var cor_barra := Color(0.25, 0.85, 0.35)
	if fracao < 0.25:
		cor_barra = Color(0.90, 0.25, 0.20)
	elif fracao < 0.5:
		cor_barra = Color(0.95, 0.75, 0.15)
	draw_rect(Rect2(332, 18, (largura_barra - 4.0) * fracao, 16), cor_barra)

	# Paineis de menu e fim de jogo
	if estado == "menu":
		draw_rect(Rect2(40, 190, LARGURA - 80, 660), Color(0, 0, 0, 0.75))
	elif estado == "garagem":
		draw_rect(Rect2(40, 110, LARGURA - 80, 720), Color(0, 0, 0, 0.80))
		_desenhar_carro(LARGURA / 2.0, 360.0, VANS[van_mostrada]["cor"], true, van_mostrada == VANS.size() - 1)
	elif estado == "fim":
		draw_rect(Rect2(40, 285, LARGURA - 80, 500), Color(0, 0, 0, 0.75))


func _desenhar_cenario(tipo: String, x: float, y: float) -> void:
	match tipo:
		"arvore":
			draw_circle(Vector2(x + 3, y + 5), 20, Color(0, 0, 0, 0.25))
			draw_circle(Vector2(x, y), 20, Color(0.10, 0.38, 0.16))
			draw_circle(Vector2(x - 7, y - 7), 13, Color(0.16, 0.52, 0.22))
			draw_circle(Vector2(x + 8, y + 4), 11, Color(0.13, 0.45, 0.19))
		"ipe_rosa":
			# Pe de ipe rosa florido
			draw_circle(Vector2(x + 3, y + 5), 21, Color(0, 0, 0, 0.25))
			draw_rect(Rect2(x - 3, y + 6, 6, 16), Color(0.35, 0.22, 0.14))
			draw_circle(Vector2(x, y), 21, Color(0.96, 0.55, 0.75))
			draw_circle(Vector2(x - 8, y - 8), 14, Color(1.0, 0.68, 0.85))
			draw_circle(Vector2(x + 9, y + 3), 12, Color(0.93, 0.45, 0.68))
			draw_circle(Vector2(x - 3, y + 9), 10, Color(1.0, 0.78, 0.90))
			# Petalas caindo
			draw_circle(Vector2(x - 14, y + 18), 3, Color(1.0, 0.72, 0.87, 0.85))
			draw_circle(Vector2(x + 12, y + 24), 3, Color(1.0, 0.72, 0.87, 0.70))
			draw_circle(Vector2(x + 2, y + 30), 2, Color(1.0, 0.80, 0.92, 0.60))
		"casa":
			draw_rect(Rect2(x - 24, y - 28, 48, 56), Color(0.92, 0.88, 0.80))
			draw_colored_polygon(
				PackedVector2Array([Vector2(x - 28, y - 28), Vector2(x + 28, y - 28), Vector2(x, y - 52)]),
				Color(0.75, 0.30, 0.20))
			draw_rect(Rect2(x - 7, y + 4, 14, 24), Color(0.45, 0.30, 0.18))
		"poste":
			draw_circle(Vector2(x, y), 7, Color(1, 0.95, 0.65))
			draw_circle(Vector2(x, y), 13, Color(1, 0.95, 0.65, 0.25))


func _desenhar_encomenda(x: float, y: float) -> void:
	draw_rect(Rect2(x - 22, y - 18, 48, 48), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(x - 24, y - 24, 48, 48), Color(0.85, 0.62, 0.30))
	draw_rect(Rect2(x - 24, y - 24, 48, 10), Color(0.92, 0.70, 0.38))
	draw_rect(Rect2(x - 4, y - 24, 8, 48), Color(0.55, 0.38, 0.16))
	draw_rect(Rect2(x - 24, y - 4, 48, 8), Color(0.55, 0.38, 0.16))


func _desenhar_combustivel(x: float, y: float) -> void:
	draw_rect(Rect2(x - 15, y - 20, 36, 52), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(x - 18, y - 26, 36, 52), Color(0.90, 0.25, 0.20))
	draw_rect(Rect2(x - 18, y - 26, 36, 10), Color(0.75, 0.18, 0.15))
	draw_rect(Rect2(x + 6, y - 34, 10, 10), Color(0.30, 0.30, 0.32))
	draw_rect(Rect2(x - 10, y - 8, 20, 20), Color.WHITE)
	draw_rect(Rect2(x - 6, y - 4, 12, 12), Color(0.90, 0.25, 0.20))


func _desenhar_carro(x: float, y: float, cor: Color, jogador: bool, god: bool = false) -> void:
	# Aura divina da VAN GOD
	if god:
		var pulso := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 180.0)
		draw_circle(Vector2(x, y), 86.0 * pulso, Color(1, 0.85, 0.25, 0.20))
		draw_circle(Vector2(x, y), 66.0 * pulso, Color(1, 0.90, 0.40, 0.25))
		# Asas
		for lado in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([
				Vector2(x + lado * 32.0, y - 18.0),
				Vector2(x + lado * 78.0, y - 52.0),
				Vector2(x + lado * 70.0, y - 6.0),
				Vector2(x + lado * 82.0, y + 16.0),
				Vector2(x + lado * 34.0, y + 22.0),
			]), Color(1, 1, 1, 0.92))
			draw_colored_polygon(PackedVector2Array([
				Vector2(x + lado * 34.0, y - 8.0),
				Vector2(x + lado * 64.0, y - 34.0),
				Vector2(x + lado * 58.0, y + 2.0),
				Vector2(x + lado * 36.0, y + 12.0),
			]), Color(1, 0.88, 0.45, 0.90))
	# Sombra
	draw_rect(Rect2(x - 30, y - 50, 68, 116), Color(0, 0, 0, 0.30))
	# Rodas
	for dx in [-40.0, 28.0]:
		for dy in [-48.0, 30.0]:
			draw_rect(Rect2(x + dx, y + dy, 12, 26), Color(0.08, 0.08, 0.08))
	# Carroceria com cantos arredondados (círculos + retângulo)
	draw_rect(Rect2(x - 34, y - 44, 68, 88), cor)
	draw_circle(Vector2(x - 20, y - 44), 14, cor)
	draw_circle(Vector2(x + 20, y - 44), 14, cor)
	draw_circle(Vector2(x - 20, y + 44), 14, cor)
	draw_circle(Vector2(x + 20, y + 44), 14, cor)
	# Brilho lateral
	draw_rect(Rect2(x - 34, y - 44, 10, 88), Color(1, 1, 1, 0.18))
	if jogador:
		# Baú da van com caixa desenhada
		draw_rect(Rect2(x - 28, y - 6, 56, 58), Color.WHITE)
		draw_rect(Rect2(x - 14, y + 8, 28, 28), Color(0.85, 0.62, 0.30))
		draw_rect(Rect2(x - 3, y + 8, 6, 28), Color(0.55, 0.38, 0.16))
		# Para-brisa
		draw_rect(Rect2(x - 26, y - 46, 52, 30), Color(0.65, 0.85, 1.0))
	else:
		# Vidros
		draw_rect(Rect2(x - 26, y - 34, 52, 26), Color(0.65, 0.85, 1.0))
		draw_rect(Rect2(x - 26, y + 16, 52, 20), Color(0.55, 0.75, 0.92))
		draw_rect(Rect2(x - 28, y - 6, 56, 20), cor.darkened(0.12))
	# Faróis
	draw_circle(Vector2(x - 22, y - 52), 6, Color(1, 0.95, 0.65))
	draw_circle(Vector2(x + 22, y - 52), 6, Color(1, 0.95, 0.65))
	# Lanternas
	draw_rect(Rect2(x - 30, y + 50, 14, 7), Color(0.90, 0.15, 0.15))
	draw_rect(Rect2(x + 16, y + 50, 14, 7), Color(0.90, 0.15, 0.15))
	if god:
		# Frisos dourados
		draw_rect(Rect2(x - 34, y - 10, 68, 6), Color(0.95, 0.75, 0.10))
		draw_rect(Rect2(x - 34, y + 44, 68, 6), Color(0.95, 0.75, 0.10))
		# Aureola flutuando
		var flutua := sin(Time.get_ticks_msec() / 260.0) * 4.0
		draw_arc(Vector2(x, y - 72.0 + flutua), 22.0, 0.0, TAU, 40, Color(1, 0.85, 0.20), 6.0)
		draw_arc(Vector2(x, y - 72.0 + flutua), 22.0, 0.0, TAU, 40, Color(1, 0.95, 0.55, 0.55), 11.0)
