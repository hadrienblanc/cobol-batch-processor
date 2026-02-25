# COBOL Explained for Software Engineers

A guided walkthrough of every COBOL concept used in this project,
with direct references to our source code.

---

## Table of Contents

1. [Program Structure: The Four Divisions](#1-program-structure-the-four-divisions)
2. [Column Layout: Why Indentation Matters](#2-column-layout-why-indentation-matters)
3. [PIC Clauses: Defining Data Types](#3-pic-clauses-defining-data-types)
4. [COMP-3: Packed Decimal](#4-comp-3-packed-decimal)
5. [Level Numbers: Building Data Hierarchies](#5-level-numbers-building-data-hierarchies)
6. [88-Level Conditions: Named Booleans](#6-88-level-conditions-named-booleans)
7. [OCCURS: Arrays in COBOL](#7-occurs-arrays-in-cobol)
8. [FILE SECTION: Sequential File I/O](#8-file-section-sequential-file-io)
9. [PERFORM: Loops and Subroutines](#9-perform-loops-and-subroutines)
10. [EVALUATE: The Switch/Case Statement](#10-evaluate-the-switchcase-statement)
11. [COPY: Copybooks (Shared Headers)](#11-copy-copybooks-shared-headers)
12. [STRING: Concatenation](#12-string-concatenation)
13. [Arithmetic Verbs: ADD, SUBTRACT, COMPUTE](#13-arithmetic-verbs-add-subtract-compute)
14. [MOVE: Assignment](#14-move-assignment)
15. [RETURN-CODE: Exit Status](#15-return-code-exit-status)
16. [ACCEPT FROM TIME: System Clock](#16-accept-from-time-system-clock)
17. [Paragraph Naming: Mainframe Conventions](#17-paragraph-naming-mainframe-conventions)
18. [Display Pictures: Formatting Output](#18-display-pictures-formatting-output)

---

## 1. Program Structure: The Four Divisions

Every COBOL program is split into exactly four divisions, always in this order:

```cobol
IDENTIFICATION DIVISION.    -- Who am I?
ENVIRONMENT DIVISION.       -- What files do I use?
DATA DIVISION.              -- What variables do I have?
PROCEDURE DIVISION.         -- What do I do?
```

**In our code** (`src/batch_processor.cbl`):

- **IDENTIFICATION** (line 1-4): Program name, author, date.
- **ENVIRONMENT** (line 12-34): Maps logical file names to physical paths.
- **DATA** (line 36-124): All variables, file layouts, accumulators.
- **PROCEDURE** (line 126-409): All the executable logic.

**Key insight**: There is no way to declare a variable inside a function.
Every single variable in the entire program lives in the DATA DIVISION.
This is the most fundamental difference with modern languages.

---

## 2. Column Layout: Why Indentation Matters

COBOL was designed for 80-column punch cards. Columns have meaning:

```
Columns 1-6    Sequence numbers (optional, ignored by compiler)
Column  7      Indicator: * = comment, - = continuation, D = debug
Columns 8-11   Area A: division headers, section headers, level 01/77
Columns 12-72  Area B: everything else (statements, subordinate levels)
Columns 73-80  Identification (ignored by compiler)
```

**In our code**, every comment starts with `*` in column 7:

```cobol
      *================================================================
      * BATCH BANKING TRANSACTION PROCESSOR
      *================================================================
```

And `01` level items start in Area A (column 8), while `05`/`10` levels
and statements are in Area B (column 12+):

```cobol
       01  TRANS-RECORD.                    <-- Area A
           05  TR-ID         PIC 9(6).      <-- Area B
           05  TR-ACCOUNT    PIC X(8).      <-- Area B
```

**Key insight**: If you put a statement in the wrong column, the compiler
will reject it. This is not cosmetic -- it is syntactic.

---

## 3. PIC Clauses: Defining Data Types

`PIC` (PICTURE) defines the type and size of a variable. There are no
`int`, `string`, or `float` types. Everything is defined by its picture.

| PIC Pattern | Meaning | Modern equivalent |
|-------------|---------|-------------------|
| `PIC 9(6)` | 6 numeric digits | `int` (max 999999) |
| `PIC X(8)` | 8 alphanumeric characters | `char[8]` / `string` |
| `PIC XX` | 2 alphanumeric characters | shorthand for `X(2)` |
| `PIC S9(12)` | Signed 12-digit number | `long` (can be negative) |
| `PIC 99` | 2-digit number | shorthand for `9(2)` |

**In our code** (`TRANS-REC.cpy`):

```cobol
05  TR-ID        PIC 9(6).     -- 6-digit transaction ID
05  TR-ACCOUNT   PIC X(8).     -- 8-char account ID (letters + digits)
05  TR-AMOUNT    PIC 9(8).     -- 8-digit amount in cents
```

**Key insight**: A `PIC 9(6)` field that receives the value `42` becomes
`000042`. COBOL always pads to the declared size. There is no dynamic sizing.

---

## 4. COMP-3: Packed Decimal

`COMP-3` stores numbers in Binary-Coded Decimal (BCD) format:
each byte holds two digits, plus a half-byte sign nibble.

```cobol
01  WS-ACCT-BALANCE  PIC S9(12) COMP-3 VALUE 0.
```

This stores a signed 12-digit number in just 7 bytes
(12 digits / 2 + 1 sign nibble = 7 bytes), instead of 12 bytes in display format.

**Why it matters**: On mainframes, COMP-3 is the standard for financial
calculations. It avoids floating-point rounding errors entirely.
`0.1 + 0.2 == 0.3` is always true with packed decimal.

**In our code** (`ACCT-TABLE.cpy`, line 10-11):

```cobol
10  WS-ACCT-BALANCE  PIC S9(12) COMP-3 VALUE 0.
```

All monetary accumulators use COMP-3:

```cobol
01  WS-TOTAL-CREDITS  PIC S9(12) COMP-3 VALUE 0.
01  WS-TOTAL-DEBITS   PIC S9(12) COMP-3 VALUE 0.
```

**Key insight**: Banks don't use `float` or `double` for money.
They use packed decimal. This is why COBOL is still used in finance.

---

## 5. Level Numbers: Building Data Hierarchies

COBOL uses level numbers (01 to 49) to create nested data structures.
Think of it as a tree where lower numbers are parents.

```
01  = root record (like a struct)
  05  = first-level field (like a struct member)
    10  = sub-field (like a nested struct member)
```

**In our code** (`ACCT-TABLE.cpy`):

```cobol
01  WS-ACCOUNT-TABLE.                              -- the struct
    05  WS-ACCOUNT-ENTRY OCCURS 10000 TIMES.       -- array of entries
        10  WS-ACCT-ID       PIC X(8).             -- entry.id
        10  WS-ACCT-BALANCE  PIC S9(12) COMP-3.    -- entry.balance
```

Equivalent in C:

```c
struct account_table {
    struct {
        char id[8];
        long balance;  // packed decimal in reality
    } entries[10000];
} ws_account_table;
```

**In our code** (timing structure, `batch_processor.cbl` line 111-115):

```cobol
01  WS-START-TIME.
    05  WS-START-HH   PIC 99.
    05  WS-START-MM   PIC 99.
    05  WS-START-SS   PIC 99.
    05  WS-START-HS   PIC 99.
```

The parent `WS-START-TIME` is a group item that contains all 8 bytes.
Each child (`HH`, `MM`, `SS`, `HS`) is a slice of those bytes.
This is closer to a C `union` than a `struct` -- the children are
views into the parent's memory, not separate allocations.

---

## 6. 88-Level Conditions: Named Booleans

Level 88 is special. It declares a named condition on its parent variable.
It does not occupy memory -- it is a compile-time alias.

```cobol
01  WS-FOUND-FLAG        PIC 9 VALUE 0.
    88  ACCOUNT-FOUND       VALUE 1.
    88  ACCOUNT-NOT-FOUND   VALUE 0.
```

Now instead of:

```cobol
IF WS-FOUND-FLAG = 1        -- magic number
```

You write:

```cobol
IF ACCOUNT-FOUND             -- self-documenting
```

And to set it:

```cobol
SET ACCOUNT-FOUND TO TRUE    -- sets WS-FOUND-FLAG to 1
```

**In our code** (`TRANS-REC.cpy`, line 8-10):

```cobol
05  TR-TYPE              PIC X(1).
    88  IS-CREDIT           VALUE "+".
    88  IS-DEBIT            VALUE "-".
```

Used in validation (`batch_processor.cbl` line 187):

```cobol
IF NOT IS-CREDIT AND NOT IS-DEBIT
    SET FORMAT-BAD TO TRUE
END-IF
```

**Key insight**: 88-levels are one of COBOL's best features. They eliminate
magic values scattered across your code. In modern terms, they are like
named constants tied to a specific variable, with built-in getter/setter.

---

## 7. OCCURS: Arrays in COBOL

`OCCURS` declares a fixed-size array. There is no dynamic allocation.

```cobol
05  WS-ACCOUNT-ENTRY OCCURS 10000 TIMES.
    10  WS-ACCT-ID       PIC X(8).
    10  WS-ACCT-BALANCE  PIC S9(12) COMP-3.
```

Access uses parenthesized subscripts (1-based, not 0-based):

```cobol
MOVE TR-ACCOUNT TO WS-ACCT-ID(WS-ACCT-INDEX)
ADD TR-AMOUNT TO WS-ACCT-BALANCE(3)
```

**In our code**, the account table (`ACCT-TABLE.cpy`) allocates 10,000 slots
at compile time. The counter `WS-ACCOUNT-COUNT` tracks how many are used.

**Key insight**: There is no `malloc`, no `ArrayList`, no resizing.
You declare the maximum size upfront. This is why mainframe programs
have hard limits -- and why those limits are always documented.

---

## 8. FILE SECTION: Sequential File I/O

COBOL's file handling is built into the language, not a library.

### Step 1: Declare in ENVIRONMENT DIVISION

```cobol
SELECT TRANS-FILE
    ASSIGN TO WS-TRANS-PATH
    ORGANIZATION IS LINE SEQUENTIAL
    FILE STATUS IS WS-TRANS-STATUS.
```

This maps the logical name `TRANS-FILE` to a physical path, sets the
organization (line sequential = text file), and captures status codes.

### Step 2: Define record layout in FILE SECTION

```cobol
FD  TRANS-FILE.
    COPY "TRANS-REC.cpy".
```

`FD` (File Description) links the file to its record structure.
Each `READ` fills this record buffer automatically.

### Step 3: Use in PROCEDURE DIVISION

```cobol
OPEN INPUT TRANS-FILE               -- open for reading
READ TRANS-FILE                     -- read one record into buffer
    AT END SET END-OF-FILE TO TRUE  -- EOF handling
END-READ
CLOSE TRANS-FILE                    -- close file
```

For output files:

```cobol
OPEN OUTPUT BALANCE-FILE
WRITE BAL-RECORD FROM WS-BAL-LINE  -- write a formatted line
CLOSE BALANCE-FILE
```

**FILE STATUS codes** (`WS-TRANS-STATUS`):
- `"00"` = success
- `"10"` = end of file
- `"35"` = file not found
- `"39"` = file attribute mismatch

**In our code**, we check the status after opening (line 150-154):

```cobol
IF WS-TRANS-STATUS NOT = "00"
    DISPLAY "ERROR: Cannot open transactions.dat"
    STOP RUN
END-IF
```

**Key insight**: COBOL reads one record at a time into a fixed buffer.
There is no "read entire file into memory". This is batch processing:
read one, process one, write one, repeat.

---

## 9. PERFORM: Loops and Subroutines

`PERFORM` is COBOL's only control flow mechanism (besides IF/EVALUATE).
It serves as both function call and loop.

### As a subroutine call:

```cobol
PERFORM 1000-INIT
PERFORM 2000-PROCESS-TRANSACTIONS
```

### As a while loop:

```cobol
PERFORM UNTIL END-OF-FILE
    READ TRANS-FILE
        AT END SET END-OF-FILE TO TRUE
    END-READ
END-PERFORM
```

### As a for loop:

```cobol
PERFORM VARYING WS-ACCT-INDEX FROM 1 BY 1
    UNTIL WS-ACCT-INDEX > WS-ACCOUNT-COUNT
    -- loop body
END-PERFORM
```

### As a nested for loop (bubble sort, line 278-301):

```cobol
PERFORM VARYING WS-SORT-I FROM 1 BY 1
    UNTIL WS-SORT-I >= WS-ACCOUNT-COUNT
    PERFORM VARYING WS-SORT-J FROM 1 BY 1
        UNTIL WS-SORT-J >= WS-ACCOUNT-COUNT
        IF WS-ACCT-ID(WS-SORT-J) > WS-ACCT-ID(WS-SORT-J + 1)
            -- swap logic
        END-IF
    END-PERFORM
END-PERFORM
```

**Key insight**: There is no `return` statement. A paragraph ends when
execution reaches the next paragraph label or the end of the PERFORM block.
There are no return values -- all communication happens through
WORKING-STORAGE variables (essentially global state).

---

## 10. EVALUATE: The Switch/Case Statement

`EVALUATE` replaces nested IF/ELSE chains. The most powerful form
is `EVALUATE TRUE`, which tests conditions:

```cobol
EVALUATE TRUE
    WHEN IS-CREDIT
        ADD TR-AMOUNT TO WS-ACCT-BALANCE(WS-ACCT-INDEX)
        ADD TR-AMOUNT TO WS-TOTAL-CREDITS
        ADD 1 TO WS-ACCEPTED
    WHEN IS-DEBIT
        COMPUTE WS-NEW-BALANCE =
            WS-ACCT-BALANCE(WS-ACCT-INDEX) - TR-AMOUNT
        IF WS-NEW-BALANCE < 0
            PERFORM 2310-REJECT-NEGATIVE
        ELSE
            MOVE WS-NEW-BALANCE TO WS-ACCT-BALANCE(WS-ACCT-INDEX)
            ADD TR-AMOUNT TO WS-TOTAL-DEBITS
            ADD 1 TO WS-ACCEPTED
        END-IF
END-EVALUATE
```

Other forms:

```cobol
-- Evaluate a variable directly (like switch on a value)
EVALUATE TR-TYPE
    WHEN "+"  PERFORM CREDIT-LOGIC
    WHEN "-"  PERFORM DEBIT-LOGIC
    WHEN OTHER PERFORM REJECT-LOGIC
END-EVALUATE

-- Evaluate multiple subjects
EVALUATE TR-TYPE ALSO WS-ACCT-STATUS
    WHEN "+" ALSO "ACTIVE"   PERFORM CREDIT-ACTIVE
    WHEN "-" ALSO "FROZEN"   PERFORM REJECT-FROZEN
    WHEN OTHER               PERFORM DEFAULT-LOGIC
END-EVALUATE
```

**In our code** (line 205-223 and line 400-407):

The transaction dispatcher and the return-code logic both use
`EVALUATE TRUE` with 88-level conditions.

**Key insight**: `EVALUATE TRUE` with 88-level conditions is the
idiomatic COBOL way to write business rules. It reads like English.

---

## 11. COPY: Copybooks (Shared Headers)

`COPY` is COBOL's equivalent of `#include` in C or `import` in Python.
It inserts the contents of an external file at compile time.

```cobol
FD  TRANS-FILE.
    COPY "TRANS-REC.cpy".
```

The compiler literally pastes the content of `TRANS-REC.cpy` in place.

**Our copybooks** in `src/copybooks/`:

| File | Purpose |
|------|---------|
| `TRANS-REC.cpy` | Transaction input record layout |
| `ACCT-TABLE.cpy` | In-memory account table structure |
| `OUTPUT-FMTS.cpy` | Balance and reject output formats |

**Compilation**: The `-I` flag tells the compiler where to find them:

```
cobc -x -I src/copybooks -o batch_processor src/batch_processor.cbl
```

**On mainframes**, copybooks are stored in PDS (Partitioned Data Sets)
and shared across hundreds of programs. If the record layout changes,
you update one copybook and recompile everything.

**Key insight**: Copybooks are how large COBOL systems maintain consistency.
A bank might have one copybook for "customer record" used by 500 programs.

---

## 12. STRING: Concatenation

`STRING` concatenates values into a target variable:

```cobol
STRING "Total transactions : "
    WS-DISP-TOTAL DELIMITED BY SIZE
    INTO WS-RPT-LINE
```

- `DELIMITED BY SIZE` = use the entire field (all characters, including spaces)
- `DELIMITED BY SPACES` = stop at the first space
- `INTO` = the target variable

**In our code** (line 344-376), the report generation builds each line
by concatenating a label with a formatted number.

**Key insight**: There is no `+` operator for strings. No string
interpolation. No `printf`. You build strings explicitly with `STRING`.

---

## 13. Arithmetic Verbs: ADD, SUBTRACT, COMPUTE

COBOL has English-language arithmetic verbs:

```cobol
ADD 1 TO WS-TOTAL-TRANS
ADD TR-AMOUNT TO WS-ACCT-BALANCE(WS-ACCT-INDEX)
SUBTRACT 1 FROM WS-ACCT-INDEX
```

For complex expressions, use `COMPUTE`:

```cobol
COMPUTE WS-START-MS =
    (WS-START-HH * 3600000) +
    (WS-START-MM * 60000) +
    (WS-START-SS * 1000) +
    (WS-START-HS * 10)
```

```cobol
COMPUTE WS-NEW-BALANCE =
    WS-ACCT-BALANCE(WS-ACCT-INDEX) - TR-AMOUNT
```

**When to use which**:
- `ADD`/`SUBTRACT` for simple increments (more readable)
- `COMPUTE` for any expression with multiple operators

**Key insight**: `ADD 1 TO X` modifies `X` in place. There is no
expression evaluation -- it is imperative through and through.

---

## 14. MOVE: Assignment

`MOVE` is the assignment operator. There is no `=` for assignment.

```cobol
MOVE 0 TO WS-ACCT-BALANCE(WS-ACCT-INDEX)
MOVE TR-ACCOUNT TO WS-ACCT-ID(WS-ACCT-INDEX)
MOVE "FMT" TO WS-RL-CODE
MOVE SPACES TO WS-RPT-LINE
```

`MOVE` handles type conversion automatically:
- Numeric to numeric: right-aligned, zero-padded
- Alphanumeric to alphanumeric: left-aligned, space-padded
- `MOVE SPACES TO X` clears a field (fills with spaces)

**The MOVE FROM pattern** for file writes:

```cobol
WRITE BAL-RECORD FROM WS-BAL-LINE
```

This moves `WS-BAL-LINE` into `BAL-RECORD` and then writes it.
It is equivalent to:

```cobol
MOVE WS-BAL-LINE TO BAL-RECORD
WRITE BAL-RECORD
```

---

## 15. RETURN-CODE: Exit Status

`RETURN-CODE` is a special register that sets the process exit code,
just like `exit(n)` in C or `sys.exit(n)` in Python.

```cobol
9100-SET-RETURN-CODE.
    EVALUATE TRUE
        WHEN WS-REJECTED = 0
            MOVE 0 TO RETURN-CODE
        WHEN WS-ACCEPTED = 0
            MOVE 8 TO RETURN-CODE
        WHEN OTHER
            MOVE 4 TO RETURN-CODE
    END-EVALUATE
```

**Mainframe convention** for batch return codes:

| RC | Meaning |
|----|---------|
| 0 | Success |
| 4 | Warning (partial success) |
| 8 | Error |
| 12 | Severe error |
| 16 | Terminal error |

In JCL (Job Control Language), the scheduler reads these codes
to decide whether to continue the job stream or abort.

**In our code**, the shell can check `$?` after execution:

```bash
./batch_processor
echo $?    # 0 = all ok, 4 = some rejects, 8 = all rejected
```

---

## 16. ACCEPT FROM TIME: System Clock

`ACCEPT ... FROM TIME` reads the system clock into a group item:

```cobol
ACCEPT WS-START-TIME FROM TIME
```

The system fills `WS-START-TIME` with 8 digits: `HHMMSShs`
(hours, minutes, seconds, hundredths of seconds).

Because `WS-START-TIME` is a group item with sub-fields:

```cobol
01  WS-START-TIME.
    05  WS-START-HH   PIC 99.
    05  WS-START-MM   PIC 99.
    05  WS-START-SS   PIC 99.
    05  WS-START-HS   PIC 99.
```

The 8 digits are automatically split into HH, MM, SS, HS.
We then convert to milliseconds for elapsed time calculation.

**Key insight**: This demonstrates how group items work as overlays.
The system writes 8 bytes, and the level-05 fields are just views
into those bytes. No parsing needed.

---

## 17. Paragraph Naming: Mainframe Conventions

COBOL paragraphs are named code blocks (like functions without parameters
or return values). The naming convention tells you the program structure:

```
0000-MAIN              Main driver
1000-INIT              Initialization
2000-PROCESS-...       Core processing
2100-VALIDATE-...      Sub-step of 2000
2200-APPLY-...         Sub-step of 2000
2210-FIND-OR-CREATE    Sub-step of 2200
2300-REJECT-FORMAT     Sub-step of 2000
3000-SORT-ACCOUNTS     Post-processing
4000-WRITE-BALANCES    Output generation
5000-WRITE-REPORT      Output generation
9000-CLEANUP           Termination
9100-SET-RETURN-CODE   Termination
```

**The rules**:
- 4-digit prefix indicates hierarchy (2210 is a child of 2200)
- 9xxx is reserved for cleanup/termination
- 0000 is the main driver
- Names are verbs: INIT, PROCESS, VALIDATE, WRITE, CLEANUP

**Key insight**: In a 10,000-line COBOL program, this numbering scheme
lets you navigate without an IDE. You can tell the call hierarchy just
from the paragraph names.

---

## 18. Display Pictures: Formatting Output

Display-only PIC clauses format numbers for human consumption:

```cobol
01  WS-DISP-TOTAL      PIC Z(7)9.
01  WS-DISP-CREDITS    PIC Z(11)9.
```

| Symbol | Meaning |
|--------|---------|
| `Z` | Suppress leading zeros (replace with spaces) |
| `9` | Always display this digit |
| `Z(7)9` | 7 suppressible digits + 1 mandatory = 8 positions |

Example: value `15` in `PIC Z(7)9` displays as `      15`
(6 spaces + "15").

**In our code** (line 104-108), these fields exist solely for the
report output. The raw accumulators (`PIC 9(8)`) hold the real data;
the display fields (`PIC Z(7)9`) are formatted copies.

```cobol
MOVE WS-TOTAL-TRANS TO WS-DISP-TOTAL
STRING "Total transactions : "
    WS-DISP-TOTAL DELIMITED BY SIZE
    INTO WS-RPT-LINE
```

**Key insight**: COBOL separates data storage from data presentation.
You never format in place -- you MOVE to a display field, then use it.

---

## Summary: COBOL vs Modern Languages

| Concept | COBOL | Modern equivalent |
|---------|-------|-------------------|
| Types | `PIC 9(6)`, `PIC X(8)` | `int`, `string` |
| Money | `PIC S9(12) COMP-3` | `BigDecimal`, `Decimal` |
| Struct | Level numbers (01/05/10) | `struct`, `class` |
| Array | `OCCURS 10000 TIMES` | `new Array(10000)` |
| Boolean | 88-level conditions | `enum`, `const` |
| Function | Paragraph + PERFORM | `function()` |
| Switch | `EVALUATE TRUE` | `switch/case`, `match` |
| Include | `COPY "file.cpy"` | `#include`, `import` |
| File I/O | `FD` + `READ`/`WRITE` | `open()`, `fread()` |
| Assignment | `MOVE X TO Y` | `y = x` |
| Exit code | `RETURN-CODE` | `exit(n)`, `sys.exit(n)` |
| Concat | `STRING ... INTO` | `+`, `format()`, `f""` |
| Variables | All global in DATA DIVISION | Local scope |
| Memory | Fixed at compile time | Dynamic allocation |
