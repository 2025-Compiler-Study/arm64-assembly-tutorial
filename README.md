# ARM64 Assembly → Machine Code

Apple Silicon Mac에서 어셈블리 코드가 기계어(machine code)로 변환되는 전체 파이프라인을
비트 수준에서 이해하기 위한 학습 저장소.

**목표:** 원리를 다른 사람에게 설명할 수 있는 수준

---

## 학습 접근법: Bottom-Up Encoding

ISA 비트 필드 구조를 먼저 이해한 뒤 파이프라인 전체를 역추적한다.
ARM64의 모든 명령어는 **정확히 32비트(4바이트)**다 — 이 고정 길이가 인코딩을 단순하게 만든다.

---

## 전체 파이프라인

```
.s 파일 (어셈블리 텍스트)
    ↓  as / clang -c
.o 파일 (Mach-O 오브젝트)
    ↓  ld (링커)
실행 파일 (Mach-O executable)
```

각 단계에서 무슨 일이 일어나는지 이해하는 것이 이 학습의 핵심이다.

---

## 학습 단계

### Stage 0 — 전제 지식 (1-2h)

비트/16진수를 모르면 ARM 명세서를 읽을 수 없다.

- 이진수 ↔ 16진수 상호 변환 (`0b10110001` = `0xB1` = `177`)
- 비트 연산: AND, OR, `<<`, `>>`
- CPU 레지스터 개념 (CPU 내부의 임시 메모리)

