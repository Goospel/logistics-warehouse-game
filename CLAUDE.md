# CLAUDE.md — 물류창고 게임 (프로젝트 전용 규칙)

> 글로벌 `~/.claude/CLAUDE.md`(사용자 메타 시스템: 언어·git·PKM·인코딩)와 **합쳐** 적용된다.
> 여기엔 **이 프로젝트에서만** 통하는 규칙(엔진·아키텍처·코드 컨벤션)만 적는다. 중복은 피한다.

## 프로젝트 정체성

- **무엇**: 물류창고 작업을 게임으로. **직접 조작**으로 시작 → 규모가 커지면 **자동화(시뮬레이션)** 로.
- **엔진**: Godot 4 (개발/실행은 4.7 stable). **시점**: 3D 1인칭.
- **플랫폼 목표**: Steam (데스크톱).
- **현재 단계**: v1 = **피킹** 슬라이스 1개가 제대로 도는 것. 이후 알바에서 본 시스템을 하나씩 추가.
- **최우선 설계 원칙**: "시스템을 하나씩 끼워넣기 쉬운 구조". 새 기능은 항상 이 관점으로.

## 실행 / 검증

- 실행: Godot 4로 `project.godot` 열고 **F5**. 메인 씬은 `res://scenes/main.tscn`.
- ⚠️ **엔진은 사용자 로컬에서만 돈다.** Claude는 여기서 게임을 직접 실행/플레이할 수 없다.
  그래서 코드 변경은 **Godot 4 API 정확성**에 각별히 유의하고(런타임 검증 불가), 실제 동작 확인은
  사용자에게 "F5로 돌려보고 결과/에러 알려달라"고 요청해 받는다. 불확실한 API는 리서치로 확인한다.

## 아키텍처 원칙 (필수)

상세: [docs/architecture.md](docs/architecture.md). 요약:

1. **노드는 최대한 코드로 조립한다.** 유일한 씬 파일은 `scenes/main.tscn`(스크립트만 붙은 빈
   `Node3D`)이고, 나머지 월드·플레이어·HUD는 전부 `main.gd`가 런타임에 만든다.
   - 이유: 손으로 못 여는 환경에서 `.tscn` 텍스트 포맷 실수 리스크를 없애고, diff·리뷰가 쉬움.
   - 그래서 **에디터에서 씬 트리를 손으로 짜지 말 것.** 노드가 필요하면 코드로 추가한다.
2. **시스템은 별도 스크립트 + 시그널로 디커플.** 시스템끼리 직접 참조는 `main.gd`가 주입하는
   경우로 최소화하고, 통지는 시그널로. 새 시스템은 이 패턴을 따른다(아키텍처 문서의 "새 시스템 추가법").
3. **절차적 생성 우선.** 창고 지오메트리는 3D 아트 파일 없이 도형(`BoxMesh` 등)으로. 색 상자·정적
   충돌체는 `WarehouseBuilder.make_colored_box` / `make_static_box` 헬퍼를 재사용.

## GDScript 코드 컨벤션

- **들여쓰기는 탭.** 스페이스 들여쓰기 금지(혼용 시 파싱 오류). 기존 파일은 전부 탭이다.
- **Godot 4 API만.** Godot 3 API 절대 금지: `Spatial`/`KinematicBody`/`Camera`(→`Camera3D`)/`yield`/
  `onready var`(→`@onready`)/`export var`(→`@export`)/`connect("sig", self, "m")`(→`sig.connect(callable)`)/
  `move_and_slide(velocity, ...)`(→ 무인자 `move_and_slide()`) 등.
- 타입 힌트(`-> void`, `var x: int`)와 `class_name`을 쓴다. 시그널 기반 통지.
- 사용자 대면 문자열(HUD 등)은 **한국어**. 코드 식별자는 영어, 주석은 한국어 OK.
- 파일을 스크립트로 다시 쓸 땐 UTF-8(BOM 없음)·LF 유지, 탭 보존.

## 파일이 하는 일 (한 줄 지도)

| 파일 | 역할 |
|---|---|
| `scenes/main.tscn` | 유일한 씬. 스크립트만 붙은 빈 `Node3D` |
| `scripts/main.gd` | 진입점. `_ready`에서 월드·플레이어·HUD·시그널을 코드로 조립 |
| `scripts/player.gd` | 1인칭 컨트롤러 + 레이캐스트 집기/제출 (`CharacterBody3D`) |
| `scripts/warehouse_builder.gd` | 바닥·벽·랙(로케이션 슬롯) 절차적 생성 + 도형 헬퍼 |
| `scripts/pickable_item.gd` | 선반 위 픽 대상(색 박스). 그룹 `pickable`, 레이어 분리 |
| `scripts/order_manager.gd` | 아이템 카탈로그·주문 생성/추적, 시그널 통지 |
| `scripts/hud.gd` | 한글 HUD(주문목록·조준점·프롬프트·토스트) |

## 브랜치 전략 (필수 — 글로벌 기본을 이 프로젝트용으로 오버라이드)

**2단계 통합**: 기능은 `dev`에 먼저 모으고, 조합이 안정적이라 판단될 때만 `main`으로 올린다.

- `main` — **안정/릴리스**. `dev`에서만, "여러 기능 조합이 안정적"이라 판단될 때 머지. 직접 작업 금지.
- `dev` — **통합**. 모든 기능 PR이 여기로 먼저 머지된다(기능 조합을 검증하는 곳).
- `feat/*`(`fix/*` 등) — **기능**. 구현 전 항상 새 브랜치를 판다. 기준(base)은 최신 `dev`.

흐름: `feat/xxx` → (PR **base=`dev`**, 사용자 머지 승인) → `dev` → (조합 안정 판단 시 PR **base=`main`**, 사용자 승인) → `main`.

- **기능 PR의 base는 `dev`** (main 아님). 선제 머지 금지 — PR을 올리고 사용자에게 머지 여부를 물어 승인받은 뒤 머지.
- `dev` → `main`은 **별도 PR**로, 조합이 안정적일 때만.
- 새 `feat/*`는 최신 `dev`에서 분기(오래된 dev에서 떼지 않기). squash·브랜치 정리·한글 커밋(T-026)은 글로벌 규칙 따름.

## 작업 방식 (글로벌 규칙 요약 — 이 프로젝트 적용)

- **브랜치 → PR(base=`dev`) → 머지 여부 확인**. main 직접 작업 금지(부트스트랩 제외).
- 한글 커밋 메시지는 T-026: `.commit-msg-tmp`(UTF-8)에 쓰고 `git commit -F`.
- 작업(=PR) 완료마다 세트로: `plan.md` 체크박스 → ✅ / `changeLog.md` 한 줄 / (1분+ 디버깅 시) `troubleshooting.md`.
- 모르고 물어봐서 배운 개념은 `claude-docs/learning-notes.md` 후보로 제안.
