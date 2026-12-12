; ---------------------------------------------------------------
; zmon.asm v1.1 - tiny ROM monitor, bit-banged serial on an 82C55
;   CPU    : Z80 (uPD780C-1) @ 4.000 MHz, no wait states, DI
;   ROM    : 0000-7FFF    RAM: 8000-FFFF
;   82C55  : ports 00h-03h (/CS = /IORQ, A1:A0)
;   TX     : PB0 (pin 18), RX: PC7 (pin 10), 5 V TTL, idle high
;   LED    : PA0 on = monitor running
;   Serial : 9600 baud 8N1 (bit = 416 T-states)
;
;   RAM use: FF00-FF3F line buffer, FF40 error count, FF42-FF51
;            saved registers, FF52 HEX-out end, monitor stack below
;            FF00.  Free for programs: 8000-FDFF (user stack FE00 down).
;
;   Commands (hex numbers, upper or lower case):
;     D aaaa [bbbb]   dump memory (default 128 bytes)
;     E aaaa bb bb .. enter bytes at aaaa
;     G [aaaa]        run at aaaa (or saved PC) with the saved registers;
;                     RET -> back to monitor, registers saved and shown
;     R               show registers
;     R rr xxxx       set register (AF BC DE HL IX IY SP PC)
;     X aaaa bbbb     write aaaa-bbbb as Intel HEX
;     RST 38h (FF) in a program = breakpoint: registers saved and shown
;     L               load Intel HEX (Esc aborts)
;     I pp            read port pp
;     O pp bb         write bb to port pp
;     ?               help
; ---------------------------------------------------------------

PPI_PA:     EQU     00h
PPI_PB:     EQU     01h
PPI_PC:     EQU     02h
PPI_CTRL:   EQU     03h
PPI_MODE:   EQU     88h             ; PA out, PB out, PC4-7 in, PC0-3 out

TX_N:       EQU     26              ; TX bit delay
TX_S:       EQU     27              ; TX start bit delay
RX_N:       EQU     25              ; RX bit delay
RX_S:       EQU     41              ; RX start edge -> middle of bit 0

STACK:      EQU     0FF00h
LINBUF:     EQU     0FF00h          ; 64 bytes
LINMAX:     EQU     63
ERRCNT:     EQU     0FF40h
REGS:       EQU     0FF42h          ; saved user registers, 2 bytes each:
REG_AF:     EQU     0FF42h          ;   F at FF42, A at FF43
REG_BC:     EQU     0FF44h
REG_DE:     EQU     0FF46h
REG_HL:     EQU     0FF48h
REG_IX:     EQU     0FF4Ah
REG_IY:     EQU     0FF4Ch
REG_SP:     EQU     0FF4Eh
REG_PC:     EQU     0FF50h
XEND:       EQU     0FF52h          ; X command end address
USRSTK:     EQU     0FE00h          ; default user SP

CR:         EQU     0Dh
LF:         EQU     0Ah
BS:         EQU     08h
DEL:        EQU     7Fh
ESC:        EQU     1Bh

            ORG     0000h
RESET:      JP      INIT            ; 3 bytes
            DEFS    35h             ; pad 0003h-0037h
RST38:      JP      BRK             ; 0038h: RST 38h = breakpoint

INIT:       DI
            LD      SP,STACK
            LD      A,PPI_MODE
            OUT     (PPI_CTRL),A    ; outputs go low for ~7 us
            LD      A,0FFh
            OUT     (PPI_PB),A      ; TX idle high
            OUT     (PPI_PA),A      ; LED on
            LD      B,0             ; ~0.23 s idle line
IDLE1:      LD      D,0
IDLE2:      DEC     D
            JP      NZ,IDLE2
            DJNZ    IDLE1
            LD      HL,REGS         ; clear saved registers
            LD      B,16
CLRREG:     LD      (HL),0
            INC     HL
            DJNZ    CLRREG
            LD      HL,USRSTK
            LD      (REG_SP),HL
            LD      HL,8000h
            LD      (REG_PC),HL
            LD      HL,MSG_HELLO
            CALL    PUTS

