      *================================================================
      * COPYBOOK: TRANS-REC
      * Transaction record layout for input file
      *================================================================
       01  TRANS-RECORD.
           05  TR-ID                   PIC 9(6).
           05  TR-ACCOUNT              PIC X(8).
           05  TR-TYPE                 PIC X(1).
               88  IS-CREDIT             VALUE "+".
               88  IS-DEBIT              VALUE "-".
           05  TR-AMOUNT               PIC 9(8).
           05  TR-DATE                 PIC 9(8).
           05  TR-FILLER               PIC X(49).
