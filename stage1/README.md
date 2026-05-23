# Stage 1 — ARM64 아키텍처 기초

ARM64 어셈블리를 읽으려면 레지스터 구조와 메모리 표현 방식을 알아야 한다.
이 단계는 그 기초를 다진다.

**예상 시간:** 2-3시간

---

## 파일 구성

| 파일 | 내용 |
|------|------|
| `registers.s` | 레지스터 인수 전달·W/X 구분·XZR 실습 어셈블리 |
| `concepts.md` | 32비트 고정 길이·레지스터·little-endian 상세 설명 |
| `exercises.md` | 손으로 풀어야 하는 5가지 연습 문제 (정답 포함) |
| `check.sh` | 연습 문제 + 어셈블 자동 검증 스크립트 |

---

## 학습 순서

### 1단계: registers.s 실행해서 눈으로 확인

```bash
# 어셈블
as -arch arm64 registers.s -o registers.o

# 명령어 + 레지스터 확인
otool -tv registers.o

# raw 기계어 (텍스트 섹션 오프셋 먼저 확인)
otool -l registers.o | grep -A 10 "sectname __text" | grep offset
xxd -s <오프셋> -l 48 registers.o   # 예: xxd -s 312 -l 48 registers.o
```

예상 출력 (otool -tv):
```
_my_add:
0000000000000000    add x0, x0, x1
0000000000000004    ret
_main:
0000000000000008    mov x0, #0x3
000000000000000c    mov x1, #0x4
0000000000000010    bl  _my_add
0000000000000014    mov x0, #0xff
0000000000000018    mov w0, #0x1
000000000000001c    mov x1, xzr
0000000000000020    add x2, x0, xzr
0000000000000024    mov x0, #0x0
0000000000000028    mov x16, #0x1
000000000000002c    svc #0x80
```

**little-endian 주의:** `add x0, x0, x1` = `0x8B010000` → 메모리에는 `00 00 01 8B` 순서로 저장.

### 2단계: concepts.md 정독

X/W 레지스터 구분, XZR 동작, little-endian 바이트 순서 세 가지에 집중한다.

### 3단계: exercises.md 손으로 풀기

문제 3 (little-endian 변환)과 문제 4 (X30/BL/RET)가 핵심이다.

### 4단계: 검증

```bash
chmod +x check.sh
./check.sh
```

`15 PASS / 0 FAIL`이 나오면 Stage 2로 이동한다.

---

## 핵심 개념 요약

```
ARM64 명령어: 항상 정확히 4바이트(32비트) — 예외 없음
레지스터    : X0~X30 (64비트), W0~W30 = 동일 물리 레지스터의 하위 32비트
특수 레지스터: X0~X7 (인수/반환), X30 (LR), XZR (항상 0), SP (스택)
메모리 순서 : little-endian — 낮은 주소에 LSB(최하위 바이트)
```