; ---------------------------------------------------------------
; command loop
; ---------------------------------------------------------------
PROMPT:     LD      SP,STACK
            LD      A,'>'
            CALL    PUTC
            CALL    GETLINE         ; HL -> LINBUF, upper case, 0-terminated
            CALL    SKIPSP
            LD      A,(HL)
            OR      A
            JR      Z,PROMPT
            INC     HL
            CP      'D'
            JP      Z,CMD_D
            CP      'E'
            JP      Z,CMD_E
            CP      'G'
            JP      Z,CMD_G
            CP      'L'
            JP      Z,CMD_L
            CP      'I'
            JP      Z,CMD_I
            CP      'O'
            JP      Z,CMD_O
            CP      'R'
            JP      Z,CMD_R
            CP      'X'
            JP      Z,CMD_X
            CP      '?'
            JP      Z,CMD_HLP
ERROR:      LD      HL,MSG_ERR
            CALL    PUTS
            JP      PROMPT

; --- ? : help ----------------------------------------------------
CMD_HLP:    LD      HL,MSG_HELP
            CALL    PUTS
            JP      PROMPT

; --- D aaaa [bbbb] : dump ----------------------------------------
CMD_D:      CALL    GETHEX          ; DE = start
            JP      C,ERROR
            PUSH    DE
            CALL    GETHEX          ; DE = end (optional)
            POP     HL              ; HL = start
            JR      NC,CDLINE
            PUSH    HL
            LD      DE,007Fh
            ADD     HL,DE
            EX      DE,HL           ; DE = start + 7Fh
            POP     HL
CDLINE:     CALL    PHEX4           ; "aaaa:"
            LD      A,':'
            CALL    PUTC
            PUSH    HL
            LD      B,16
CDHEX:      CALL    SPACE           ; " bb" x 16
            LD      A,(HL)
            CALL    PHEX2
            INC     HL
            DJNZ    CDHEX
            CALL    SPACE
            CALL    SPACE
            POP     HL
            LD      B,16
CDASC:      LD      A,(HL)          ; ASCII column
            CP      ' '
            JR      C,CDDOT
            CP      DEL
            JR      C,CDCHR
CDDOT:      LD      A,'.'
CDCHR:      CALL    PUTC
            INC     HL
            DJNZ    CDASC
            CALL    CRLF
            LD      A,H             ; wrapped past FFFF?
            OR      L
            JP      Z,PROMPT
            PUSH    DE
            PUSH    HL
            EX      DE,HL
            OR      A
            SBC     HL,DE           ; end - next
            POP     HL
            POP     DE
            JP      C,PROMPT        ; next > end: done
            JR      CDLINE

; --- E aaaa bb bb ... : enter bytes ------------------------------
CMD_E:      CALL    GETHEX          ; DE = address
            JP      C,ERROR
            PUSH    DE              ; (SP) = address
CE1:        CALL    GETHEX          ; DE = byte
            JR      C,CE2
            EX      (SP),HL         ; HL = address, (SP) = line pointer
            LD      (HL),E
            INC     HL
            EX      (SP),HL
            JR      CE1
CE2:        POP     DE
            LD      A,(HL)          ; must be at end of line
            OR      A
            JP      NZ,ERROR
            JP      PROMPT

; --- G [aaaa] : run with saved registers ------------------------
; User stack gets the monitor re-entry address (MRET), so a plain
; RET in the program comes back here with all registers saved.
CMD_G:      CALL    GETHEX
            JR      C,CG1           ; no address: use saved PC
            LD      (REG_PC),DE
CG1:        LD      HL,(REG_SP)
            LD      DE,MRET
            DEC     HL
            LD      (HL),D
            DEC     HL
            LD      (HL),E          ; push MRET on user stack
            LD      DE,(REG_PC)
            DEC     HL
            LD      (HL),D
            DEC     HL
            LD      (HL),E          ; push start address
            LD      SP,HL
            LD      IX,(REG_IX)
            LD      IY,(REG_IY)
            LD      BC,(REG_BC)
            LD      DE,(REG_DE)
            LD      HL,(REG_AF)
            PUSH    HL
            POP     AF
            LD      HL,(REG_HL)
            RET                     ; -> start address

