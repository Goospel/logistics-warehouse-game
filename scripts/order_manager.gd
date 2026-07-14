class_name OrderManager
extends Node
## 주문(오더) 매니저.
## 창고에 실제로 배치된 아이템(placements)을 근거로 주문을 생성하고,
## 진행 상황을 추적하며, 변화가 있을 때마다 시그널로 통지한다.
## HUD 등 소비자는 시그널로만 연결되므로 새 시스템을 붙이기 쉽다.

## 주문 목록이 바뀔 때. lines = 화면 표시용 딕셔너리 배열
##   { name, location_code, needed, picked, done }
signal order_changed(lines: Array)
## 아이템 한 개를 성공적으로 담았을 때. remaining = 주문 전체 남은 수량 합
signal item_picked(item_id: String, remaining: int)
## 주문을 완료(제출)했을 때. order_no = 완료된 주문 번호
signal order_completed(order_no: int)
## 일반 상태 안내 문자열 (토스트로 표시)
signal all_state(text: String)

## 아이템 카탈로그(종류). id / name / color.
static var CATALOG: Array = [
	{"id": "apple", "name": "사과", "color": Color(0.85, 0.20, 0.20)},
	{"id": "milk", "name": "우유", "color": Color(0.95, 0.95, 0.98)},
	{"id": "banana", "name": "바나나", "color": Color(0.95, 0.85, 0.20)},
	{"id": "parcel", "name": "택배상자", "color": Color(0.72, 0.55, 0.35)},
	{"id": "soda", "name": "음료수", "color": Color(0.20, 0.55, 0.90)},
	{"id": "grape", "name": "포도", "color": Color(0.55, 0.30, 0.75)},
]

const MAX_LINES: int = 3     # 한 주문의 최대 라인 수
const MAX_QTY: int = 2       # 한 라인의 최대 요구 수량

# placements: [{ node: PickableItem, item_id, name, location_code, color }]
var _placements: Array = []
var _lines: Array = []       # 현재 주문 라인 [{ item_id, name, location_code, needed, picked }]
var _order_no: int = 0

## main.gd 가 배치를 알려준다.
func configure(placements: Array) -> void:
	_placements = placements

## 새 주문을 발행한다. 재고가 남은 위치들 중에서만 라인을 뽑는다(무한루프 방지).
func new_order() -> void:
	_order_no += 1
	_lines.clear()

	var pool: Array = _available_placements()
	pool.shuffle()
	var line_count: int = mini(MAX_LINES, pool.size())
	for i in line_count:
		var p: Dictionary = pool[i]
		var avail: int = _placement_stock(p)
		var needed: int = clampi(randi_range(1, MAX_QTY), 1, avail)
		_lines.append({
			"item_id": p["item_id"],
			"name": p["name"],
			"location_code": p["location_code"],
			"needed": needed,
			"picked": 0,
		})

	_emit_changed()
	all_state.emit("주문 #%d 발행 — 목록의 품목을 담아 출고대(F)로 가세요" % _order_no)

## 아이템 한 개를 담으려 시도. 미완료 라인과 (품목+로케이션)이 일치하면 수락.
func try_pick(item_id: String, location_code: String) -> bool:
	for line in _lines:
		if line["item_id"] == item_id and line["location_code"] == location_code and line["picked"] < line["needed"]:
			line["picked"] += 1
			_emit_changed()
			item_picked.emit(item_id, _remaining_total())
			return true
	return false

## 현재 주문의 모든 라인이 충족됐는가.
func is_complete() -> bool:
	if _lines.is_empty():
		return false
	for line in _lines:
		if line["picked"] < line["needed"]:
			return false
	return true

## 출고대 제출. 완료 상태면 주문을 완료하고 다음 주문을 발행한다.
func submit() -> bool:
	if is_complete():
		order_completed.emit(_order_no)
		new_order()
		return true
	all_state.emit("아직 담지 못한 품목이 있습니다")
	return false

## 현재 주문 번호(참고용).
func current_order_no() -> int:
	return _order_no

# --- 내부 ---

func _available_placements() -> Array:
	var out: Array = []
	for p in _placements:
		if _placement_stock(p) > 0:
			out.append(p)
	return out

func _placement_stock(p: Dictionary) -> int:
	var node = p.get("node")
	if node != null and is_instance_valid(node):
		return node.quantity
	return 0

func _remaining_total() -> int:
	var r: int = 0
	for line in _lines:
		r += int(line["needed"]) - int(line["picked"])
	return r

func _emit_changed() -> void:
	var display: Array = []
	for line in _lines:
		display.append({
			"name": line["name"],
			"location_code": line["location_code"],
			"needed": line["needed"],
			"picked": line["picked"],
			"done": line["picked"] >= line["needed"],
		})
	order_changed.emit(display)
