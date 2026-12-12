; ---------------------------------------------------------------
; diag.asm - 8255 / RAM diagnostic, Z80 @ 4 MHz
;   Uses NO stack (no CALL/RET/PUSH), so the 8255 test runs even
;   if RAM is dead.
;
;   Every half period (500 ms, or 100 ms if the RAM check failed):
;     - PA0..PA7 toggle   (OUT to port A, A1:A0 = 00)  -> LED on PA0
;     - PB0..PB7 toggle   (OUT to port B, A1:A0 = 01)
;     - PC0      toggles  via bit set/reset (OUT to control, A1:A0 = 11)
;     - RAM write to 8000h (scope trigger: /MREQ + /WR with A15 high)
;
;   LED blinks slowly (1 Hz)  -> 8255 OK, RAM OK
;   LED blinks fast   (5 Hz)  -> 8255 OK, RAM check failed
; ---------------------------------------------------------------

PPI_PA:     EQU     00h
PPI_PB:     EQU     01h
PPI_PC:     EQU     02h
PPI_CTRL:   EQU     03h

; Mode word - pick one:
;   80h = 1000 0000 : group A mode 0, PA out, PC upper out, group B mode 0, PB out, PC lower out
;   A0h = 1010 0000 : group A MODE 1, PA strobed output (PC3=INTRA, PC6=/ACKA, PC7=/OBFA),
;                     group B mode 0, PB out, PC lower (PC0-PC2) out
MODEWORD:   EQU     0A0h

HALF_MS:    EQU     500             ; RAM OK   -> 500 ms on / 500 ms off
FAST_MS:    EQU     100             ; RAM fail -> 100 ms on / 100 ms off

            ORG     0000h
RESET:      DI
            LD      A,MODEWORD
            OUT     (PPI_CTRL),A    ; mode set (also clears all outputs)

; --- RAM check at 8000h and FFFFh (no stack used) ---------------
            LD      HL,FAST_MS      ; assume fail
            LD      A,55h
            LD      (8000h),A
            LD      A,0AAh
            LD      (0FFFFh),A      ; different value elsewhere, so a floating
            LD      A,(8000h)       ; bus can't fake a pass
            CP      55h
            JR      NZ,RAMDONE
            LD      A,(0FFFFh)
            CP      0AAh
            JR      NZ,RAMDONE
            LD      HL,HALF_MS      ; both read back OK
RAMDONE:
            LD      C,0             ; C = output pattern

; --- main loop --------------------------------------------------
LOOP:       LD      A,C
            CPL                     ; 00h <-> FFh
            LD      C,A
            OUT     (PPI_PA),A      ; PA0..7  (LED)
            OUT     (PPI_PB),A      ; PB0..7
            LD      (8000h),A       ; RAM write, scope trigger
            AND     01h             ; BSR word: 0000 0001 = set PC0
            OUT     (PPI_CTRL),A    ;           0000 0000 = reset PC0

            LD      D,H             ; DE = half period in ms
            LD      E,L
DMS_LOOP:   LD      B,233           ;  7      1 ms = 4000 T @ 4 MHz
DMS_INNER:  NOP                     ;  4
            DJNZ    DMS_INNER       ; 13/8    -> 3956
            NOP                     ;  4
            CP      0               ;  7
            DEC     DE              ;  6
            LD      A,D             ;  4
            OR      E               ;  4
            JR      NZ,DMS_LOOP     ; 12
            JR      LOOP