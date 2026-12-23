' RECVFILE.BAS - Length-framed binary/text file receiver over COM1 (MS-DOS 6.22)
DEFINT A-Z

CLS
PRINT "COM1 File Receiver (9600,N,8,1,BIN) - ESC to quit"
PRINT STRING$(80, "-")

ON ERROR GOTO OpenErr
OPEN "COM1:9600,N,8,1,BIN,CD0,CS0,DS0,OP0,RS" FOR RANDOM AS #1 LEN = 4096
ON ERROR GOTO 0

header$ = ""
state = 0          ' 0 = waiting for FILE header, 1 = receiving payload
outName$ = ""
expected& = 0
received& = 0

DO
    k$ = INKEY$
    IF k$ = CHR$(27) THEN EXIT DO

    n = LOC(1)
    IF n > 0 THEN
        buf$ = INPUT$(n, #1)

        IF state = 0 THEN
            FOR i = 1 TO LEN(buf$)
                ch$ = MID$(buf$, i, 1)
                code = ASC(ch$)
                IF code = 13 THEN
                    GOSUB ParseHeader
                    IF state = 1 THEN
                        ' Any bytes after CR in the same buffer belong to the file
                        IF i < LEN(buf$) THEN
                            rem$ = MID$(buf$, i + 1)
                            GOSUB WritePayload
                        END IF
                        EXIT FOR
                    END IF
                    header$ = ""
                ELSEIF code <> 10 THEN
                    header$ = header$ + ch$
                END IF
            NEXT i
        ELSE
            rem$ = buf$
            GOSUB WritePayload
        END IF
    END IF
LOOP

IF state = 1 THEN CLOSE #2
CLOSE #1
PRINT
PRINT "Receiver stopped."
END

ParseHeader:
    line$ = UCASE$(LTRIM$(RTRIM$(header$)))
    IF LEFT$(line$, 5) = "FILE " THEN
        rest$ = LTRIM$(MID$(line$, 6))
        sp = INSTR(rest$, " ")
        IF sp > 0 THEN
            outName$ = LEFT$(rest$, sp - 1)
            expected& = VAL(MID$(rest$, sp + 1))
            IF LEN(outName$) > 0 AND expected& > 0 THEN
                OPEN outName$ FOR OUTPUT AS #2
                CLOSE #2
                OPEN outName$ FOR BINARY AS #2
                received& = 0
                state = 1
                PRINT "Receiving "; outName$; " ("; expected&; " bytes)..."
            END IF
        END IF
    END IF
    RETURN

WritePayload:
    need& = expected& - received&
    IF need& <= 0 THEN RETURN
    IF LEN(rem$) > need& THEN
        chunk$ = LEFT$(rem$, need&)
    ELSE
        chunk$ = rem$
    END IF
    PUT #2, , chunk$
    received& = received& + LEN(chunk$)
    LOCATE CSRLIN, 1
    PRINT "Progress: "; received&; " / "; expected&; " bytes";

    IF received& >= expected& THEN
        CLOSE #2
        state = 0
        header$ = ""
        PRINT
        PRINT "Saved "; outName$; " OK."
    END IF
    RETURN

OpenErr:
    e = ERR
    CLOSE #1
    PRINT
    PRINT "COM1 open error:"; e
    END
