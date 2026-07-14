class_name Player
extends CharacterBody3D
## 1인칭 플레이어 컨트롤러 (Godot 4.3+/4.4).
## _ready 에서 자식 노드를 코드로 만든다:
##   - Camera3D          (눈높이)
##   - CollisionShape3D  (CapsuleShape3D)
##   - RayCast3D         (카메라 자식, 정면 -Z ~2.5m, 상호작용용)
##
## 이동: Input.get_vector + basis / 중력 / 점프 / move_and_slide()
## 시선: _unhandled_input 의 마우스 이동 (시작 시 캡처, Esc 로 토글)
## 상호작용: 매 물리프레임 레이가 "pickable" 노드를 맞추면 프롬프트를 띄우고,
##           interact(E) 로 집기 → OrderManager.try_pick 로 반영.
## 제출: 출고대 근처에서 submit(F) → OrderManager.submit.
##
## 필요한 커스텀 액션: move_forward/back/left/right, jump, interact, submit.

# --- 튜닝값 ---
@export var move_speed: float = 5.0
@export var jump_velocity: float = 4.5
@export var mouse_sensitivity: float = 0.0025
@export var eye_height: float = 1.6
@export var body_radius: float = 0.4
@export var body_height: float = 1.8          # 캡슐 전체 높이 (>= 2*radius)
@export var interact_distance: float = 2.5     # 상호작용 레이 도달거리
@export var submit_distance: float = 3.0       # 출고대 제출 반경
@export var pitch_min_deg: float = -89.0
@export var pitch_max_deg: float = 89.0

# --- 외부 주입 (main.gd 가 설정, 시그널/그룹 대신 직접 참조) ---
var order_manager: OrderManager
var hud: Hud
var dropzone: Node3D

# --- 런타임 생성 자식 ---
var camera: Camera3D
var collision_shape: CollisionShape3D
var interact_ray: RayCast3D

var _current_target: PickableItem = null

func _ready() -> void:
	# 충돌 캡슐: 바닥에 발이 닿도록 위로 half 만큼 올림.
	var capsule := CapsuleShape3D.new()
	capsule.radius = body_radius
	capsule.height = body_height
	collision_shape = CollisionShape3D.new()
	collision_shape.shape = capsule
	collision_shape.position = Vector3(0, body_height * 0.5, 0)
	add_child(collision_shape)

	# 1인칭 카메라.
	camera = Camera3D.new()
	camera.position = Vector3(0, eye_height, 0)
	camera.current = true   # 유일한 카메라를 확실히 활성화(검은 화면 방지)
	add_child(camera)

	# 상호작용 레이(카메라 자식 → 시선을 그대로 따라감). 정면은 -Z.
	# 마스크: 레이어1(벽/선반) + 레이어2(픽대상). 벽에 막혀야 벽 뒤 아이템을 못 집는다.
	interact_ray = RayCast3D.new()
	interact_ray.target_position = Vector3(0, 0, -interact_distance)
	interact_ray.enabled = true
	interact_ray.collide_with_bodies = true
	interact_ray.collide_with_areas = false
	interact_ray.collision_mask = (1 << 0) | (1 << 1)
	camera.add_child(interact_ray)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	# 마우스 시선: yaw 는 몸통, pitch 는 카메라만.
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotate_x(-event.relative.y * mouse_sensitivity)
		camera.rotation.x = clampf(
			camera.rotation.x, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg)
		)

	# Esc 로 마우스 캡처 토글.
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = (
			Input.MOUSE_MODE_VISIBLE
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			else Input.MOUSE_MODE_CAPTURED
		)

func _physics_process(delta: float) -> void:
	_move(delta)
	_update_interaction()

# --- 이동 ---
func _move(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta   # 4.3+; 이미 아래 방향 벡터

	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction != Vector3.ZERO:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0, move_speed)
		velocity.z = move_toward(velocity.z, 0, move_speed)

	move_and_slide()   # Godot 4: 인자 없음. velocity 를 스스로 읽는다.

# --- 상호작용/제출 ---
func _update_interaction() -> void:
	var target := _pickable_under_ray()

	# 하이라이트 전환.
	if target != _current_target:
		if _current_target != null and is_instance_valid(_current_target):
			_current_target.highlight(false)
		_current_target = target
		if _current_target != null:
			_current_target.highlight(true)

	# 픽 대상이 있으면 담기 우선.
	if target != null:
		if hud != null:
			hud.set_prompt("[E] 담기 — %s" % target.get_label())
		if Input.is_action_just_pressed("interact"):
			_try_pick(target)
		return

	# 없으면 출고대 근접 확인.
	if _near_dropzone():
		if hud != null:
			var state: String = "완료" if _order_complete() else "미완료"
			hud.set_prompt("[F] 출고대에 제출 (%s)" % state)
		if Input.is_action_just_pressed("submit"):
			_try_submit()
		return

	if hud != null:
		hud.set_prompt("")

func _try_pick(item: PickableItem) -> void:
	if order_manager == null:
		return
	if order_manager.try_pick(item.item_id, item.location_code):
		item.pick()
		if item.quantity <= 0 and _current_target == item:
			_current_target = null
	elif hud != null:
		# 주문에 없거나(오픽) 이미 필요 수량을 다 담은 경우 모두 여기로 온다.
		hud.show_toast("지금 담을 수 없는 품목입니다 (주문에 없거나 이미 다 담음)")

func _try_submit() -> void:
	if order_manager != null:
		order_manager.submit()   # 내부에서 완료/미완료 처리 + 시그널 통지

func _order_complete() -> bool:
	return order_manager != null and order_manager.is_complete()

# 레이가 현재 맞추고 있는 "pickable" 노드(없으면 null).
func _pickable_under_ray() -> PickableItem:
	if interact_ray == null or not interact_ray.is_colliding():
		return null
	var collider: Object = interact_ray.get_collider()
	if collider == null:
		return null
	if collider is PickableItem:
		return collider as PickableItem
	# 충돌체가 자식일 경우 소유 아이템으로 승격.
	if collider is Node:
		var owner_node: Node = (collider as Node).owner
		if owner_node is PickableItem:
			return owner_node as PickableItem
	return null

func _near_dropzone() -> bool:
	if dropzone == null:
		return false
	var a := global_position
	var b := dropzone.global_position
	var dx := a.x - b.x
	var dz := a.z - b.z
	return (dx * dx + dz * dz) <= (submit_distance * submit_distance)