; program did RET: save registers (PC stays = start address)
MRET:       LD      (REG_HL),HL
            LD      (REG_SP),SP     ; SP after the RET = SP at start
            LD      SP,STACK
            CALL    SAVE
            CALL    CRLF
            JR      SHOWIT

; RST 38h breakpoint: PC = address of the FF byte
BRK:        LD      (REG_HL),HL
            POP     HL              ; return address = FF byte + 1
            DEC     HL              ; (POP/DEC/LD keep the flags)
            LD      (REG_PC),HL
            LD      (REG_SP),SP     ; SP as before the RST
            LD      SP,STACK
            CALL    SAVE
            LD      HL,MSG_BRK
            CALL    PUTS
SHOWIT:     CALL    SHOWREG
            JP      PROMPT

SAVE:       PUSH    AF              ; save AF BC DE IX IY (HL, SP, PC
            POP     HL              ; are saved by the caller)
            LD      (REG_AF),HL
            LD      (REG_BC),BC
            LD      (REG_DE),DE
            LD      (REG_IX),IX
            LD      (REG_IY),IY
            RET

; --- R [rr xxxx] : show / set register ----------------------------
CMD_R:      CALL    SKIPSP
            LD      A,(HL)
            OR      A
            JR      Z,CR5           ; no argument: show
            LD      D,A             ; D,E = register name
            INC     HL
            LD      E,(HL)
            INC     HL
            PUSH    HL              ; line pointer
            LD      HL,REGNAM
            LD      BC,REGS
CR1:        LD      A,(HL)
            OR      A
            JR      Z,CRBAD         ; not in table
            CP      D
            JR      NZ,CR2
            INC     HL
            LD      A,(HL)
            DEC     HL
            CP      E
            JR      Z,CR3
CR2:        INC     HL
            INC     HL
            INC     BC
            INC     BC
            JR      CR1
CR3:        POP     HL              ; line pointer
            PUSH    BC              ; -> saved register
            CALL    GETHEX
            POP     HL
            JP      C,ERROR
            LD      (HL),E
            INC     HL
            LD      (HL),D
CR5:        CALL    SHOWREG
            JP      PROMPT
CRBAD:      POP     HL
            JP      ERROR

; SHOWREG: "AF=xxxx BC=xxxx ... PC=xxxx  SZ-H-PNC"
SHOWREG:    LD      HL,REGNAM
            LD      DE,REGS
            LD      B,8
SR1:        LD      A,(HL)
            CALL    PUTC
            INC     HL
            LD      A,(HL)
            CALL    PUTC
            INC     HL
            LD      A,'='
            CALL    PUTC
            PUSH    HL
            EX      DE,HL           ; HL -> saved value
            LD      E,(HL)
            INC     HL
            LD      D,(HL)
            INC     HL
            EX      DE,HL           ; HL = value, DE -> next
            CALL    PHEX4
            POP     HL
            CALL    SPACE
            DJNZ    SR1
            CALL    SPACE
            LD      A,(REG_AF)      ; F
            LD      C,A
            LD      HL,FLGNAM
            LD      B,8
SR2:        LD      A,(HL)
            SLA     C               ; flag bit 7..0 -> carry
            JR      C,SR3
            LD      A,'-'
SR3:        CALL    PUTC
            INC     HL
            DJNZ    SR2
            JP      CRLF

; --- X aaaa bbbb : Intel HEX out, 16 bytes per record -------------
CMD_X:      CALL    GETHEX
            JP      C,ERROR
            PUSH    DE
            CALL    GETHEX
            POP     HL              ; HL = start
            JP      C,ERROR
            LD      (XEND),DE
XREC:       LD      DE,(XEND)
            EX      DE,HL           ; HL = end, DE = current
            OR      A
            SBC     HL,DE           ; end - current
            EX      DE,HL           ; HL = current, DE = bytes left - 1
            JR      C,XEOF          ; current > end
            LD      A,D
            OR      A
            JR      NZ,X16
            LD      A,E
            CP      16
            JR      NC,X16
            INC     A               ; 1..16
            JR      XGO
