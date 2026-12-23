' LLMTERM.BAS - Chat-style COM client for MS-DOS 6.22 / QBasic
DEFINT A-Z

CONST OUTTOP = 3
CONST OUTBOT = 19
CONST INROW = 21
CONST MAXCHATWIDTH = 50

CLS
PRINT "COM LLM Chat | Enter=Send | F2=COM1/COM2 | Esc=Quit"
LOCATE OUTTOP - 1, 1: PRINT STRING$(80, "-")
LOCATE INROW - 1, 1: PRINT STRING$(80, "=")

portNum = 1
portOpen = 0
GOSUB OpenPort

prompt$ = ""
outRow = OUTTOP
outCol = 1
lastRole = 0      ' 0 = none, 1 = remote (left), 2 = local (right)
rxLineStart = -1  ' -1 = expecting first char of incoming turn
GOSUB DrawInput

DO
    ' Receive bytes from UART without blocking
    IF portOpen THEN
        IF portNum = 1 THEN n = LOC(1) ELSE n = LOC(2)
        IF n > 0 THEN
            IF portNum = 1 THEN incoming$ = INPUT$(n, #1) ELSE incoming$ = INPUT$(n, #2)
            FOR i = 1 TO LEN(incoming$)
                ch$ = MID$(incoming$, i, 1)
                code = ASC(ch$)
                IF code = 13 OR code = 10 THEN
                    IF outCol > 1 THEN
                        outCol = 1
                        GOSUB NextRow
                    END IF
                    rxLineStart = -1
                ELSEIF code = 8 THEN
                    IF outCol > 1 THEN outCol = outCol - 1
                ELSEIF code >= 32 AND code <= 126 THEN
                    IF rxLineStart = -1 THEN
                        IF lastRole = 2 THEN
                            IF outCol > 1 THEN
                                outCol = 1
                                GOSUB NextRow
                            END IF
                            GOSUB NextRow
                        END IF
                        lastRole = 1
                        rxLineStart = 0
                        IF outCol = 1 THEN
                            LOCATE outRow, 1
                            PRINT "< ";
                            outCol = 3
                        END IF
                    END IF

                    LOCATE outRow, outCol
                    PRINT ch$;
                    outCol = outCol + 1
                    IF outCol > 80 THEN
                        outCol = 1
                        GOSUB NextRow
                        LOCATE outRow, 1
                        PRINT "  ";
                        outCol = 3
                    END IF
                END IF
            NEXT i
        END IF
    END IF

    ' Poll keyboard for prompt entry
    k$ = INKEY$
    IF k$ <> "" THEN
        IF LEN(k$) = 2 THEN
            scanCode = ASC(RIGHT$(k$, 1))
            IF scanCode = 60 THEN ' F2: toggle COM1 / COM2
                GOSUB ClosePorts
                portNum = 3 - portNum
                GOSUB OpenPort
            END IF
        ELSE
            code = ASC(k$)
            IF code = 27 THEN
                EXIT DO
            ELSEIF code = 13 THEN
                IF portOpen AND LEN(prompt$) > 0 THEN
                    IF portNum = 1 THEN PRINT #1, prompt$ ELSE PRINT #2, prompt$
                    GOSUB PrintSent
                    prompt$ = ""
                    GOSUB DrawInput
                END IF
            ELSEIF code = 8 THEN
                IF LEN(prompt$) > 0 THEN
                    prompt$ = LEFT$(prompt$, LEN(prompt$) - 1)
                    GOSUB DrawInput
                END IF
            ELSEIF code >= 32 AND code <= 126 AND LEN(prompt$) < 77 THEN
                prompt$ = prompt$ + k$
                GOSUB DrawInput
            END IF
        END IF
    END IF
LOOP

GOSUB ClosePorts
CLS
END

PrintSent:
    ' Separate turns with a blank line when switching from incoming to outgoing
    IF outCol > 1 THEN
        outCol = 1
        GOSUB NextRow
    END IF
    IF lastRole = 1 THEN
        GOSUB NextRow
    END IF
    lastRole = 2
    rxLineStart = -1

    rem$ = LTRIM$(RTRIM$(prompt$))
    firstChunk = -1
    DO WHILE LEN(rem$) > 0
        IF firstChunk THEN
            prefix$ = ""
            avail = MAXCHATWIDTH - 2
        ELSE
            prefix$ = ""
            avail = MAXCHATWIDTH
        END IF

        IF LEN(rem$) <= avail THEN
            part$ = rem$
            rem$ = ""
        ELSE
            ' Wrap on the last space within avail, otherwise hard-wrap
            cut = avail
            DO WHILE cut > 1 AND MID$(rem$, cut, 1) <> " "
                cut = cut - 1
            LOOP
            IF cut > 1 THEN
                part$ = LEFT$(rem$, cut - 1)
                rem$ = LTRIM$(MID$(rem$, cut + 1))
            ELSE
                part$ = LEFT$(rem$, avail)
                rem$ = LTRIM$(MID$(rem$, avail + 1))
            END IF
        END IF

        IF firstChunk THEN
            lineOut$ = part$ + " >"
            firstChunk = 0
        ELSE
            lineOut$ = part$
        END IF

        col = 81 - LEN(lineOut$)
        IF col < 1 THEN col = 1
        LOCATE outRow, col
        PRINT lineOut$;

        outCol = 1
        GOSUB NextRow
    LOOP
    RETURN

NextRow:
    outRow = outRow + 1
    IF outRow > OUTBOT THEN
        VIEW PRINT OUTTOP TO OUTBOT
        LOCATE OUTBOT, 1
        PRINT
        VIEW PRINT
        outRow = OUTBOT
    END IF
    RETURN

ClosePorts:
    CLOSE #1
    CLOSE #2
    portOpen = 0
    RETURN

OpenPort:
    GOSUB ClosePorts
    portErrFlag = 0
    ON ERROR GOTO PortErr
    IF portNum = 1 THEN
        OPEN "COM1:9600,N,8,1,BIN,CD0,CS0,DS0,OP0,RS" FOR RANDOM AS #1 LEN = 4096
    ELSE
        OPEN "COM2:9600,N,8,1,BIN,CD0,CS0,DS0,OP0,RS" FOR RANDOM AS #2 LEN = 4096
    END IF
    ON ERROR GOTO 0
    IF portErrFlag = 0 THEN portOpen = -1 ELSE portOpen = 0
    GOSUB DrawStatus
    RETURN

PortErr:
    portErrFlag = ERR
    RESUME NEXT

DrawStatus:
    LOCATE 1, 62
    IF portOpen THEN
        PRINT "COM"; LTRIM$(STR$(portNum)); " OPEN  ";
    ELSE
        PRINT "COM"; LTRIM$(STR$(portNum)); " ERR"; LTRIM$(STR$(portErrFlag)); " ";
    END IF
    RETURN

DrawInput:
    LOCATE INROW, 1
    PRINT "> "; prompt$; SPACE$(78 - LEN(prompt$));
    RETURN
