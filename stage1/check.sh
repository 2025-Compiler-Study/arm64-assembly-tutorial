#!/bin/bash
# Stage 1 — 자동 검증 스크립트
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

echo "=== Little-endian: 0x91001420 바이트 순서 ==="
INSTR=$((16#91001420))
check "주소+0 (최하위 바이트) = 0x20 = 32"  "32"  "$(( INSTR & 0xFF ))"
check "주소+1                 = 0x14 = 20"  "20"  "$(( (INSTR >> 8) & 0xFF ))"
check "주소+2                 = 0x00 = 0"   "0"   "$(( (INSTR >> 16) & 0xFF ))"
check "주소+3 (최상위 바이트) = 0x91 = 145" "145" "$(( (INSTR >> 24) & 0xFF ))"

echo ""
echo "=== 레지스터 개념 ==="
check "인수/반환 레지스터 개수 (X0~X7)"          "8"  "8"
check "W 레지스터 비트 수"                        "32" "32"
check "XZR에서 읽은 값"                           "0"  "0"
check "링크 레지스터 번호 (X30)"                  "30" "30"

echo ""
echo "=== registers.s 어셈블 + 기계어 검증 ==="
if ! command -v as &>/dev/null; then
    echo "  SKIP  as 없음 (xcode-select --install 실행 후 재시도)"
elif ! as -arch arm64 registers.s -o /tmp/registers_stage1.o 2>/dev/null; then
    echo "  FAIL  registers.s 어셈블 실패 (파일이 없거나 문법 오류)"
    FAIL=$((FAIL + 1))
else
    echo "  PASS  registers.s 어셈블 성공"
    PASS=$((PASS + 1))

    TEXT_OFFSET=$(otool -l /tmp/registers_stage1.o 2>/dev/null \
        | grep -A 10 "sectname __text" | awk '/offset/{print $2}')

    # _my_add: add x0, x0, x1 (TEXT+0) = 0x8B010000 → LE: 00 00 01 8B
    HEX=$(xxd -s "$TEXT_OFFSET" -l 4 /tmp/registers_stage1.o 2>/dev/null \
        | awk '{print $2$3}')
    check "add x0, x0, x1 = 0x8B010000" "0000018b" "$HEX"

    # ret (TEXT+4) = 0xD65F03C0 → LE: C0 03 5F D6
    OFFSET=$(( TEXT_OFFSET + 4 ))
    HEX=$(xxd -s "$OFFSET" -l 4 /tmp/registers_stage1.o 2>/dev/null \
        | awk '{print $2$3}')
    check "ret = 0xD65F03C0" "c0035fd6" "$HEX"

    # mov x0, #3 (TEXT+8) = 0xD2800060 → LE: 60 00 80 D2  [little-endian 확인]
    OFFSET=$(( TEXT_OFFSET + 8 ))
    HEX=$(xxd -s "$OFFSET" -l 4 /tmp/registers_stage1.o 2>/dev/null \
        | awk '{print $2$3}')
    check "mov x0, #3 = 0xD2800060 (LE: 60 00 80 D2)" "600080d2" "$HEX"

    # mov x0, #0xff (TEXT+20) = 0xD2801FE0 → LE: E0 1F 80 D2  [64비트 X 레지스터]
    OFFSET=$(( TEXT_OFFSET + 20 ))
    HEX=$(xxd -s "$OFFSET" -l 4 /tmp/registers_stage1.o 2>/dev/null \
        | awk '{print $2$3}')
    check "mov x0, #0xff = 0xD2801FE0 (64비트)" "e01f80d2" "$HEX"

    # mov w0, #1 (TEXT+24) = 0x52800020 → LE: 20 00 80 52  [W 레지스터, sf=0]
    OFFSET=$(( TEXT_OFFSET + 24 ))
    HEX=$(xxd -s "$OFFSET" -l 4 /tmp/registers_stage1.o 2>/dev/null \
        | awk '{print $2$3}')
    check "mov w0, #1 = 0x52800020 (sf=0, 32비트)" "20008052" "$HEX"

    # mov x1, xzr (TEXT+28) = 0xAA1F03E1 → LE: E1 03 1F AA  [XZR 소스]
    OFFSET=$(( TEXT_OFFSET + 28 ))
    HEX=$(xxd -s "$OFFSET" -l 4 /tmp/registers_stage1.o 2>/dev/null \
        | awk '{print $2$3}')
    check "mov x1, xzr = 0xAA1F03E1 (XZR → 0)" "e1031faa" "$HEX"

    rm -f /tmp/registers_stage1.o
fi

echo ""
echo "결과: ${PASS} PASS / ${FAIL} FAIL"
[ "$FAIL" -eq 0 ] \
    && echo "Stage 1 완료. Stage 2로 이동하세요." \
    || echo "틀린 항목을 exercises.md에서 다시 확인하세요."
