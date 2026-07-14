class_name Hud
extends CanvasLayer
## 코드로만 만든 HUD. 3D 월드 위에 겹쳐 그린다(카메라 영향 없음).
## - 중앙 조준점(ColorRect)
## - 좌상단 주문 목록(Label, 여러 줄)
## - 하단중앙 상호작용 프롬프트(Label, 필요할 때만 표시)
## - 상단중앙 토스트(Label, 잠깐 떴다 사라짐)
##
## OrderManager 시그널과는 main.gd 에서 연결한다.
## 모든 텍스트는 한국어. 한글 렌더링을 위해 시스템 폰트(맑은 고딕 등)를 얹는다.

const TOAST_SECONDS: float = 2.6

var _root: Control
var _order_label: Label
var _prompt_label: Label
var _toast_label: Label
var _font: SystemFont
var _toast_timer: float = 0.0

func _ready() -> void:
	# 시스템 폰트: 한글이 있는 폰트를 우선 시도(윈도우 한글 환경 = 맑은 고딕).
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"Malgun Gothic", "Noto Sans CJK KR", "NanumGothic", "Gulim", "sans-serif"
	])
	_font.allow_system_fallback = true

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE   # HUD 가 게임 입력을 먹지 않도록
	add_child(_root)

	_build_crosshair()
	_build_order_label()
	_build_prompt_label()
	_build_toast_label()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false

# --- 구성 요소 ---

func _build_crosshair() -> void:
	var cross := ColorRect.new()
	cross.color = Color(1, 1, 1, 0.85)
	cross.custom_minimum_size = Vector2(4, 4)
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(cross)

func _build_order_label() -> void:
	_order_label = _make_label(20, Color.WHITE)
	_order_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_order_label.position = Vector2(24, 24)
	_order_label.text = "주문 목록\n(대기 중)"
	_root.add_child(_order_label)

func _build_prompt_label() -> void:
	_prompt_label = _make_label(24, Color.WHITE)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	_prompt_label.offset_top -= 90
	_prompt_label.offset_bottom -= 90
	_prompt_label.visible = false
	_root.add_child(_prompt_label)

func _build_toast_label() -> void:
	_toast_label = _make_label(28, Color(1.0, 0.95, 0.5))
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_toast_label.offset_top += 40
	_toast_label.offset_bottom += 40
	_toast_label.visible = false
	_root.add_child(_toast_label)

## 공통 라벨 생성: 폰트/크기/색/검은 외곽선(밝은 배경에서도 잘 보이게).
func _make_label(font_size: int, font_color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

# --- 공개 API (main.gd / player.gd 가 호출) ---

## 주문 라인 배열로 좌상단 목록을 갱신.
func set_order_lines(lines: Array) -> void:
	var text := "주문 목록"
	if lines.is_empty():
		text += "\n(대기 중)"
	else:
		for line in lines:
			var mark: String = "[담음]" if line["done"] else "[    ]"
			text += "\n%s %s  %d/%d  @ %s" % [
				mark, line["name"], line["picked"], line["needed"], line["location_code"]
			]
	_order_label.text = text

## 하단 프롬프트 설정. 빈 문자열이면 숨김.
func set_prompt(text: String) -> void:
	if text == "":
		_prompt_label.visible = false
	else:
		_prompt_label.text = text
		_prompt_label.visible = true

## 상단 토스트를 잠깐 표시.
func show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.visible = true
	_toast_timer = TOAST_SECONDS

# --- OrderManager 시그널 핸들러 (main.gd 에서 connect) ---

func _on_order_completed(order_no: int) -> void:
	show_toast("주문 #%d 완료! 다음 주문을 준비합니다" % order_no)

func _on_item_picked(_item_id: String, remaining: int) -> void:
	if remaining > 0:
		show_toast("담았습니다 — 남은 품목 %d개" % remaining)
	else:
		show_toast("모두 담았습니다! 출고대(F)로 제출하세요")
