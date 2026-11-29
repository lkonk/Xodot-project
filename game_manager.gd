extends Node3D

@export_range(1.0, 600.0) var segundos_dia := 65.0
@export_range(1.0, 600.0) var segundos_noite := 40.0
@export_range(1.0, 120.0) var preparo_lua := 15.0
@export_range(0.0, 1.0) var chance_lua := 0.40

enum Fase { DIA, NOITE, PREPARO, LUA, FIM }
const NOMES := ["Dia", "Noite", "O sino rachou", "Lua de Sangue"]
const CORES := [Color("#a9b7a7"), Color("#27394c"), Color("#843a43"), Color("#591f31")]
const SOL := [Color("#ffe3ad"), Color("#a9caff"), Color("#ffad89"), Color("#ff7069")]
const ENERGIA := [1.5, 0.45, 0.92, 0.72]
const VISTA := Vector3(14, 17, 14)

@onready var jogador = $Jogador
@onready var camera: Camera3D = $Camera3D
@onready var luz: DirectionalLight3D = $Sol
@onready var ambiente: Environment = $WorldEnvironment.environment
@onready var hud: Label = $Interface/HUD/Estado
@onready var tempo: ProgressBar = $Interface/HUD/Tempo
var fase := Fase.DIA
var dia := 1
var vida := 100.0
var restante := 0.0
var duracao := 0.0
var invulneravel := 0.0
var foco := Vector3.ZERO
var relogio := 0.0
var inimigos: Array[Node3D] = []
var sorte := RandomNumberGenerator.new()

func _ready() -> void:
	sorte.randomize()
	jogador.golpe.connect(_receber_golpe)
	$Interface/HUD/Reiniciar.pressed.connect(func(): get_tree().reload_current_scene())
	# O botão de reinício usa eventos GUI também no iOS.
	foco = jogador.position
	_ajustar_camera()
	get_viewport().size_changed.connect(_ajustar_camera)
	_entrar(Fase.DIA)
	_aparencia(1.0)

func _ajustar_camera() -> void:
	var tela := get_viewport().get_visible_rect().size
	camera.size = maxf(15.0, 15.0 * tela.y / maxf(tela.x, 1.0))
	camera.position = foco + VISTA
	camera.look_at(foco, Vector3.UP)

func _entrar(nova: Fase) -> void:
	fase = nova
	match fase:
		Fase.DIA: duracao = segundos_dia
		Fase.NOITE: duracao = segundos_noite
		Fase.PREPARO: duracao = preparo_lua
		Fase.LUA: duracao = segundos_noite * 2.0
	restante = duracao
	for alvo in inimigos:
		alvo.queue_free()
	inimigos.clear()
	if fase == Fase.NOITE:
		for i in range(mini(2 + dia, 12)):
			_invocar("Errante", i * TAU / mini(2 + dia, 12), 2 + dia / 5)
	elif fase == Fase.LUA:
		_invocar("Ceifador", PI, 9)
		_invocar("Matriarca", 0, 8)
	elif fase == Fase.DIA:
		vida = minf(100.0, vida + 15.0)
	print("Oakhaven · ", NOMES[fase], " · ", dia)
	_atualizar_hud()

func _invocar(tipo: String, angulo: float, resistencia: int) -> void:
	var alvo: Node3D = $Modelos.get_node(tipo).duplicate()
	add_child(alvo)
	alvo.visible = true
	alvo.position = Vector3(sin(angulo)*12, 0, cos(angulo)*12)
	alvo.set_meta("vida", resistencia)
	alvo.set_meta("tipo", tipo)
	inimigos.append(alvo)

func _atualizar_hud() -> void:
	hud.text = "%s %d  ·  Vida %d%%" % [NOMES[fase], dia, ceili(vida)]
	tempo.value = restante / duracao * 100.0

func _aparencia(peso: float) -> void:
	luz.light_color = luz.light_color.lerp(SOL[fase], peso)
	luz.light_energy = lerpf(luz.light_energy, ENERGIA[fase], peso)
	ambiente.fog_light_color = ambiente.fog_light_color.lerp(CORES[fase], peso)
	ambiente.background_color = ambiente.fog_light_color
	ambiente.ambient_light_color = ambiente.fog_light_color.lightened(0.25)
	ambiente.fog_density = lerpf(ambiente.fog_density, 0.012 if fase == Fase.DIA else 0.026, peso)

func _physics_process(delta: float) -> void:
	if fase == Fase.FIM:
		return
	relogio += delta
	foco = foco.lerp(jogador.position, 1.0-exp(-7.0*delta))
	camera.position = foco + VISTA
	_aparencia(1.0-exp(-delta*1.4))
	$Jogador/Corpo/Lanterna.light_energy = 1.35 + sin(relogio*9.0)*0.12
	invulneravel = maxf(0, invulneravel-delta)
	for alvo in inimigos:
		var rumo: Vector3 = jogador.position-alvo.position
		rumo.y = 0
		var distancia := rumo.length()
		var tipo: String = alvo.get_meta("tipo")
		if distancia > 0.95:
			var passo := 1.15 + dia*0.04 if tipo == "Errante" else 1.05
			alvo.position += rumo.normalized()*minf(distancia-0.95, passo*delta)
			alvo.rotation.y = atan2(rumo.x, rumo.z)
		if distancia < 1.5 and invulneravel <= 0.0:
			vida -= 6 if tipo == "Errante" else 12
			invulneravel = 1.0
			if vida <= 0:
				_terminar("O Vigia caiu")
				return
	restante = maxf(0.0, restante-delta)
	_atualizar_hud()
	if restante <= 0:
		match fase:
			Fase.DIA: _entrar(Fase.NOITE)
			Fase.NOITE:
				if dia < 12:
					dia += 1
					_entrar(Fase.DIA)
				elif sorte.randf() < chance_lua:
					dia = 13
					_entrar(Fase.PREPARO)
				else:
					_terminar("Oakhaven resistiu às doze noites")
			Fase.PREPARO: _entrar(Fase.LUA)
			Fase.LUA: _terminar("A peste tomou a vila")

func _receber_golpe(origem: Vector3, frente: Vector3) -> void:
	for i in range(inimigos.size()-1, -1, -1):
		var alvo := inimigos[i]
		var rumo := alvo.position - origem
		rumo.y = 0
		if rumo.length() > 2.7 or rumo.normalized().dot(frente) < -0.15:
			continue
		var pontos := int(alvo.get_meta("vida"))-1
		alvo.set_meta("vida", pontos)
		alvo.position += rumo.normalized()*0.65
		if pontos <= 0:
			inimigos.remove_at(i)
			alvo.queue_free()
	if fase == Fase.LUA and inimigos.is_empty():
		_terminar("Oakhaven foi purificada")

func _terminar(mensagem: String) -> void:
	fase = Fase.FIM
	jogador.ativo = false
	jogador.limpar_entrada()
	hud.text = mensagem
	tempo.visible = false
	$Interface/HUD/Ataque.hide()
	$Interface/HUD/Analogico.hide()
	$Interface/HUD/Reiniciar.show()

func _input(evento: InputEvent) -> void:
	if fase == Fase.FIM and evento is InputEventScreenTouch and evento.pressed:
		if $Interface/HUD/Reiniciar.get_global_rect().has_point(evento.position):
			get_tree().reload_current_scene()