X16:        LD      A,16
XGO:        LD      B,A             ; byte count
            LD      A,':'
            CALL    PUTC
            LD      C,0             ; checksum
            LD      A,B
            CALL    XBYTE           ; length
            LD      A,H
            CALL    XBYTE           ; address
            LD      A,L
            CALL    XBYTE
            XOR     A
            CALL    XBYTE           ; type 00
XDAT:       LD      A,(HL)
            CALL    XBYTE
            INC     HL
            DJNZ    XDAT
            XOR     A
            SUB     C               ; checksum = -sum
            CALL    PHEX2
            CALL    CRLF
            LD      A,H
            OR      L
            JR      NZ,XREC         ; stop if wrapped past FFFF
XEOF:       LD      HL,MSG_EOF
            CALL    PUTS
            JP      PROMPT

XBYTE:      PUSH    AF              ; print A as hex, add to checksum C
            ADD     A,C
            LD      C,A
            POP     AF
            JP      PHEX2

; --- I pp : input port -------------------------------------------
CMD_I:      CALL    GETHEX
            JP      C,ERROR
            LD      C,E
            IN      A,(C)
            CALL    PHEX2
            CALL    CRLF
            JP      PROMPT

; --- O pp bb : output port ---------------------------------------
CMD_O:      CALL    GETHEX
            JP      C,ERROR
            PUSH    DE
            CALL    GETHEX
            POP     BC              ; C = port
            JP      C,ERROR
            OUT     (C),E
            JP      PROMPT

; --- L : Intel HEX load ------------------------------------------
; Record types 00 (data) and 01 (end). Others are read and skipped.
; No echo while loading. Esc or Ctrl-C aborts.
CMD_L:      XOR     A
            LD      (ERRCNT),A
LDREC:      CALL    GETC
            CP      ESC
            JP      Z,PROMPT
            CP      03h
            JP      Z,PROMPT
            CP      ':'
            JR      NZ,LDREC        ; skip CR, LF, anything else
            LD      C,0             ; checksum
            CALL    GETHB           ; length
            LD      B,A
            CALL    GETHB           ; address high
            LD      H,A
            CALL    GETHB           ; address low
            LD      L,A
            CALL    GETHB           ; type
            CP      01h
            JR      Z,LDEOF
            OR      A
            JR      NZ,LDSKIP
            LD      A,B
            OR      A
            JR      Z,LDCHK
LDDATA:     CALL    GETHB
            LD      (HL),A
            INC     HL
            DJNZ    LDDATA
            JR      LDCHK
LDSKIP:     LD      A,B
            OR      A
            JR      Z,LDCHK
LDSK1:      CALL    GETHB
            DJNZ    LDSK1
LDCHK:      CALL    GETHB           ; checksum byte: sum must be 0
            LD      A,C
            OR      A
            JR      Z,LDREC
            CALL    LDERR
            JR      LDREC
LDEOF:      CALL    GETHB           ; checksum of end record
            LD      A,C
            OR      A
            CALL    NZ,LDERR
            LD      A,(ERRCNT)
            OR      A
            LD      HL,MSG_OK
            JR      Z,LDMSG
            LD      HL,MSG_CKERR
LDMSG:      CALL    PUTS
            JP      PROMPT

LDERR:      LD      A,(ERRCNT)
            INC     A
            JR      Z,LDERR1        ; stick at FFh
            LD      (ERRCNT),A
LDERR1:     RET

; GETHB: two hex chars from serial -> A, C = C + A.  Uses D.
GETHB:      CALL    GETC
            CALL    HEXNIB
            JR      C,GHBBAD
            RLCA
            RLCA
            RLCA
            RLCA
            LD      D,A
            CALL    GETC
            CALL    HEXNIB
            JR      C,GHBBAD
            OR      D
            LD      D,A
            ADD     A,C
            LD      C,A
            LD      A,D
            RET
GHBBAD:     CALL    LDERR
            XOR     A
            RET

