# Stage 1 — 연습 문제

코드 실행 전에 **손으로 먼저 계산**한다. 계산 후 `check.sh`로 검증.

---

## 1. 레지스터 매핑

다음 C 함수를 ARM64로 호출할 때, 각 인수는 어느 레지스터에 들어가는가?

```c
int64_t compute(int64_t a, int64_t b, int64_t c, int64_t d);
```

```
a = ?
b = ?
c = ?
d = ?
반환값 = ?
```

<details>
<summary>정답</summary>

```
a = X0
b = X1
c = X2
d = X3
반환값 = X0
```

ARM64 호출 규약(AAPCS64): 인수는 왼쪽부터 X0, X1, X2, X3 순으로 전달된다.
9번째 인수부터는 스택으로 전달된다.

</details>

---

## 2. W vs X 레지스터

다음 코드를 순서대로 실행했을 때 X0의 최종 값은?

```asm
mov x0, #0xFFFF    // 1번
mov w0, #1         // 2번
```

```
1번 실행 후 X0 = ?
2번 실행 후 X0 = ?  (X0의 상위 32비트는?)
```

<details>
<summary>정답</summary>

```
1번 실행 후: X0 = 0x000000000000FFFF
2번 실행 후: X0 = 0x0000000000000001
```

`mov w0, #1`은 W0(하위 32비트)에 1을 쓴다.
ARM64 규칙: W 레지스터에 쓸 때 상위 32비트는 자동으로 0으로 클리어된다(zero-extension).
`0x0000FFFF____` 의 상위 비트가 사라지고 `0x00000001` 이 된다.

</details>

---

## 3. Little-endian 변환

`mov x0, #3` 명령어는 `0xD2800060`으로 인코딩된다.
이 명령어가 메모리 주소 `0x1008`에 저장될 때, 각 주소에 담기는 바이트는?

```
0x1008 = ?
0x1009 = ?
0x100A = ?
0x100B = ?
```

<details>
<summary>정답</summary>

```
0x1008 = 0x60  (LSB, 최하위 바이트)
0x1009 = 0x00
0x100A = 0x80
0x100B = 0xD2  (MSB, 최상위 바이트)
```

Little-endian: 낮은 주소에 낮은(작은) 바이트부터 저장.
`0xD2800060`의 바이트를 오른쪽부터(낮은 바이트부터) 순서대로 배치하면:
`60` → `00` → `80` → `D2`.

`xxd`로 확인하면 `6000 80d2`로 보인다.
`otool -tv`는 자동으로 뒤집어서 `0xD2800060` → `mov x0, #3`으로 보여준다.

</details>

---

## 4. BL / X30 / RET 추적

다음 코드를 실행했을 때 각 시점의 값을 채워라.

```asm
_main:
    ...
0x100:  bl _my_func      // BL 실행
0x104:  mov x0, #0       // 복귀 후 실행될 명령어
    ...

_my_func:
0x200:  add x0, x0, x1
0x204:  ret
```

```
BL 실행 직후:
  PC   = ?
  X30  = ?

RET 실행 직후:
  PC   = ?
```

<details>
<summary>정답</summary>

```
BL 실행 직후:
  PC   = 0x200  (my_func으로 점프)
  X30  = 0x104  (BL 다음 명령어 주소가 자동 저장)

RET 실행 직후:
  PC   = 0x104  (X30에 저장된 주소로 복귀)
```

`BL label`은 두 가지 일을 동시에 한다:
1. X30 ← 현재 PC + 4 (다음 명령어 주소)
2. PC ← label 주소 (점프)

`RET`은 `BR X30`과 동일 — X30에 저장된 주소로 무조건 점프.

</details>

---

## 5. XZR 활용

다음 각 코드에서 XZR의 동작을 설명하라.

```asm
// (a) XZR 소스로 사용
mov x1, xzr

// (b) XZR 목적지로 사용
add xzr, x0, x1

// (c) CMP 내부 동작
cmp x0, #5
// 위는 아래와 동일하다:
subs xzr, x0, #5
```

```
(a) 실행 후 X1 = ?
(b) 실행 후 XZR = ?  결과는 어디로?
(c) SUBS XZR에서 XZR을 목적지로 쓰는 이유는?
```

<details>
<summary>정답</summary>

```
(a) X1 = 0
    XZR에서 읽으면 항상 0이다.

(b) XZR은 변하지 않는다. 결과는 버려진다.
    XZR에 쓰는 것은 /dev/null에 쓰는 것과 같다.

(c) CMP는 빼기(SUB) 결과로 플래그(N, Z, C, V)를 갱신해야 하지만
    결과 자체는 저장할 필요가 없다.
    XZR을 목적지로 쓰면 결과를 버리고 플래그만 갱신할 수 있다.
    ADDS, SUBS 등 S-suffix 명령어는 플래그를 갱신하는 변형이다.
```

</details>
