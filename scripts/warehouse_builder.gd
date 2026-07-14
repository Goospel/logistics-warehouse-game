class_name WarehouseBuilder
extends Node3D
## 절차적 창고 생성기.
## build()가 바닥 · 사방 벽 · 선반 랙(통로로 분리)을 코드로 만들고,
## 픽 슬롯 목록을 돌려준다. 3D 아트 파일 없이 도형만으로 구성한다.
##
## 반환하는 slot 딕셔너리 형태:
##   { "code": "A-01", "world_pos": Vector3, "shelf": StaticBody3D }
## world_pos 는 선반 상판 표면(아이템이 얹히는 지점)의 월드 좌표다.

const FLOOR_SIZE: float = 30.0        # 바닥 한 변 길이 (정사각)
const WALL_HEIGHT: float = 4.0
const WALL_THICKNESS: float = 0.5

const RACK_XS: Array = [-7.0, 0.0, 7.0]   # 랙 3열의 X 위치 (사이가 통로)
const RACK_LETTERS: Array = ["A", "B", "C"]
const BAYS_PER_RACK: int = 6              # 랙 하나에 들어가는 칸(베이) 수
const RACK_Z_START: float = -9.0
const RACK_Z_END: float = 9.0
const SHELF_HEIGHT: float = 1.0           # 선반 상판 높이 = 아이템이 놓이는 y
const SHELF_WIDTH: float = 1.4            # 랙의 X 폭
const RACK_COLOR: Color = Color(0.45, 0.42, 0.38)
const FLOOR_COLOR: Color = Color(0.22, 0.22, 0.25)
const WALL_COLOR: Color = Color(0.30, 0.32, 0.36)

## 창고를 짓고 슬롯 배열을 반환한다.
func build() -> Array:
	var slots: Array = []
	_build_floor()
	_build_walls()

	for r in RACK_LETTERS.size():
		var x: float = RACK_XS[r]
		var letter: String = RACK_LETTERS[r]
		var rack_len: float = RACK_Z_END - RACK_Z_START
		var mid_z: float = (RACK_Z_START + RACK_Z_END) * 0.5

		# 랙 몸체(긴 상자). 상판이 y = SHELF_HEIGHT 에 오도록 배치.
		var body: StaticBody3D = make_static_box(
			Vector3(SHELF_WIDTH, SHELF_HEIGHT, rack_len), RACK_COLOR
		)
		body.name = "Rack_%s" % letter
		body.position = Vector3(x, SHELF_HEIGHT * 0.5, mid_z)
		add_child(body)

		# 베이별 슬롯 좌표 계산 (상판 위).
		for b in BAYS_PER_RACK:
			var t: float = (float(b) + 0.5) / float(BAYS_PER_RACK)
			var z: float = lerpf(RACK_Z_START, RACK_Z_END, t)
			slots.append({
				"code": "%s-%02d" % [letter, b + 1],
				"world_pos": Vector3(x, SHELF_HEIGHT, z),
				"shelf": body,
			})

	return slots

# --- 바닥: PlaneMesh 시각 + 얇은 BoxShape3D 콜라이더 ---
func _build_floor() -> void:
	var body := StaticBody3D.new()
	body.name = "Floor"

	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(FLOOR_SIZE, FLOOR_SIZE)   # Vector2! 기본 FACE_Y = 수평 바닥
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = FLOOR_COLOR
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(FLOOR_SIZE, 0.2, FLOOR_SIZE)  # 얇은 슬래브 (평면은 두께가 없음)
	col.shape = box
	col.position = Vector3(0, -0.1, 0)               # 상단면이 y = 0
	body.add_child(col)

	add_child(body)

# --- 사방 벽 4장 ---
func _build_walls() -> void:
	var half: float = FLOOR_SIZE * 0.5
	var y: float = WALL_HEIGHT * 0.5
	var long_wall := Vector3(FLOOR_SIZE, WALL_HEIGHT, WALL_THICKNESS)
	var side_wall := Vector3(WALL_THICKNESS, WALL_HEIGHT, FLOOR_SIZE)

	var specs: Array = [
		[Vector3(0, y, -half), long_wall],   # 북
		[Vector3(0, y, half), long_wall],    # 남
		[Vector3(-half, y, 0), side_wall],   # 서
		[Vector3(half, y, 0), side_wall],    # 동
	]
	for i in specs.size():
		var spec: Array = specs[i]
		var w: StaticBody3D = make_static_box(spec[1], WALL_COLOR)
		w.name = "Wall_%d" % i
		w.position = spec[0]
		add_child(w)

# --- 재사용 헬퍼: 색 입힌 MeshInstance3D 상자 (충돌 없음) ---
static func make_colored_box(size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	return mi

# --- 재사용 헬퍼: 색 입힌 상자 + 동일 크기 BoxShape3D 콜라이더 ---
static func make_static_box(size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.add_child(make_colored_box(size, color))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	return body
