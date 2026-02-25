      *================================================================
      * COPYBOOK: ACCT-TABLE
      * In-memory account table structure
      *================================================================
       01  WS-MAX-ACCOUNTS             PIC 9(5) VALUE 10000.
       01  WS-ACCOUNT-COUNT            PIC 9(5) VALUE 0.
       01  WS-ACCOUNT-TABLE.
           05  WS-ACCOUNT-ENTRY OCCURS 10000 TIMES.
               10  WS-ACCT-ID          PIC X(8).
               10  WS-ACCT-BALANCE     PIC S9(12) COMP-3
                                       VALUE 0.
