# 아키텍처 — 물류창고 게임 v1

> 목적: 코드가 어떻게 조립되고 어떻게 통신하는지, 그리고 **새 시스템을 어떻게 끼워넣는지**를 한 곳에.
> 이 프로젝트의 최우선 원칙은 "시스템 추가가 쉬운 구조"다. 이 문서가 그 계약서다.
> 관련: [CLAUDE.md](../CLAUDE.md) · [plan.md](../plan.md)

---

## 1. 큰 그림 — 코드가 전부 조립한다

씬 파일은 `scenes/main.tscn` **하나뿐**이고, 그 안엔 스크립트만 붙은 빈 `Node3D`("Main")가 있다.
나머지 노드(조명·창고·아이템·플레이어·HUD·출고대)는 **전부 `main.gd`가 런타임에 코드로 만든다.**

```
scenes/main.tscn
└─ Main (Node3D)  ← main.gd
      │  _ready() 에서 아래를 순서대로 생성:
      ├─ DirectionalLight3D + WorldEnvironment   (조명/하늘)
      ├─ Warehouse (WarehouseBuilder)            → 바닥·벽·랙 + slot 목록 반환
      ├─ PickableItem × N                        (슬롯마다 색 박스)
      ├─ OrderManager (Node)                     (주문 생성/추적)
      ├─ Hud (CanvasLayer)                        (한글 HUD)
      ├─ Player (CharacterBody3D)                 → 카메라·충돌·레이 자식 생성
      └─ DropZone (Node3D)                        (출고대: 초록 패드+기둥)
```

**왜 이렇게?** 손으로 씬을 못 여는 환경에서 `.tscn` 텍스트 포맷 실수 리스크를 없애고, 모든 구조가
코드에 있어 diff·리뷰·이식이 쉽다. → **에디터에서 씬 트리를 손으로 짜지 않는다. 노드는 코드로.**

## 2. main.gd 조립 순서 (`_ready`)

순서에 의미가 있다. 특히 **HUD를 시그널에 연결한 "뒤"에 첫 주문을 발행**해야 첫 `order_changed`를 HUD가 받는다.

1. `_build_environment()` — 태양광 + 하늘/주변광 (씬이 검지 않게)
2. `_build_warehouse_and_items()` — `WarehouseBuilder.build()`로 슬롯을 받고, 슬롯마다 카탈로그를
   돌아가며 `PickableItem`을 얹음. `placements` 배열 반환
3. `_create_order_manager(placements)` — `OrderManager.configure(placements)`
4. `_create_hud()` — `Hud` 생성
5. `_wire_signals()` — OrderManager → HUD 연결 (아래 3절)
6. `_create_player()` — `Player`에 `order_manager`·`hud` 주입
7. `_create_dropzone()` — 출고대 생성 후 `player.dropzone` 주입
8. `order_manager.new_order()` — 첫 주문 발행

## 3. 통신 — 시그널 & 주입

시스템끼리 **직접 참조는 최소화**하고, 통지는 시그널로 한다. 직접 참조는 `main.gd`가 주입하는 것만.

**OrderManager → HUD (시그널, `_wire_signals`에서 연결):**

| 시그널 | 인자 | HUD 핸들러 | 뜻 |
|---|---|---|---|
| `order_changed` | `lines: Array` | `set_order_lines` | 주문 목록이 바뀜(발행·픽) |
| `item_picked` | `item_id, remaining` | `_on_item_picked` | 한 개 담음 |
| `order_completed` | `order_no` | `_on_order_completed` | 제출로 주문 완료 |
| `all_state` | `text` | `show_toast` | 일반 안내 문자열 |

**Player → OrderManager (직접 호출, main이 참조 주입):**

- `try_pick(item_id, location_code) -> bool` — 미완료 라인과 (품목+로케이션)이 맞으면 수락
- `submit() -> bool` — 완료 상태면 주문 완료 + 다음 주문 발행

**Player가 주입받는 참조**: `order_manager`, `hud`, `dropzone` (전부 `main.gd`가 세팅).

## 4. 데이터 모델 (딕셔너리 계약)

시스템 경계를 넘는 데이터는 딕셔너리로 오간다. 필드 이름이 계약이다.

