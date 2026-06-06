# Stage 2 — 명령어 인코딩 구조

ARM64 명령어는 32비트 정수다. 비트 위치마다 역할이 고정되어 있다.
이 단계는 ADD, MOVZ, B 세 명령어의 비트 필드를 완전히 분해한다.

**예상 시간:** 4-6시간

---

## 파일 구성

| 파일 | 내용 |
|------|------|
| `encoding.s` | ADD / MOVZ / B 인코딩을 직접 확인하는 어셈블리 |
| `concepts.md` | 비트 필드 구조·ADD·MOVZ·B·RET 상세 설명 |
| `exercises.md` | 손으로 풀어야 하는 5가지 연습 문제 (정답 포함) |
| `check.sh` | 비트 연산 검증 + 어셈블 자동 검증 스크립트 |

---

## 학습 순서

### 1단계: encoding.s 어셈블해서 눈으로 확인

```bash
# 어셈블
as -arch arm64 encoding.s -o encoding.o

# 주소 + 디스어셈블
otool -tv encoding.o

# 텍스트 섹션 오프셋 확인
otool -l encoding.o | grep -A 10 "sectname __text" | grep offset

# raw 기계어 (위 오프셋으로 <오프셋> 치환)
xxd -s <오프셋> -l 36 encoding.o
```

예상 출력 (otool -tv):
```
_add_demo:
0000000000000000    add x0, x1, #0x5
0000000000000004    add w0, w1, #0x5
0000000000000008    adds x0, x1, #0x5
000000000000000c    ret
_mov_demo:
0000000000000010    movz x0, #0x3
0000000000000014    movz w0, #0x3
0000000000000018    ret
_branch_demo:
000000000000001c    b 0x20
0000000000000020    ret
```

xxd 출력 (little-endian 저장 순서):
```
20140091  201400b1  c0035fd6  ...
↑         ↑         ↑
add x,#5  adds x,#5  ret
```

**add w0와 add x0 비교:** `20 14 00 91` vs `20 14 00 11` — 최상위 바이트 하나만 다르다.

### 2단계: concepts.md 정독

ADD 인코딩 도표를 외우려 하지 말고, sf/S/imm12 세 필드의 역할에 집중한다.
MOVZ와 B는 패턴이 보이면 충분하다.

### 3단계: exercises.md 손으로 풀기

문제 1(직접 인코딩)과 문제 3(B 오프셋 계산)이 핵심이다.
계산 과정을 종이에 적으면서 각 필드가 어느 비트에 들어가는지 확인한다.

### 4단계: 검증

```bash
chmod +x check.sh
./check.sh
```

`20 PASS / 0 FAIL`이 나오면 Stage 3으로 이동한다.

---

## 핵심 개념 요약

```
ADD X0, X1, #5  →  [sf=1][op=0][S=0][10001][shift=00][imm12=5][Rn=X1][Rd=X0]
                 →  0x91001420  (LE: 20 14 00 91)

sf 비트(31): 1=64비트 X레지스터, 0=32비트 W레지스터
S  비트(29): 0=플래그 미갱신(ADD), 1=플래그 갱신(ADDS)
imm12(21:10): 0~4095 즉치값
B 오프셋    : imm26 = (목적지 - 현재PC) / 4  (명령어 단위)
```
