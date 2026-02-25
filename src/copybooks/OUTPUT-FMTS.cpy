      *================================================================
      * COPYBOOK: OUTPUT-FMTS
      * Output record formats for balances and rejects
      *================================================================
       01  WS-BAL-LINE.
           05  WS-BL-ACCT-ID           PIC X(8).
           05  WS-BL-BALANCE           PIC 9(12).

       01  WS-REJ-LINE.
           05  WS-RL-ORIG              PIC X(80).
           05  WS-RL-CODE              PIC X(3).
