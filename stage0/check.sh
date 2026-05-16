#!/bin/bash
# Stage 0 — 연습 문제 검증 스크립트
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

echo "=== 이진수 / 16진수 변환 ==="
check "0b10110001 = 0xB1"  "177" "$((2#10110001))"
check "0b11111111 = 0xFF"  "255" "$((2#11111111))"
check "0b00001010 = 0x0A"  "10"  "$((2#00001010))"
check "0b11001100 = 0xCC"  "204" "$((2#11001100))"
check "0b01110101 = 0x75"  "117" "$((2#01110101))"

echo ""
echo "=== 비트 연산 (a=0b10110100, b=0b11001010) ==="
A=$((2#10110100))
B=$((2#11001010))
check "a AND b = 0x80" "128" "$(( A & B ))"
check "a OR  b = 0xFE" "254" "$(( A | B ))"
check "a XOR b = 0x7E" "126" "$(( A ^ B ))"
check "a << 2  = 0xD0" "208" "$(( (A << 2) & 0xFF ))"
check "b >> 3  = 0x19" "25"  "$(( B >> 3 ))"

echo ""
echo "=== 비트 필드 추출 (0x91001420) ==="
INSTR=$((16#91001420))
check "비트[31]    = 1 (sf)"    "1"  "$(( (INSTR >> 31) & 0x1 ))"
check "비트[30]    = 0 (op)"    "0"  "$(( (INSTR >> 30) & 0x1 ))"
check "비트[29]    = 0 (S)"     "0"  "$(( (INSTR >> 29) & 0x1 ))"
check "비트[28:24] = 17 (opc)"  "17" "$(( (INSTR >> 24) & 0x1F ))"
check "비트[21:10] = 5 (imm12)" "5"  "$(( (INSTR >> 10) & 0xFFF ))"
check "비트[9:5]   = 1 (Rn=X1)" "1"  "$(( (INSTR >>  5) & 0x1F ))"
check "비트[4:0]   = 0 (Rd=X0)" "0"  "$(( INSTR & 0x1F ))"

echo ""
echo "=== 수동 인코딩 검증: ADD X0, X0, #1 ==="
# sf=1, op=0, S=0, opc=0b10001(17), shift=0, imm12=1, Rn=0, Rd=0
ENCODED=$(( (1 << 31) | (0 << 30) | (0 << 29) | (17 << 24) | (0 << 22) | (1 << 10) | (0 << 5) | 0 ))
EXPECTED=$((16#91000400))
check "ADD X0, X0, #1 = 0x91000400" "$EXPECTED" "$ENCODED"

echo ""
echo "=== add_manual.s 어셈블 + 기계어 검증 ==="
if ! command -v as &>/dev/null; then
    echo "  SKIP  as 없음 (xcode-select --install 실행 후 재시도)"
else
    as -arch arm64 add_manual.s -o /tmp/add_manual_stage0.o 2>/dev/null

    # add w0, w0, #5 → 0x11001400 (little-endian: 00 14 00 11)
    TEXT_OFFSET=$(otool -l /tmp/add_manual_stage0.o 2>/dev/null | grep -A 10 "sectname __text" | awk '/offset/{print $2}')
    ADD_HEX=$(xxd -s "$TEXT_OFFSET" -l 4 /tmp/add_manual_stage0.o 2>/dev/null | awk '{print $2$3}')
    check "add w0, w0, #5 = 00140011" "00140011" "$ADD_HEX"

    # ret → 0xD65F03C0 (little-endian: c0 03 5f d6)
    RET_OFFSET=$(( TEXT_OFFSET + 4 ))
    RET_HEX=$(xxd -s "$RET_OFFSET" -l 4 /tmp/add_manual_stage0.o 2>/dev/null | awk '{print $2$3}')
    check "ret = c0035fd6" "c0035fd6" "$RET_HEX"

    # and x0, x0, x1 → 0x8A010000 (little-endian: 00 00 01 8a)
    AND_OFFSET=$(( TEXT_OFFSET + 8 ))
    AND_HEX=$(xxd -s "$AND_OFFSET" -l 4 /tmp/add_manual_stage0.o 2>/dev/null | awk '{print $2$3}')
    check "and x0, x0, x1 = 0000018a" "0000018a" "$AND_HEX"

    rm -f /tmp/add_manual_stage0.o
fi

echo ""
echo "결과: ${PASS} PASS / ${FAIL} FAIL"
[ "$FAIL" -eq 0 ] && echo "Stage 0 완료. Stage 1로 이동하세요." || echo "틀린 항목을 exercises.md에서 다시 확인하세요."
