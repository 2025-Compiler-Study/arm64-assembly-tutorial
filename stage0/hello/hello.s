    .section __TEXT, __text
    .globl _main              // 링커에게 _main 위치 공개
    .align 2                  // 4바이트 정렬

_main:
    mov  x0, #1               // fd = stdout
    adr  x1, msg              // x1 = "Hello!\n" 주소
    mov  x2, #7               // 7바이트
    mov  x16, #4              // syscall: write
    svc  #0x80                // OS 호출 → 화면 출력

    mov  x0, #0               // 종료 코드 0
    mov  x16, #1              // syscall: exit
    svc  #0x80                // OS 호출 → 프로세스 종료

msg:
    .ascii "Hello!\n"         // 7바이트 문자열 데이터