**자료**
- [Dive Into Systems — 2장: 데이터 표현](https://diveintosystems.org/book/C2-C_depth/index.html)

---

### Stage 1 — ARM64 아키텍처 기초 (2-3h)

**핵심 3가지:**

1. 모든 명령어는 **32비트 고정 길이** (x86과 달리 가변 길이 아님)
2. 범용 레지스터 X0~X30 (64비트), W0~W30은 동일 레지스터의 하위 32비트
   - `X0~X7`: 함수 인수/반환값
   - `X29`: 프레임 포인터 (FP)
   - `X30`: 링크 레지스터 (LR, 함수 복귀 주소)
   - `XZR`: 항상 0인 레지스터
3. Apple Silicon은 **little-endian** — 가장 낮은 주소에 LSB가 온다

**자료**
- [ARM64 레지스터 목록 (ARM Developer)](https://developer.arm.com/documentation/102374/0101/Registers-in-AArch64---general-purpose-registers)

---

### Stage 2 — 명령어 인코딩 구조 (4-6h)

ARM64 명령어는 비트 필드들의 조합이다. 필드마다 `[고정]`과 `[가변]`이 있다.

#### ADD (immediate) 완전 분해

`ADD X0, X1, #5` (X0 = X1 + 5)

ARM ARM PDF 탐색: Ctrl+F → `ADD (immediate)` → "Encoding" 섹션

```
비트 위치:  31  30  29  28 27 26 25 24  23 22  21..10      9..5   4..0
필드 이름:  sf  op   S  [고정: 1 0 0 0 1]  shift  imm12      Rn     Rd
필드 종류: [가변][가변][가변][    고정값     ][가변] [가변]    [가변]  [가변]

ADD X0, X1, #5:
             1    0    0   1  0  0  0  1   0  0  000000000101  00001  00000
```

| 필드 | 값 | 의미 |
|------|----|------|
| `sf=1` | 64비트 연산 (32비트면 0) |
| `op=0, S=0` | ADD, 플래그 미갱신 |
| 비트[28:24]=`10001` | [고정] ADD immediate opcode |
| `imm12=000000000101` | 5 (최대 4095) |
| `Rn=00001` | X1 (소스) |
| `Rd=00000` | X0 (대상) |

전체 32비트: `1001 0001 0000 0000 0001 0100 0010 0000` → `0x91001420`

#### 브랜치 오프셋 (Stage 2.5)

`B label` 명령어:

```
31 30 29 28 27 26  25..0
 0  0  0  1  0  1  imm26
```

- `imm26`: 26비트 signed offset, PC 기준 (실제 바이트 수 / 4)
- 범위: ±128MB
- `RET` = `BR X30` (X30 주소로 점프)

어셈블러가 `B label`을 처리하는 방법:
1. 현재 PC와 label 주소의 차이 계산
2. 4로 나눠 imm26 필드에 삽입

> ⚠️ `LDR` 같이 변형이 많은 명령어는 Ctrl+F로 `LDR (immediate)` 처럼 변형 이름까지 포함해서 검색

**자료**
- [ARM ARM PDF (DDI0487K.a)](https://developer.arm.com/documentation/ddi0487/latest) — Ctrl+F로 명령어 이름 검색
- [Base Instructions 빠른 참조](https://developer.arm.com/documentation/ddi0602/2025-12/Base-Instructions)

---

### Stage 3 — 어셈블러 내부 동작 (2-3h)

어셈블러는 `.s` 텍스트를 읽어 `.o` 오브젝트 파일을 만드는 프로그램이다.

```
ADD X0, X1, #5
    ↓ Lexing
[토큰: ADD, X0, X1, #5]
    ↓ Parsing
"ADD immediate 형식이다"
    ↓ Encoding
0x91001420 (32비트 기계어)
    ↓ Symbol resolution (2-pass)
  1차: 레이블 주소 수집
  2차: 주소를 실제 값으로 채워넣기
    ↓ Object file 생성
add_example.o (Mach-O 포맷)
```

#### Mach-O 오브젝트 파일 구조

```
[Mach-O 헤더] [세그먼트: __TEXT] [섹션: __text (코드)] [섹션: __data] [심볼 테이블]
```

> 지금은 "코드가 `__text` 섹션에 들어간다"는 것만 기억하면 충분.

#### 링커(ld)가 필요한 이유

어셈블러는 `.o` 파일을 각각 독립적으로 처리한다. `A.o`가 `B.o`의 함수를 호출할 때,
어셈블러는 미완성 참조(relocation)를 남겨둔다.
링커는 모든 `.o` 파일을 모아 미완성 참조를 실제 주소로 교체한다.
이 과정을 **심볼 해결(symbol resolution) + 재배치(relocation)**라고 한다.

**자료**
- [How Assemblers Work (Princeton)](https://www.cs.princeton.edu/courses/archive/spr03/cs217/lectures/Assembler.pdf)

---

### Stage 4 — Mac 툴체인 실습 (2h)

> 📌 아래 블록 전체를 터미널에 복사해서 붙여넣으세요.

```bash
# 사전 준비 (Xcode Command Line Tools)
xcode-select --install

# 1. C 함수 작성
cat > add_example.c << 'EOF'
int add(int a, int b) { return a + b; }
EOF

# 2. C → ARM64 어셈블리
clang -S -arch arm64 -O0 add_example.c -o add_example.s
cat add_example.s

# 3. 어셈블리 → 오브젝트 파일 (clang -c는 내부적으로 as를 호출)
clang -c -arch arm64 add_example.s -o add_example.o

# 4. 디스어셈블
otool -tv add_example.o

# 5. raw hex 확인
xxd add_example.o | head -30

# 6. 순수 어셈블리 직접 작성
cat > hello_asm.s << 'EOF'
.global _main
.align 2
_main:
    mov x0, #42
    ret
EOF
clang -arch arm64 hello_asm.s -o hello_asm
./hello_asm
# "mov x0, #42 / ret"는 "42를 셸에 반환하라"는 의미 — 화면 출력 없음
echo "Exit code: $?"   # → 42 가 출력되면 성공
# macOS 보안으로 실행이 막히면 otool -tv로만 확인해도 무방
```

#### 주요 명령어

| 명령어 | 용도 |
|--------|------|
| `clang -S -arch arm64` | C → 어셈블리 (.s) |
| `clang -c -arch arm64` | 어셈블리 → 오브젝트 (.o) |
| `otool -tv` | 디스어셈블 + hex |
| `otool -tv` | 오브젝트 파일 디스어셈블 |
| `xxd` / `hexdump -C` | raw 바이트 |
| `nm` | 심볼 테이블 |

---

## 성공 기준

다음 질문에 막힘 없이 대답할 수 있으면 완료:

1. "ARM64 명령어는 몇 비트야?" → 32비트, 고정 길이
2. "`ADD X0, X1, #5`의 hex 인코딩은?" → ARM ARM 도표를 펴고 직접 계산
3. ".s 파일에서 .o 파일이 만들어지는 과정을 설명해봐" → 어셈블러 4단계
4. "Mach-O .o 파일 안에 뭐가 있어?" → 헤더, 세그먼트, 섹션, 심볼 테이블
5. "링커는 왜 필요해?" → 여러 .o 파일의 심볼 참조를 해결하기 위해

---

## 지금 당장 할 일

ARM ARM PDF 열기 → Ctrl+F → `ADD (immediate)` 검색 →
`ADD X0, X0, #1`을 비트 필드별로 수동 인코딩 → 결과 hex 확인.

코드 실행 전에 손으로 먼저 계산한다.