; ---------------------------------------------------------------
; line input with echo, backspace, upper case. Returns HL = LINBUF.
; ---------------------------------------------------------------
GETLINE:    LD      HL,LINBUF
            LD      B,0             ; character count
GL1:        CALL    GETC
            CP      CR
            JR      Z,GLEND
            CP      BS
            JR      Z,GLBS
            CP      DEL
            JR      Z,GLBS
            CP      ' '
            JR      C,GL1           ; ignore other control chars
            LD      C,A
            LD      A,B
            CP      LINMAX
            JR      NC,GL1          ; buffer full
            LD      A,C
            CP      'a'
            JR      C,GL2
            CP      7Bh             ; 'z' + 1
            JR      NC,GL2
            SUB     20h             ; to upper case
GL2:        LD      (HL),A
            INC     HL
            INC     B
            CALL    PUTC            ; echo
            JR      GL1
GLBS:       LD      A,B
            OR      A
            JR      Z,GL1
            DEC     HL
            DEC     B
            LD      A,BS
            CALL    PUTC
            LD      A,' '
            CALL    PUTC
            LD      A,BS
            CALL    PUTC
            JR      GL1
GLEND:      LD      (HL),0
            CALL    CRLF
            LD      HL,LINBUF
            RET

; ---------------------------------------------------------------
; parsing
; ---------------------------------------------------------------
SKIPSP:     LD      A,(HL)
            CP      ' '
            RET     NZ
            INC     HL
            JR      SKIPSP

; GETHEX: hex number at (HL) -> DE, HL past it. Carry = no digits.
GETHEX:     CALL    SKIPSP
            LD      DE,0
            LD      A,(HL)
            CALL    HEXNIB
            RET     C
GH1:        EX      DE,HL           ; HL = value, DE = pointer
            ADD     HL,HL
            ADD     HL,HL
            ADD     HL,HL
            ADD     HL,HL
            OR      L
            LD      L,A
            EX      DE,HL
            INC     HL
            LD      A,(HL)
            CALL    HEXNIB
            JR      NC,GH1
            OR      A               ; clear carry
            RET

; HEXNIB: ASCII hex digit in A -> 0..15, carry = not a hex digit
HEXNIB:     CP      'a'
            JR      C,HN1
            SUB     20h
HN1:        CP      '0'
            JR      C,HNBAD
            CP      3Ah             ; '9' + 1
            JR      C,HNDIG
            CP      'A'
            JR      C,HNBAD
            CP      47h             ; 'F' + 1
            JR      NC,HNBAD
            SUB     37h             ; 'A' - 10
            RET
HNDIG:      SUB     '0'
            RET
HNBAD:      SCF
            RET

; ---------------------------------------------------------------
; output helpers (all keep BC, DE, HL)
; ---------------------------------------------------------------
PUTS:       LD      A,(HL)          ; HL -> 0-terminated string
            OR      A
            RET     Z
            CALL    PUTC
            INC     HL
            JR      PUTS

CRLF:       LD      A,CR
            CALL    PUTC
            LD      A,LF
            JP      PUTC

SPACE:      LD      A,' '
            JP      PUTC

PHEX4:      LD      A,H             ; HL as 4 hex digits
            CALL    PHEX2
            LD      A,L
PHEX2:      PUSH    AF              ; A as 2 hex digits
            RRCA
            RRCA
            RRCA
            RRCA
            CALL    PHEXN
            POP     AF
PHEXN:      AND     0Fh
            ADD     A,'0'
            CP      3Ah
            JR      C,PHN1
            ADD     A,7
PHN1:       JP      PUTC

; ---------------------------------------------------------------
; PUTC: send A, 9600 8N1 on PB0. Keeps all registers except F.
; OUT-to-OUT: start->d0 415 T, other bits 416 T (ideal 416.67).
; CY=1 before 9 x RRA-through-carry: the 9th bit sent is the stop bit.
; ---------------------------------------------------------------
PUTC:       PUSH    BC
            PUSH    DE
            LD      C,A
            XOR     A               ;  4
            OUT     (PPI_PB),A      ; 11  start bit
            LD      A,C             ;  4
            SCF                     ;  4
            LD      B,9             ;  7
            LD      D,TX_S          ;  7
