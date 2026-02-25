       IDENTIFICATION DIVISION.
       PROGRAM-ID. BATCH-PROCESSOR.
       AUTHOR. HADRIEN-BLANC.
       DATE-WRITTEN. 2026-02-25.
      *================================================================
      * BATCH BANKING TRANSACTION PROCESSOR
      * Reads a sequential transaction file, applies credits/debits
      * to in-memory accounts, rejects overdrafts, and produces
      * balance, reject, and summary report files.
      *================================================================

       ENVIRONMENT DIVISION.

       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT TRANS-FILE
               ASSIGN TO WS-TRANS-PATH
               ORGANIZATION IS LINE SEQUENTIAL
               FILE STATUS IS WS-TRANS-STATUS.

           SELECT BALANCE-FILE
               ASSIGN TO WS-BAL-PATH
               ORGANIZATION IS LINE SEQUENTIAL
               FILE STATUS IS WS-BAL-STATUS.

           SELECT REJECT-FILE
               ASSIGN TO WS-REJ-PATH
               ORGANIZATION IS LINE SEQUENTIAL
               FILE STATUS IS WS-REJ-STATUS.

           SELECT REPORT-FILE
               ASSIGN TO WS-RPT-PATH
               ORGANIZATION IS LINE SEQUENTIAL
               FILE STATUS IS WS-RPT-STATUS.

       DATA DIVISION.

       FILE SECTION.

       FD  TRANS-FILE.
           COPY "TRANS-REC.cpy".

       FD  BALANCE-FILE.
       01  BAL-RECORD                  PIC X(80).

       FD  REJECT-FILE.
       01  REJ-RECORD                  PIC X(83).

       FD  REPORT-FILE.
       01  RPT-RECORD                  PIC X(80).

       WORKING-STORAGE SECTION.

      *--- FILE PATHS ---
       01  WS-TRANS-PATH               PIC X(256)
           VALUE "data/transactions.dat".
       01  WS-BAL-PATH                 PIC X(256)
           VALUE "output/balances.dat".
       01  WS-REJ-PATH                 PIC X(256)
           VALUE "output/rejects.dat".
       01  WS-RPT-PATH                 PIC X(256)
           VALUE "output/batch_report.txt".

      *--- FILE STATUS ---
       01  WS-TRANS-STATUS             PIC XX.
       01  WS-BAL-STATUS               PIC XX.
       01  WS-REJ-STATUS               PIC XX.
       01  WS-RPT-STATUS               PIC XX.

      *--- EOF FLAG ---
       01  WS-EOF-FLAG                 PIC 9 VALUE 0.
           88  END-OF-FILE             VALUE 1.

      *--- ACCOUNT TABLE (max 10000 accounts) ---
           COPY "ACCT-TABLE.cpy".

      *--- ACCUMULATORS ---
       01  WS-TOTAL-TRANS              PIC 9(8) VALUE 0.
       01  WS-ACCEPTED                 PIC 9(8) VALUE 0.
       01  WS-REJECTED                 PIC 9(8) VALUE 0.
       01  WS-TOTAL-CREDITS            PIC S9(12) COMP-3 VALUE 0.
       01  WS-TOTAL-DEBITS             PIC S9(12) COMP-3 VALUE 0.

      *--- WORK FIELDS ---
       01  WS-ACCT-INDEX               PIC 9(5).
       01  WS-FOUND-FLAG               PIC 9 VALUE 0.
           88  ACCOUNT-FOUND            VALUE 1.
           88  ACCOUNT-NOT-FOUND        VALUE 0.
       01  WS-NEW-BALANCE              PIC S9(12) COMP-3.
       01  WS-SORT-I                   PIC 9(5).
       01  WS-SORT-J                   PIC 9(5).
       01  WS-SORT-TEMP-ID             PIC X(8).
       01  WS-SORT-TEMP-BAL            PIC S9(12) COMP-3.
       01  WS-FORMAT-VALID             PIC 9 VALUE 1.
           88  FORMAT-OK                VALUE 1.
           88  FORMAT-BAD               VALUE 0.

      *--- OUTPUT FORMAT FIELDS ---
           COPY "OUTPUT-FMTS.cpy".

       01  WS-RPT-LINE                 PIC X(80).

      *--- DISPLAY FIELDS ---
       01  WS-DISP-TOTAL               PIC Z(7)9.
       01  WS-DISP-ACCEPTED            PIC Z(7)9.
       01  WS-DISP-REJECTED            PIC Z(7)9.
       01  WS-DISP-CREDITS             PIC Z(11)9.
       01  WS-DISP-DEBITS              PIC Z(11)9.

      *--- TIMING ---
       01  WS-START-TIME.
           05  WS-START-HH             PIC 99.
           05  WS-START-MM             PIC 99.
           05  WS-START-SS             PIC 99.
           05  WS-START-HS             PIC 99.
       01  WS-END-TIME.
           05  WS-END-HH               PIC 99.
           05  WS-END-MM               PIC 99.
           05  WS-END-SS               PIC 99.
           05  WS-END-HS               PIC 99.
       01  WS-START-MS                  PIC 9(8) VALUE 0.
       01  WS-END-MS                    PIC 9(8) VALUE 0.
       01  WS-ELAPSED-MS               PIC 9(8) VALUE 0.
       01  WS-DISP-ELAPSED             PIC Z(7)9.

       PROCEDURE DIVISION.

       0000-MAIN.
           PERFORM 1000-INIT
           PERFORM 2000-PROCESS-TRANSACTIONS
           PERFORM 3000-SORT-ACCOUNTS
           PERFORM 4000-WRITE-BALANCES
           PERFORM 5000-WRITE-REPORT
           PERFORM 9000-CLEANUP
           PERFORM 9100-SET-RETURN-CODE
           STOP RUN.

      *================================================================
      * 1000 - INITIALIZATION
      *================================================================
       1000-INIT.
           ACCEPT WS-START-TIME FROM TIME
           COMPUTE WS-START-MS =
               (WS-START-HH * 3600000) +
               (WS-START-MM * 60000) +
               (WS-START-SS * 1000) +
               (WS-START-HS * 10)

           OPEN INPUT TRANS-FILE
           IF WS-TRANS-STATUS NOT = "00"
               DISPLAY "ERROR: Cannot open transactions.dat"
               DISPLAY "File status: " WS-TRANS-STATUS
               STOP RUN
           END-IF

           OPEN OUTPUT BALANCE-FILE
           OPEN OUTPUT REJECT-FILE
           OPEN OUTPUT REPORT-FILE

           DISPLAY "BATCH PROCESSOR STARTED".

      *================================================================
      * 2000 - MAIN PROCESSING LOOP
      *================================================================
       2000-PROCESS-TRANSACTIONS.
           PERFORM UNTIL END-OF-FILE
               READ TRANS-FILE
                   AT END
                       SET END-OF-FILE TO TRUE
                   NOT AT END
                       ADD 1 TO WS-TOTAL-TRANS
                       PERFORM 2100-VALIDATE-TRANSACTION
                       IF FORMAT-OK
                           PERFORM 2200-APPLY-TRANSACTION
                       ELSE
                           PERFORM 2300-REJECT-FORMAT
                       END-IF
               END-READ
           END-PERFORM.

      *================================================================
      * 2100 - VALIDATE TRANSACTION FORMAT
      *================================================================
       2100-VALIDATE-TRANSACTION.
           SET FORMAT-OK TO TRUE

           IF NOT IS-CREDIT AND NOT IS-DEBIT
               SET FORMAT-BAD TO TRUE
           END-IF

           IF TR-AMOUNT NOT NUMERIC
               SET FORMAT-BAD TO TRUE
           END-IF

           IF TR-ID NOT NUMERIC
               SET FORMAT-BAD TO TRUE
           END-IF.

      *================================================================
      * 2200 - APPLY A VALID TRANSACTION
      *================================================================
       2200-APPLY-TRANSACTION.
           PERFORM 2210-FIND-OR-CREATE-ACCOUNT

           EVALUATE TRUE
               WHEN IS-CREDIT
                   ADD TR-AMOUNT TO
                       WS-ACCT-BALANCE(WS-ACCT-INDEX)
                   ADD TR-AMOUNT TO WS-TOTAL-CREDITS
                   ADD 1 TO WS-ACCEPTED
               WHEN IS-DEBIT
                   COMPUTE WS-NEW-BALANCE =
                       WS-ACCT-BALANCE(WS-ACCT-INDEX)
                       - TR-AMOUNT
                   IF WS-NEW-BALANCE < 0
                       PERFORM 2310-REJECT-NEGATIVE
                   ELSE
                       MOVE WS-NEW-BALANCE TO
                           WS-ACCT-BALANCE(WS-ACCT-INDEX)
                       ADD TR-AMOUNT TO WS-TOTAL-DEBITS
                       ADD 1 TO WS-ACCEPTED
                   END-IF
           END-EVALUATE.

      *================================================================
      * 2210 - FIND ACCOUNT OR CREATE IT
      *================================================================
       2210-FIND-OR-CREATE-ACCOUNT.
           SET ACCOUNT-NOT-FOUND TO TRUE

           PERFORM VARYING WS-ACCT-INDEX
               FROM 1 BY 1
               UNTIL WS-ACCT-INDEX > WS-ACCOUNT-COUNT
                  OR ACCOUNT-FOUND
               IF WS-ACCT-ID(WS-ACCT-INDEX) = TR-ACCOUNT
                   SET ACCOUNT-FOUND TO TRUE
               END-IF
           END-PERFORM

           IF ACCOUNT-FOUND
               SUBTRACT 1 FROM WS-ACCT-INDEX
           ELSE
               IF WS-ACCOUNT-COUNT >= WS-MAX-ACCOUNTS
                   DISPLAY "ERROR: Max accounts reached"
                   PERFORM 2300-REJECT-FORMAT
               ELSE
                   ADD 1 TO WS-ACCOUNT-COUNT
                   MOVE WS-ACCOUNT-COUNT TO WS-ACCT-INDEX
                   MOVE TR-ACCOUNT TO
                       WS-ACCT-ID(WS-ACCT-INDEX)
                   MOVE 0 TO WS-ACCT-BALANCE(WS-ACCT-INDEX)
               END-IF
           END-IF.

      *================================================================
      * 2300 - REJECT: FORMAT ERROR
      *================================================================
       2300-REJECT-FORMAT.
           MOVE TRANS-RECORD TO WS-RL-ORIG
           MOVE "FMT" TO WS-RL-CODE
           WRITE REJ-RECORD FROM WS-REJ-LINE
           ADD 1 TO WS-REJECTED.

      *================================================================
      * 2310 - REJECT: NEGATIVE BALANCE
      *================================================================
       2310-REJECT-NEGATIVE.
           MOVE TRANS-RECORD TO WS-RL-ORIG
           MOVE "NEG" TO WS-RL-CODE
           WRITE REJ-RECORD FROM WS-REJ-LINE
           ADD 1 TO WS-REJECTED.

      *================================================================
      * 3000 - SORT ACCOUNTS BY ID (BUBBLE SORT)
      *================================================================
       3000-SORT-ACCOUNTS.
           IF WS-ACCOUNT-COUNT > 1
               PERFORM VARYING WS-SORT-I
                   FROM 1 BY 1
                   UNTIL WS-SORT-I >= WS-ACCOUNT-COUNT
                   PERFORM VARYING WS-SORT-J
                       FROM 1 BY 1
                       UNTIL WS-SORT-J >=
                           WS-ACCOUNT-COUNT
                       IF WS-ACCT-ID(WS-SORT-J) >
                           WS-ACCT-ID(WS-SORT-J + 1)
                           MOVE WS-ACCT-ID(WS-SORT-J)
                               TO WS-SORT-TEMP-ID
                           MOVE WS-ACCT-BALANCE(WS-SORT-J)
                               TO WS-SORT-TEMP-BAL
                           MOVE WS-ACCT-ID(WS-SORT-J + 1)
                               TO WS-ACCT-ID(WS-SORT-J)
                           MOVE WS-ACCT-BALANCE(WS-SORT-J + 1)
                               TO WS-ACCT-BALANCE(WS-SORT-J)
                           MOVE WS-SORT-TEMP-ID
                               TO WS-ACCT-ID(WS-SORT-J + 1)
                           MOVE WS-SORT-TEMP-BAL
                               TO WS-ACCT-BALANCE(WS-SORT-J + 1)
                       END-IF
                   END-PERFORM
               END-PERFORM
           END-IF.

      *================================================================
      * 4000 - WRITE BALANCE FILE
      *================================================================
       4000-WRITE-BALANCES.
           PERFORM VARYING WS-ACCT-INDEX
               FROM 1 BY 1
               UNTIL WS-ACCT-INDEX > WS-ACCOUNT-COUNT
               MOVE WS-ACCT-ID(WS-ACCT-INDEX)
                   TO WS-BL-ACCT-ID
               MOVE WS-ACCT-BALANCE(WS-ACCT-INDEX)
                   TO WS-BL-BALANCE
               WRITE BAL-RECORD FROM WS-BAL-LINE
           END-PERFORM.

      *================================================================
      * 5000 - WRITE EXECUTION REPORT
      *================================================================
       5000-WRITE-REPORT.
           ACCEPT WS-END-TIME FROM TIME
           COMPUTE WS-END-MS =
               (WS-END-HH * 3600000) +
               (WS-END-MM * 60000) +
               (WS-END-SS * 1000) +
               (WS-END-HS * 10)
           COMPUTE WS-ELAPSED-MS = WS-END-MS - WS-START-MS

           MOVE WS-TOTAL-TRANS TO WS-DISP-TOTAL
           MOVE WS-ACCEPTED TO WS-DISP-ACCEPTED
           MOVE WS-REJECTED TO WS-DISP-REJECTED
           MOVE WS-TOTAL-CREDITS TO WS-DISP-CREDITS
           MOVE WS-TOTAL-DEBITS TO WS-DISP-DEBITS
           MOVE WS-ELAPSED-MS TO WS-DISP-ELAPSED

           MOVE SPACES TO WS-RPT-LINE
           MOVE "BATCH EXECUTION REPORT" TO WS-RPT-LINE
           WRITE RPT-RECORD FROM WS-RPT-LINE

           MOVE "----------------------" TO WS-RPT-LINE
           WRITE RPT-RECORD FROM WS-RPT-LINE

           STRING "Total transactions : "
               WS-DISP-TOTAL DELIMITED BY SIZE
               INTO WS-RPT-LINE
           WRITE RPT-RECORD FROM WS-RPT-LINE

           MOVE SPACES TO WS-RPT-LINE
           STRING "Accepted           : "
               WS-DISP-ACCEPTED DELIMITED BY SIZE
               INTO WS-RPT-LINE
           WRITE RPT-RECORD FROM WS-RPT-LINE

           MOVE SPACES TO WS-RPT-LINE
           STRING "Rejected           : "
               WS-DISP-REJECTED DELIMITED BY SIZE
               INTO WS-RPT-LINE
           WRITE RPT-RECORD FROM WS-RPT-LINE

           MOVE SPACES TO WS-RPT-LINE
           STRING "Total credits      : "
               WS-DISP-CREDITS DELIMITED BY SIZE
               INTO WS-RPT-LINE
           WRITE RPT-RECORD FROM WS-RPT-LINE

           MOVE SPACES TO WS-RPT-LINE
           STRING "Total debits       : "
               WS-DISP-DEBITS DELIMITED BY SIZE
               INTO WS-RPT-LINE
           WRITE RPT-RECORD FROM WS-RPT-LINE

           MOVE SPACES TO WS-RPT-LINE
           STRING "Execution time     : "
               WS-DISP-ELAPSED " ms" DELIMITED BY SIZE
               INTO WS-RPT-LINE
           WRITE RPT-RECORD FROM WS-RPT-LINE.

      *================================================================
      * 9000 - CLEANUP AND CLOSE FILES
      *================================================================
       9000-CLEANUP.
           CLOSE TRANS-FILE
           CLOSE BALANCE-FILE
           CLOSE REJECT-FILE
           CLOSE REPORT-FILE

           DISPLAY " "
           DISPLAY "BATCH PROCESSING COMPLETE"
           DISPLAY "Transactions: " WS-TOTAL-TRANS
           DISPLAY "Accepted:     " WS-ACCEPTED
           DISPLAY "Rejected:     " WS-REJECTED
           DISPLAY "See output/ for results.".

      *================================================================
      * 9100 - SET RETURN CODE FOR SHELL
      * RC=0: all accepted, RC=4: some rejected, RC=8: all rejected
      *================================================================
       9100-SET-RETURN-CODE.
           EVALUATE TRUE
               WHEN WS-REJECTED = 0
                   MOVE 0 TO RETURN-CODE
               WHEN WS-ACCEPTED = 0
                   MOVE 8 TO RETURN-CODE
               WHEN OTHER
                   MOVE 4 TO RETURN-CODE
           END-EVALUATE

           DISPLAY "RETURN-CODE: " RETURN-CODE.
