extends CharacterBody3D

signal golpe(origem: Vector3, frente: Vector3)

@export var velocidade := 5.4
@onready var modelo: Node3D = $Corpo
@onready var braco: Node3D = $Corpo/BracoDireito
@onready var base: Control = $"../Interface/HUD/Analogico"
@onready var alavanca: Polygon2D = $"../Interface/HUD/Analogico/Alavanca"
@onready var botao: Control = $"../Interface/HUD/Ataque"

const LIVRE := -1
const MOUSE := -2
var dedo := LIVRE
var dedo_ataque := LIVRE
var eixo := Vector2.ZERO
var recarga := 0.0
var animacao := 0.0
var passada := 0.0
var ativo := true

func _input(evento: InputEvent) -> void:
	if not ativo or not is_node_ready():
		return
	if evento is InputEventScreenTouch:
		_contato(evento.index, evento.position, evento.pressed and not evento.canceled)
	elif evento is InputEventScreenDrag and dedo == evento.index:
		_mover_analogico(evento.position)
	elif evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
		_contato(MOUSE, evento.position, evento.pressed)
	elif evento is InputEventMouseMotion and dedo == MOUSE:
		_mover_analogico(evento.position)
	elif evento is InputEventKey and evento.physical_keycode == KEY_SPACE and evento.pressed and not evento.echo:
		atacar()

func _contato(id: int, ponto: Vector2, pressionado: bool) -> void:
	if pressionado:
		if dedo == LIVRE and base.get_global_rect().has_point(ponto):
			dedo = id
			_mover_analogico(ponto)
		elif dedo_ataque == LIVRE and botao.get_global_rect().has_point(ponto):
			dedo_ataque = id
			atacar()
	else:
		if id == dedo:
			dedo = LIVRE
			_mover_analogico(base.get_global_rect().get_center())
		if id == dedo_ataque:
			dedo_ataque = LIVRE

func _mover_analogico(ponto: Vector2) -> void:
	var raio := base.size.x * 0.34
	eixo = ((ponto - base.get_global_rect().get_center()) / raio).limit_length()
	alavanca.position = base.size * 0.5 + eixo * raio

func _physics_process(delta: float) -> void:
	if not ativo:
		return
	recarga = maxf(0.0, recarga - delta)
	animacao = maxf(0.0, animacao - delta)
	var direita := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	var esquerda := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var baixo := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	var cima := Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	var entrada := (Vector2(int(direita)-int(esquerda), int(baixo)-int(cima)) + eixo).limit_length()
	var direcao := Vector3(entrada.x + entrada.y, 0, entrada.y - entrada.x) / sqrt(2.0)
	velocity.x = direcao.x * velocidade
	velocity.z = direcao.z * velocidade
	velocity.y = -0.6 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	position.x = clampf(position.x, -15.0, 15.0)
	position.z = clampf(position.z, -15.0, 15.0)
	if direcao.length_squared() > 0.015:
		modelo.rotation.y = atan2(direcao.x, direcao.z)
	passada += delta * entrada.length() * 10.0
	var balanco := sin(passada) * 0.48 * entrada.length()
	$Corpo/PernaDireita.rotation.x = balanco
	$Corpo/PernaEsquerda.rotation.x = -balanco
	braco.rotation.x = -balanco - sin(PI * animacao / 0.3) * 1.8
	if dedo_ataque != LIVRE or Input.is_physical_key_pressed(KEY_SPACE):
		atacar()

func atacar() -> void:
	if not ativo or recarga > 0.0:
		return
	recarga = 0.46
	animacao = 0.3
	golpe.emit(global_position, modelo.global_transform.basis.z)

func limpar_entrada() -> void:
	dedo = LIVRE
	dedo_ataque = LIVRE
	eixo = Vector2.ZERO
	if is_instance_valid(alavanca):
		alavanca.position = base.size * 0.5

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		limpar_entrada()
