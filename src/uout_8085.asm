; ---------------------------------------------------------------
; uout.asm - send 'U' (55h) continuously, 8251 USART, 8085-safe
;   No stack, no RAM used.  8N1, clock x16.
;   Board: 8085 @ 6.144 MHz crystal (3.072 MHz CLK), fixed 19200 baud clock
;   Mode x16 assumes TxC = 307.2 kHz (= 3.072 MHz / 10). Check vs MON85 mode byte.
; ---------------------------------------------------------------

USART_DATA:     EQU     08h             ; 8251 data          (as MON85)
USART_CMD:      EQU     09h             ; 8251 cmd/status    (as MON85)

                ORG     0000h
START:          DI
; reset 8251: three 00h writes, then internal reset
                XOR     A
                OUT     (USART_CMD),A
                OUT     (USART_CMD),A
                OUT     (USART_CMD),A
                LD      A,40h           ; internal reset
                OUT     (USART_CMD),A
                LD      A,4Eh           ; mode: 1 stop, no parity, 8 bits, x16
                OUT     (USART_CMD),A
                LD      A,37h           ; command: RTS, ER, RxE, DTR, TxEN
                OUT     (USART_CMD),A

LOOP:           IN      A,(USART_CMD)   ; status
                AND     01h             ; TxRDY
                JP      Z,LOOP
                LD      A,55h           ; 'U' = 0101 0101 -> square wave on TxD
                OUT     (USART_DATA),A
                JP      LOOP
