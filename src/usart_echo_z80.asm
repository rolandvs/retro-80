; ---------------------------------------------------------------
; usart.asm - 8251 USART echo, Z80 mnemonics (translated from 8080)
; ---------------------------------------------------------------

; USART registers
USART_DATA:     EQU     00h             ; C/D = 0
USART_CMD:      EQU     01h             ; C/D = 1

                ORG     0000h
START:          LD      SP,0C000h       ; 8080: LXI H,0C000h / SPHL
                CALL    USART_INIT
; write a banner
                LD      A,48h           ; 'H'
                LD      C,A
                CALL    USART_OUT
                LD      A,45h           ; 'E'
                LD      C,A
                CALL    USART_OUT
                LD      A,4Ch           ; 'L'
                LD      C,A
                CALL    USART_OUT
                LD      A,4Ch           ; 'L'
                LD      C,A
                CALL    USART_OUT
                LD      A,4Fh           ; 'O'
                LD      C,A
                CALL    USART_OUT
                LD      A,0Dh           ; CR
                LD      C,A
                CALL    USART_OUT
                LD      A,0Ah           ; LF
                LD      C,A
                CALL    USART_OUT
LOOP:           CALL    USART_IN
                LD      C,A
                CALL    USART_OUT
                JP      LOOP
;
USART_INIT:     LD      A,00h
; Worst-case reset sequence: three 00h writes, then internal reset
                OUT     (USART_CMD),A
                OUT     (USART_CMD),A
                OUT     (USART_CMD),A
; Issue reset command
                LD      A,40h
                OUT     (USART_CMD),A
; Mode: 1 stop bit, no parity, 8 bits, clock / 16
                LD      A,4Eh
                OUT     (USART_CMD),A
; Command: RTS, error reset, RX enable, DTR, TX enable
                LD      A,37h
                OUT     (USART_CMD),A
; Clear the data register
                IN      A,(USART_DATA)
                RET
; Read character from USART -> A
USART_IN:       IN      A,(USART_CMD)   ; status
                AND     02h             ; RxRDY
                JP      Z,USART_IN
                IN      A,(USART_DATA)
                RET
; Write character in C to USART
USART_OUT:      IN      A,(USART_CMD)   ; status
                AND     01h             ; TxRDY
                JP      Z,USART_OUT
                LD      A,C
                OUT     (USART_DATA),A
                RET

