#!/bin/bash
# Stage 2 — 자동 검증 스크립트
#
# 사용법:
#   chmod +x check.sh
#   ./check.sh

set -euo pipefail

PASS=0
FAIL=0

check() {
    local desc="$1"
    local expected="$2"
    local actual="$3"
    if [ "$expected" = "$actual" ]; then
        echo "  PASS  $desc"
        PASS=$((PASS + 1))
    else
        echo "  FAIL  $desc"
        echo "        expected: $expected"
        echo "        actual:   $actual"
        FAIL=$((FAIL + 1))
    fi
}

# ──────────────────────────────────────────────────────────
echo "=== ADD (immediate) 비트 필드 추출 ==="

# 0x91001420 에서 각 필드 추출
ADD_X0_X1_5=$((16#91001420))

# sf 비트 (bit 31)
check "ADD X0,X1,#5: sf=1 (64비트)" \
    "1" "$(( (ADD_X0_X1_5 >> 31) & 1 ))"

# op 비트 (bit 30)
check "ADD X0,X1,#5: op=0 (ADD, not SUB)" \
    "0" "$(( (ADD_X0_X1_5 >> 30) & 1 ))"

# S 비트 (bit 29)
check "ADD X0,X1,#5: S=0 (플래그 미갱신)" \
    "0" "$(( (ADD_X0_X1_5 >> 29) & 1 ))"

# imm12 (bits 21:10)
check "ADD X0,X1,#5: imm12=5" \
    "5" "$(( (ADD_X0_X1_5 >> 10) & 0xFFF ))"

# Rn (bits 9:5)
check "ADD X0,X1,#5: Rn=1 (X1)" \
    "1" "$(( (ADD_X0_X1_5 >> 5) & 0x1F ))"

# Rd (bits 4:0)
check "ADD X0,X1,#5: Rd=0 (X0)" \
    "0" "$(( ADD_X0_X1_5 & 0x1F ))"

echo ""
echo "=== sf·S 비트 변화 검증 ==="

ADD_W0_W1_5=$((16#11001420))
ADDS_X0_X1_5=$((16#B1001420))

# ADD W0, W1, #5: sf=0이고 나머지는 같다
check "ADD W0,W1,#5: sf=0 (32비트)" \
    "0" "$(( (ADD_W0_W1_5 >> 31) & 1 ))"
check "ADD W0,W1,#5: imm12=5 (sf만 달라짐)" \
    "5" "$(( (ADD_W0_W1_5 >> 10) & 0xFFF ))"

# ADDS X0, X1, #5: S=1이고 나머지는 같다
check "ADDS X0,X1,#5: S=1 (플래그 갱신)" \
    "1" "$(( (ADDS_X0_X1_5 >> 29) & 1 ))"
check "ADDS X0,X1,#5: imm12=5 (S만 달라짐)" \
    "5" "$(( (ADDS_X0_X1_5 >> 10) & 0xFFF ))"

echo ""
echo "=== B (branch) 오프셋 계산 ==="

# PC=0x2000, 목적지=0x20A0 → imm26=40
PC=$((16#2000))
TARGET=$((16#20A0))
EXPECTED_IMM26=$(( (TARGET - PC) / 4 ))
check "B 오프셋: (0x20A0 - 0x2000) / 4 = 40" \
    "40" "$EXPECTED_IMM26"

# B 명령어 인코딩: [000101][imm26]
B_INSTR=$(( (0x14 << 24) | EXPECTED_IMM26 ))
check "B 0x20A0 인코딩 = 0x14000028" \
    "$((16#14000028))" "$B_INSTR"

# imm26 추출 검증
check "0x14000028 에서 imm26 추출 = 40" \
    "40" "$(( B_INSTR & 0x3FFFFFF ))"

echo ""
echo "=== MOVZ (immediate) 비트 필드 추출 ==="

MOVZ_X0_3=$((16#D2800060))

# sf (bit 31)
check "MOVZ X0,#3: sf=1 (64비트)" \
    "1" "$(( (MOVZ_X0_3 >> 31) & 1 ))"

# opc (bits 30:29) = 10 = 2
check "MOVZ X0,#3: opc=2 (MOVZ)" \
    "2" "$(( (MOVZ_X0_3 >> 29) & 3 ))"

# hw (bits 22:21) = 00 = 0
check "MOVZ X0,#3: hw=0 (LSL #0)" \
    "0" "$(( (MOVZ_X0_3 >> 21) & 3 ))"

# imm16 (bits 20:5)
check "MOVZ X0,#3: imm16=3" \
    "3" "$(( (MOVZ_X0_3 >> 5) & 0xFFFF ))"

# Rd (bits 4:0)
check "MOVZ X0,#3: Rd=0 (X0)" \
    "0" "$(( MOVZ_X0_3 & 0x1F ))"

echo ""
echo "=== encoding.s 어셈블 + 기계어 검증 ==="

if ! command -v as &>/dev/null; then
    echo "  SKIP  as 없음 (xcode-select --install 실행 후 재시도)"
elif ! as -arch arm64 encoding.s -o /tmp/encoding_stage2.o 2>/dev/null; then
    echo "  FAIL  encoding.s 어셈블 실패"
    FAIL=$((FAIL + 1))
else
    echo "  PASS  encoding.s 어셈블 성공"
    PASS=$((PASS + 1))

    TEXT_OFFSET=$(otool -l /tmp/encoding_stage2.o 2>/dev/null \
        | grep -A 10 "sectname __text" | awk '/offset/{print $2}')

    # _add_demo (TEXT+0): add x0, x1, #5 = 0x91001420  LE: 20 14 00 91
    HEX=$(xxd -s "$TEXT_OFFSET" -l 4 /tmp/encoding_stage2.o \
        | awk '{print $2$3}')
    check "add x0, x1, #5 = 0x91001420" "20140091" "$HEX"

    # TEXT+4: add w0, w1, #5 = 0x11001420  LE: 20 14 00 11
    HEX=$(xxd -s "$(( TEXT_OFFSET + 4 ))" -l 4 /tmp/encoding_stage2.o \
        | awk '{print $2$3}')
    check "add w0, w1, #5 = 0x11001420 (sf=0)" "20140011" "$HEX"

    # TEXT+8: adds x0, x1, #5 = 0xB1001420  LE: 20 14 00 B1
    HEX=$(xxd -s "$(( TEXT_OFFSET + 8 ))" -l 4 /tmp/encoding_stage2.o \
        | awk '{print $2$3}')
    check "adds x0, x1, #5 = 0xB1001420 (S=1)" "201400b1" "$HEX"

    # TEXT+12: ret = 0xD65F03C0  LE: C0 03 5F D6
    HEX=$(xxd -s "$(( TEXT_OFFSET + 12 ))" -l 4 /tmp/encoding_stage2.o \
        | awk '{print $2$3}')
    check "ret = 0xD65F03C0" "c0035fd6" "$HEX"

    # TEXT+16: movz x0, #3 = 0xD2800060  LE: 60 00 80 D2
    HEX=$(xxd -s "$(( TEXT_OFFSET + 16 ))" -l 4 /tmp/encoding_stage2.o \
        | awk '{print $2$3}')
    check "movz x0, #3 = 0xD2800060" "600080d2" "$HEX"

    # TEXT+20: movz w0, #3 = 0x52800060  LE: 60 00 80 52
    HEX=$(xxd -s "$(( TEXT_OFFSET + 20 ))" -l 4 /tmp/encoding_stage2.o \
        | awk '{print $2$3}')
    check "movz w0, #3 = 0x52800060 (sf=0)" "60008052" "$HEX"

    # TEXT+28: b _branch_target = 0x14000001  LE: 01 00 00 14
    HEX=$(xxd -s "$(( TEXT_OFFSET + 28 ))" -l 4 /tmp/encoding_stage2.o \
        | awk '{print $2$3}')
    check "b _branch_target = 0x14000001 (imm26=1)" "01000014" "$HEX"

    rm -f /tmp/encoding_stage2.o
fi

echo ""
echo "결과: ${PASS} PASS / ${FAIL} FAIL"
[ "$FAIL" -eq 0 ] \
    && echo "Stage 2 완료. Stage 3으로 이동하세요." \
    || echo "틀린 항목을 concepts.md에서 다시 확인하세요."
