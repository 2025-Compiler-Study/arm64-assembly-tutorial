// Stage 2 — 명령어 인코딩 실습
//
// 어셈블 방법:
//   as -arch arm64 encoding.s -o encoding.o
//   otool -tv encoding.o          # 디스어셈블 + 주소
//   otool -l encoding.o | grep -A 10 "sectname __text" | grep offset
//   xxd -s <텍스트 오프셋> -l 36 encoding.o   # raw 기계어

    .section __TEXT, __text
    .align 2

// ──────────────────────────────────────────────────────────
// ADD (immediate) — sf / S 필드가 명령어 종류를 결정한다
//
//  비트: [sf][op=0][S][10001][shift][imm12=5][Rn=X1][Rd=X0]
//
//  sf=1, S=0 → ADD  X0, X1, #5  = 0x91001420
//  sf=0, S=0 → ADD  W0, W1, #5  = 0x11001420   (sf만 0으로)
//  sf=1, S=1 → ADDS X0, X1, #5  = 0xB1001420   (S만 1로)
// ──────────────────────────────────────────────────────────
    .globl _add_demo
_add_demo:
    add  x0, x1, #5     // 0x91001420  LE: 20 14 00 91
    add  w0, w1, #5     // 0x11001420  LE: 20 14 00 11
    adds x0, x1, #5     // 0xB1001420  LE: 20 14 00 B1
    ret                  // 0xD65F03C0  LE: C0 03 5F D6

// ──────────────────────────────────────────────────────────
// MOVZ (immediate) — MOV X0, #N 은 실제로 MOVZ로 어셈블된다
//
//  비트: [sf][opc=10][100101][hw=00][imm16][Rd]
//
//  sf=1 → MOVZ X0, #3  = 0xD2800060
//  sf=0 → MOVZ W0, #3  = 0x52800060   (상위 비트만 0x52)
// ──────────────────────────────────────────────────────────
    .globl _mov_demo
_mov_demo:
    movz x0, #3         // 0xD2800060  LE: 60 00 80 D2
    movz w0, #3         // 0x52800060  LE: 60 00 80 52
    ret                  // 0xD65F03C0  LE: C0 03 5F D6

// ──────────────────────────────────────────────────────────
// B (무조건 브랜치) — imm26 에 "명령어 단위" 오프셋이 들어간다
//
//  비트: [000101][imm26]
//
//  _branch_target 이 B 바로 다음 명령어이므로 오프셋 = +4바이트 = +1명령어
//  imm26 = 1 → 0x14000001
// ──────────────────────────────────────────────────────────
    .globl _branch_demo
_branch_demo:
    b   _branch_target  // 0x14000001  LE: 01 00 00 14
_branch_target:
    ret                  // 0xD65F03C0  LE: C0 03 5F D6