- **slot** (`WarehouseBuilder.build()` 반환): `{ code: "A-01", world_pos: Vector3, shelf: StaticBody3D }`
- **placement** (`main` → `OrderManager.configure`): `{ node: PickableItem, item_id, name, location_code, color }`
- **order line** (OrderManager 내부): `{ item_id, name, location_code, needed, picked }`
- **display line** (`order_changed`로 HUD에 전달): `{ name, location_code, needed, picked, done }`
- **CATALOG** (`OrderManager.CATALOG`, static): `[{ id, name, color }, ...]` — 아이템 종류

## 5. 물리 레이어 규칙 (레이캐스트 픽의 핵심)

- **레이어 1**: 벽·바닥·랙(정적 지오메트리). 플레이어가 여기에 충돌(이동 막힘).
- **레이어 2**: `PickableItem`(픽 대상). 그룹 `"pickable"`.
- 플레이어 상호작용 레이 `collision_mask = 레이어1 | 레이어2` → 벽 뒤 아이템은 벽에 막혀 못 집음(의도).
- 픽 판정: 레이의 `get_collider()`가 `PickableItem`이면 `pick()`.

## 6. 창고 좌표 (감 잡기용)

- 바닥 30×30, 원점 중심. 벽은 ±15.
- 랙 3열: **A**(x=-7) · **B**(x=0) · **C**(x=7), 각 z=-9~9. 랙마다 6베이 → 슬롯 코드 `A-01`~`C-06`(총 18).
- 슬롯 아이템은 랙 상판(y=1.0) 위에. 플레이어 시작 (-3.5, 0.1, 12) 북향, 출고대 (3.5, 0, 12).

---

## 7. 🔌 새 시스템 끼워넣는 법 (이 프로젝트의 핵심 워크플로우)

**일반 절차:**

1. **새 스크립트** `scripts/<system>.gd` 생성. `extends Node`(로직) 또는 `Node3D`(월드에 존재).
   타입으로 참조될 거면 `class_name Xxx`.
2. **`main.gd` 조립에 추가** — `_ready`의 적절한 지점에서 인스턴스화하고 `main`이 참조를 보관.
3. **디커플** — 시스템은 자기 상태 변화를 `signal`로 emit. 소비자는 `main._wire_signals()`에서 connect.
   시스템 간 직접 참조가 꼭 필요하면 `main`이 주입(예: `player.order_manager = ...`).
4. **입력이 필요하면** `project.godot`의 `[input]`에 액션 추가 → `Input.is_action_just_pressed("...")`.
5. **지오메트리가 필요하면** `WarehouseBuilder.make_colored_box` / `make_static_box` 재사용.
6. **데이터 계약 확장** — placement/line 딕셔너리에 필드가 필요하면 4절 표를 함께 갱신.
7. **문서** — `plan.md` 체크박스, `changeLog.md` 한 줄.

### 예시 A — 오배송 페널티 + 점수 (거의 코드 안 건드리고 붙는 예)

- `scripts/score_manager.gd` (`extends Node`): `var score`, `signal score_changed(score)`.
- `OrderManager`가 이미 쏘는 `item_picked`(정픽) / `order_completed`(완료)를 ScoreManager에 connect해 가점.
- 오배송 감점: `OrderManager.try_pick`의 실패 분기(또는 `Player._try_pick`)에서 `signal wrong_pick(item_id)`를
  emit하도록 한 줄 추가 → ScoreManager에 connect해 감점.
- `Hud`에 점수 라벨 추가 + `score_changed` connect. `main`에서 ScoreManager 인스턴스화 + 배선.
- → 대부분 "새 스크립트 + 시그널 배선"만으로 끝난다. 기존 루프 코드는 거의 안 바뀜.

### 예시 B — 스캐너/바코드 (입력·상호작용이 얽히는 예)

- `project.godot [input]`에 `scan` 액션(예: `R`) 추가.
- `scripts/scanner.gd`: 현재 바라보는 `PickableItem`의 `location_code`를 "스캔"으로 확정하는 단계.
- `Player._update_interaction`에 스캔 단계 훅을 넣거나, 스캐너가 `player.interact_ray`를 참조.
- HUD에 "스캔 필요" 표시. OrderManager는 "스캔 확인된 픽만 수락"으로 규칙 강화(선택).

> 핵심: **새 규칙 = 새 스크립트 + 시그널 + (필요시) 입력 액션.** `main.gd`의 조립/배선만 늘어나고
> 기존 시스템 내부는 최소한만 손댄다. 이 문서의 계약(3·4·5절)을 지키면 충돌 없이 쌓인다.
