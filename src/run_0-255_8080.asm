; ---------------------------------------------------------------
; count.asm - 8080 mnemonics (runs on Z80 / uPD780C-1)
;   8255 on /IORQ, ports 00h-03h. Count 0..255 forever,
;   output on PA, PB and PC. No stack, no RAM.
; ---------------------------------------------------------------

PPI_PA:     EQU     00h
PPI_PB:     EQU     01h
PPI_PC:     EQU     02h
PPI_CTRL:   EQU     03h

            ORG     0000h
START:      DI
            MVI     A,80h           ; 8255 mode 0, PA/PB/PC all outputs
            OUT     PPI_CTRL
            XRA     A               ; A = 0
LOOP:       OUT     PPI_PA
            OUT     PPI_PB
            OUT     PPI_PC
            INR     A               ; 255 -> 0 wraps
            JMP     LOOP
