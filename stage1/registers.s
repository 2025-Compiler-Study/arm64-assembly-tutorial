// Stage 1 — 레지스터 실습 예제
//
// 어셈블 방법:
//   as -arch arm64 registers.s -o registers.o
//   otool -tv registers.o          # 디스어셈블
//   xxd -s <텍스트 오프셋> -l 48 registers.o  # raw 기계어

    .section __TEXT, __text
    .globl _main
    .align 2

// ── 예제 1: 함수 인수 전달 ──────────────────────────────
// my_add(x0, x1): 두 인수를 더해 x0으로 반환
// C 원형: int64_t my_add(int64_t a, int64_t b)
    .globl _my_add
_my_add:
    add x0, x0, x1      // X0 = X0 + X1  →  0x8B010000
    ret                  // X30 주소로 복귀 →  0xD65F03C0

    .align 2

_main:
    // ── 예제 1: BL로 my_add 호출 ─────────────────────
    mov x0, #3           // 첫 번째 인수 → X0   (0xD2800060)
    mov x1, #4           // 두 번째 인수 → X1   (0xD2800081)
    bl  _my_add          // BL: X30 ← 복귀 주소 저장 후 점프
                         // BL이 X30에 복귀 주소를 저장하기 때문에 ret이 여기로 돌아올 수 있다
    // 이후 X0 = 7 (반환값); 아래 예제에서 덮어씀

    // ── 예제 2: W vs X 레지스터 ──────────────────────
    mov x0, #0xff        // X0 = 255 (64비트 전체)  (0xD2801FE0)
    mov w0, #1           // W0 = 1 → X0 상위 32비트 자동 0  (0x52800020)
    // ARM64 규칙: W레지스터 쓰기 → 상위 32비트 자동 0 클리어 (zero-extension)
    // 결과: X0 = 0x0000000000000001

    // ── 예제 3: XZR ──────────────────────────────────
    mov x1, xzr          // X1 = 0  (XZR에서 읽으면 항상 0)  (0xAA1F03E1)
    add x2, x0, xzr      // X2 = X0 + 0  (XZR을 소스로)     (0x8B1F0002)

    // 정상 종료 (exit syscall)
    mov x0, #0           // 종료 코드 0
    mov x16, #1          // syscall 번호 1 = exit
    svc #0x80            // OS 호출
