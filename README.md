# 물류창고 게임 (가제)

물류창고의 실제 작업 과정을 게임으로 옮기는 프로젝트. **직접 조작**으로 시작해서 규모가 커지면 **자동화**로 넘어가는 방향.
목표 플랫폼은 **Steam** (데스크톱).

- **엔진**: Godot 4
- **시점**: 3D 1인칭 (창고를 직접 걸어다니며 조작)
- **첫 슬라이스**: **피킹** (주문 보고 물건 찾아 담기)

> 컨셉: 실제 물류 알바를 다니며 새로 접한 시스템을 그때그때 게임에 붙여나간다.
> 그래서 "시스템을 하나씩 끼워넣기 쉬운 구조"가 최우선 설계 원칙이다.

---

## 📚 문서 내비게이터

| 문서 | 역할 |
|---|---|
| [docs/architecture.md](docs/architecture.md) | **아키텍처** — 코드 구조·시그널 흐름·**새 시스템 끼워넣는 법** |
| [CLAUDE.md](CLAUDE.md) | 프로젝트 전용 규칙(엔진·코드 컨벤션) — Claude 자동 로드 |
| [plan.md](plan.md) | 앞으로 할 일 — 구축 순서 체크리스트 (✅완료 / 🔜다음 / ⬜예정 / ⏸보류 / ⚠️리스크) |
| [changeLog.md](changeLog.md) | 완료 기록 (역순) — 매 작업마다 왜/무엇을 |
| [troubleshooting.md](troubleshooting.md) | 함정 + 재발방지 (T-###) |
| [claude-docs/learning-notes.md](claude-docs/learning-notes.md) | 학습 노트 — 작업 중 배운 개념 |

---

## ▶ 실행 방법

1. [Godot 4 최신 안정판](https://godotengine.org/download/windows/) 다운로드 (Standard 버전, 설치 불필요 — 압축 풀고 실행)
2. Godot 실행 → **Import** → 이 폴더의 `project.godot` 선택
3. 에디터에서 **F5** (또는 우상단 ▶) 로 플레이

> 조작: `WASD` 이동 · `마우스` 시선 · `E` 담기 · `F` 출고대 제출 · `Space` 점프 · `Esc` 마우스 잠금 해제

## 🎮 게임 화면 (v1)

1인칭으로 창고를 걸어다니며, 좌상단 **주문 목록**의 품목을 선반(로케이션 `A-01`~`C-06`)에서 찾아
바라보고 **E**로 담는다. 셋 다 담으면 초록 **출고대**로 가서 **F**로 제출 → 다음 주문이 발행된다.

> _(스크린샷은 추후 추가)_

## 🧩 아키텍처 한눈에

씬 파일은 `scenes/main.tscn` **하나뿐**(빈 `Node3D`)이고, 조명·창고·아이템·플레이어·HUD는 전부
`scripts/main.gd`가 **런타임에 코드로 조립**한다. 시스템끼리는 **시그널**로 느슨하게 연결돼, 새 기능을
"새 스크립트 + 시그널 배선"만으로 붙일 수 있다.

```
Main (Node3D, main.gd)
├─ 조명/환경   ├─ 창고(WarehouseBuilder)   ├─ 아이템(PickableItem×N)
├─ OrderManager ── 시그널 ─▶ Hud            ├─ Player ──▶ OrderManager(try_pick/submit)
└─ DropZone(출고대)
```

자세한 구조와 **새 시스템 추가 절차**는 [docs/architecture.md](docs/architecture.md) 참고.
