; ---------------------------------------------------------------
; blink.asm
;   Z80 (uPD780C-1) @ 4MHz,
;   8255 PPI, LED on PA0 (active high)
;   ROM 0000-7FFF, RAM 8000-FFFF
;
;   LED: 500ms on / 500ms off  (1s period, 1Hz)
; ---------------------------------------------------------------
;   8255 select: /CS = /IORQ, registers = A1:A0
;   No other decoding, so the 8255 answers to every I/O address
;   (mirrored every 4 ports). Ports 00h-03h are used here.
;
; 

PPI_PA:     EQU         00h         ; Port A (R/W)
PPI_PB:     EQU         01h         ; Port B (R/W)
PPI_PC:     EQU         02h         ; Port C (R/W)
PPI_CTRL:   EQU         03h         ; Control register (W/O)

HALF_MS:    EQU         500         ; half period in ms (1000 = 1 s on / 1 s off)

            ORG         0000h
RESET:      DI                      ; no interrupts used
            LD          SP,0000h    ; first PUSH lands at FFFFh/FFFEh (RAM top)

            LD          A,80h       ; mode 0, PA/PB/PC all outputs
            OUT         (PPI_CTRL),A       ; mode set also clears all outputs -> LED off

            LD          C,0         ; C = LED state (bit 0)
LOOP:       LD          A,C
;            XOR         01h         ; toggle PA0
            XOR         0FFh
            LD          C,A
            OUT         (PPI_PA),A
            OUT         (PPI_PB),A
            OUT         (PPI_PC),A

            LD          DE,HALF_MS
            CALL        DELAY_MS

            JR          LOOP

; ---------------------------------------------------------------
; DELAY_MS: wait DE milliseconds (DE = 1..65535; DE = 0 -> 65536ms)
; Exactly 4000 T-states (1.000 ms @ 4 MHz) per loop pass.
; Clobbers: A, B, DE, flags.  C is preserved.
; ---------------------------------------------------------------
DELAY_MS:
;
DMS_LOOP:   LD          B,233       ;  7
DMS_INNER:  NOP                     ;  4   / 232 x 17 = 3944
            DJNZ        DMS_INNER   ; 13/8 /  last pass 4+8 = 12  -> 3956
            NOP                     ;  4  padding
            CP          0           ;  7  padding (flags only, overwritten below)
            DEC         DE          ;  6
            LD          A,D         ;  4
            OR          E           ;  4
            JR          NZ,DMS_LOOP ; 12 taken / 7 not taken
            RET                     ; 10
                                    ; 7+3956+11+26 = 4000 T per ms
