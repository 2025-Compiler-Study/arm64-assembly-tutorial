// Stage 0 — 직접 쓴 ARM64 어셈블리 예제
// 이 파일 자체가 어셈블러(as)의 입력이 된다.
//
// 어셈블 방법:
//   as -arch arm64 add_manual.s -o add_manual.o   # .s → .o
//   otool -tv add_manual.o                         # 디스어셈블
//   xxd add_manual.o | head -20                    # raw hex 확인

    .section __TEXT, __text
    .globl _add_five
    .align 2

// int add_five(int x) { return x + 5; }
// 인수는 W0로 들어온다 (32비트 정수)
// 반환값도 W0
_add_five:
    add  w0, w0, #5     // W0 = W0 + 5  →  인코딩: 0x11001400
    ret                  // 복귀         →  인코딩: 0xD65F03C0

    .globl _bit_ops_demo
    .align 2

// 비트 연산 각각을 명령어 한 줄씩 확인
_bit_ops_demo:
    and  x0, x0, x1     // x0 = x0 AND x1
    orr  x0, x0, x1     // x0 = x0 OR  x1
    eor  x0, x0, x1     // x0 = x0 XOR x1
    lsl  x0, x0, #3     // x0 = x0 << 3
    lsr  x0, x0, #3     // x0 = x0 >> 3 (논리적 이동, 부호 없음)
    ret
