class_name PickableItem
extends StaticBody3D
## 선반 위에 놓인 픽 대상 아이템.
## 코드로 색 상자(MeshInstance3D) + 충돌(CollisionShape3D)을 만든다.
## 물리 레이어 2("pickable")에 올려, 플레이어 상호작용 레이캐스트가
## 벽/바닥(레이어 1)과 구분해 걸러낼 수 있게 한다.

const BOX_SIZE: Vector3 = Vector3(0.5, 0.5, 0.5)
## 상판 위에 얹을 때 필요한 절반 높이 (main.gd 가 배치에 사용).
const HALF_HEIGHT: float = 0.25

var item_id: String = ""
var item_name: String = ""
var color: Color = Color.WHITE
var location_code: String = ""
var quantity: int = 1

var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _collision: CollisionShape3D

func _ready() -> void:
	add_to_group("pickable")
	collision_layer = 1 << 1   # 레이어 2 = 픽 대상
	collision_mask = 0         # 스스로는 아무것과도 충돌 판정하지 않음(선반 위 정적 배치)
	_build_visual()

func _build_visual() -> void:
	_mesh = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = BOX_SIZE
	_mesh.mesh = mesh
	_material = StandardMaterial3D.new()
	_material.albedo_color = color
	_mesh.material_override = _material
	add_child(_mesh)

	_collision = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = BOX_SIZE
	_collision.shape = shape
	add_child(_collision)

## 필드 일괄 설정. add_child(_ready) 이전에 호출해도 안전하다
## (색은 _build_visual 에서 self.color 로 반영됨).
func setup(p_id: String, p_name: String, p_color: Color, p_code: String, p_qty: int) -> void:
	item_id = p_id
	item_name = p_name
	color = p_color
	location_code = p_code
	quantity = p_qty
	if _material != null:
		_material.albedo_color = color

## HUD 프롬프트용 라벨. 예: "사과 @ A-01 (재고 3)"
func get_label() -> String:
	return "%s @ %s (재고 %d)" % [item_name, location_code, quantity]

## 바라볼 때 강조(발광). 벗어나면 off.
func highlight(on: bool) -> void:
	if _material == null:
		return
	if on:
		_material.emission_enabled = true
		_material.emission = color
		_material.emission_energy_multiplier = 0.7
	else:
		_material.emission_enabled = false

## 한 개 집기. 집힌 아이템 데이터를 반환하고 재고를 1 줄인다.
## 재고가 0이 되면 숨기고 충돌/그룹에서 제외한다(노드는 남겨 좌표 조회는 가능).
func pick() -> Dictionary:
	var data := {
		"item_id": item_id,
		"item_name": item_name,
		"location_code": location_code,
	}
	quantity = maxi(0, quantity - 1)
	if quantity <= 0:
		_deplete()
	return data

func _deplete() -> void:
	visible = false
	collision_layer = 0
	if _collision != null:
		_collision.disabled = true
	if is_in_group("pickable"):
		remove_from_group("pickable")
	highlight(false)
