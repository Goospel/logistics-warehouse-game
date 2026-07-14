extends Node3D
## 창고 피킹 v1 — 진입점.
## main.tscn 은 이 스크립트가 붙은 Node3D 하나뿐이고, 나머지 노드는 전부 여기서
## 코드로 조립한다. 시스템 간 결합은 시그널/직접참조로 최소화해 확장이 쉽도록 한다.
##
## 조립 순서:
##   1) 조명/환경(어둡지 않게)  2) 창고+아이템  3) OrderManager
##   4) HUD  5) 시그널 연결  6) 플레이어  7) 출고대  8) 첫 주문 발행
##
## 배치(대략): 랙 3열(A/B/C) x=-7/0/7, 통로가 사이. 플레이어는 A-B 통로 입구에서
## 시작(-Z 방향으로 창고를 바라봄), 출고대는 입구 근처 B-C 쪽.

const PLAYER_SPAWN: Vector3 = Vector3(-3.5, 0.1, 12.0)
const DROPZONE_POS: Vector3 = Vector3(3.5, 0.0, 12.0)
const STOCK_PER_SLOT: int = 3   # 슬롯마다 채워둘 재고

var warehouse: WarehouseBuilder
var order_manager: OrderManager
var hud: Hud
var player: Player
var dropzone: Node3D

var _items: Array = []   # 스폰된 PickableItem 목록(참조 보관)

func _ready() -> void:
	_build_environment()
	var placements := _build_warehouse_and_items()
	_create_order_manager(placements)
	_create_hud()
	_wire_signals()
	_create_player()
	_create_dropzone()
	player.dropzone = dropzone
	# 첫 주문은 HUD 연결 뒤에 발행해야 첫 order_changed 를 HUD 가 받는다.
	order_manager.new_order()

# --- 1) 조명 + 환경 (씬이 검게 보이지 않도록 빛+주변광) ---
func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)   # 아래로 비춤(-Z 로 진행)
	sun.shadow_enabled = true
	sun.light_energy = 1.1
	add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.5

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

# --- 2) 창고 짓기 + 슬롯마다 아이템 얹기. placements 반환 ---
func _build_warehouse_and_items() -> Array:
	warehouse = WarehouseBuilder.new()
	warehouse.name = "Warehouse"
	add_child(warehouse)
	var slots := warehouse.build()

	var placements: Array = []
	var catalog := OrderManager.CATALOG
	for i in slots.size():
		var slot: Dictionary = slots[i]
		var cat: Dictionary = catalog[i % catalog.size()]

		var item := PickableItem.new()
		item.setup(cat["id"], cat["name"], cat["color"], slot["code"], STOCK_PER_SLOT)
		add_child(item)   # _ready 실행(시각/충돌 생성)
		# 상판 표면 위로 박스 절반만큼 올려 얹는다.
		var p: Vector3 = slot["world_pos"]
		item.global_position = Vector3(p.x, p.y + PickableItem.HALF_HEIGHT, p.z)
		_items.append(item)

		placements.append({
			"node": item,
			"item_id": cat["id"],
			"name": cat["name"],
			"location_code": slot["code"],
			"color": cat["color"],
		})
	return placements

# --- 3) 주문 매니저 ---
func _create_order_manager(placements: Array) -> void:
	order_manager = OrderManager.new()
	order_manager.name = "OrderManager"
	add_child(order_manager)
	order_manager.configure(placements)

# --- 4) HUD ---
func _create_hud() -> void:
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)

# --- 5) 시그널 연결 (OrderManager → HUD) ---
func _wire_signals() -> void:
	order_manager.order_changed.connect(hud.set_order_lines)
	order_manager.all_state.connect(hud.show_toast)
	order_manager.order_completed.connect(hud._on_order_completed)
	order_manager.item_picked.connect(hud._on_item_picked)

# --- 6) 플레이어 ---
func _create_player() -> void:
	player = Player.new()
	player.name = "Player"
	player.order_manager = order_manager
	player.hud = hud
	add_child(player)                     # _ready 실행(카메라/캡슐/레이 생성)
	player.global_position = PLAYER_SPAWN  # 트리 진입 후 위치 지정

# --- 7) 출고대 (초록 패드 + 기둥 마커). 근접 판정용 노드 ---
func _create_dropzone() -> void:
	dropzone = Node3D.new()
	dropzone.name = "DropZone"
	add_child(dropzone)
	dropzone.global_position = DROPZONE_POS

	var pad := WarehouseBuilder.make_colored_box(Vector3(3.0, 0.06, 3.0), Color(0.20, 0.70, 0.30))
	pad.position = Vector3(0, 0.04, 0)
	dropzone.add_child(pad)

	var post := WarehouseBuilder.make_colored_box(Vector3(0.2, 2.0, 0.2), Color(0.10, 0.85, 0.45))
	post.position = Vector3(0, 1.0, 0)
	dropzone.add_child(post)