PUTC1:      DEC     D               ;  4
            JP      NZ,PUTC1        ; 10  27 x 14 = 378
            NOP                     ;  4  -> 415
PUTC2:      OUT     (PPI_PB),A      ; 11
            RRA                     ;  4
            LD      D,TX_N          ;  7
PUTC3:      DEC     D               ;  4
            JP      NZ,PUTC3        ; 10  26 x 14 = 364
            NOP                     ;  4
            NOP                     ;  4
            NOP                     ;  4
            NOP                     ;  4
            DEC     B               ;  4
            JP      NZ,PUTC2        ; 10  -> 416
            LD      A,C
            POP     DE
            POP     BC
            RET

; ---------------------------------------------------------------
; GETC: wait for a char on PC7, return it in A. Keeps BC, DE, HL.
; Returns right after the 8th data sample, ~1.5 bit (~620 T) before
; the next start bit can arrive: enough to process a byte at full
; speed (Intel HEX load needs no character delay).
; ---------------------------------------------------------------
GETC:       PUSH    BC
            PUSH    DE
GETC0:      IN      A,(PPI_PC)      ; wait for line high first: we may be
            RLA                     ; called while the previous char's
            JP      NC,GETC0        ; bit 7 (=0) is still on the line
GETC1:      IN      A,(PPI_PC)      ; 11
            RLA                     ;  4  CY = PC7
            JP      C,GETC1         ; 10  25 T poll
            LD      B,8             ;  7
            LD      D,RX_S          ;  7
GETC2:      DEC     D               ;  4
            JP      NZ,GETC2        ; 10  41 x 14 = 574 -> 613 T to 1st sample
GETC3:      IN      A,(PPI_PC)      ; 11  sample
            RLA                     ;  4
            LD      A,E             ;  4
            RRA                     ;  4  bit -> E, LSB first
            LD      E,A             ;  4
            DEC     B               ;  4
            JP      Z,GETC5         ; 10
            LD      D,RX_N          ;  7
GETC4:      DEC     D               ;  4
            JP      NZ,GETC4        ; 10  25 x 14 = 350
            NOP                     ;  4
            NOP                     ;  4
            JP      GETC3           ; 10  -> 416
GETC5:      LD      A,E
            POP     DE
            POP     BC
            RET

; ---------------------------------------------------------------
MSG_HELLO:  DEFB    CR,LF
            DEFM    "ZMON 1.1  Z80 4MHz  9600 8N1 bit-bang"
            DEFB    CR,LF,0
MSG_ERR:    DEFM    "?"
            DEFB    CR,LF,0
MSG_OK:     DEFM    "OK"
            DEFB    CR,LF,0
MSG_CKERR:  DEFM    "CHECKSUM ERROR"
            DEFB    CR,LF,0
MSG_BRK:    DEFB    CR,LF
            DEFM    "BREAK"
            DEFB    CR,LF,0
MSG_EOF:    DEFM    ":00000001FF"
            DEFB    CR,LF,0
REGNAM:     DEFM    "AFBCDEHLIXIYSPPC"
            DEFB    0
FLGNAM:     DEFM    "SZ5H3PNC"      ; F bits 7..0 (5 and 3 undocumented)
MSG_HELP:   DEFM    "D aaaa [bbbb]   dump"
            DEFB    CR,LF
            DEFM    "E aaaa bb ..    enter bytes"
            DEFB    CR,LF
            DEFM    "G [aaaa]        run (RET = back)"
            DEFB    CR,LF
            DEFM    "R [rr xxxx]     show/set registers"
            DEFB    CR,LF
            DEFM    "X aaaa bbbb     write Intel HEX"
            DEFB    CR,LF
            DEFM    "L               load Intel HEX"
            DEFB    CR,LF
            DEFM    "I pp            input port"
            DEFB    CR,LF
            DEFM    "O pp bb         output port"
            DEFB    CR,LF
            DEFM    "RAM free: 8000-FDFF"
            DEFB    CR,LF,0
