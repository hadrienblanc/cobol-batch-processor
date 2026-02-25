#!/bin/bash

PASS=0
FAIL=0
TOTAL=0

assert_eq() {
    local label="$1" expected="$2" actual="$3"
    TOTAL=$((TOTAL + 1))
    if [ "$expected" = "$actual" ]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    expected: '$expected'"
        echo "    actual:   '$actual'"
        FAIL=$((FAIL + 1))
    fi
}

assert_file_contains() {
    local label="$1" file="$2" pattern="$3"
    TOTAL=$((TOTAL + 1))
    if grep -q "$pattern" "$file" 2>/dev/null; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label (pattern '$pattern' not found in $file)"
        FAIL=$((FAIL + 1))
    fi
}

assert_line_count() {
    local label="$1" file="$2" expected="$3"
    local actual
    actual=$(wc -l < "$file" | tr -d ' ')
    assert_eq "$label" "$expected" "$actual"
}

LAST_RC=0
run_test() {
    local test_name="$1" input_file="$2"
    echo ""
    echo "--- $test_name ---"
    cp "$input_file" data/transactions.dat
    rm -f output/*
    ./batch_processor
    LAST_RC=$?
}

# Backup original data
cp data/transactions.dat /tmp/cobol_original.dat

# Build
echo "=== Building ==="
make build

# ============================================================
# TEST 1: Basic credit/debit with one reject
# ============================================================
cat > /tmp/cobol_test1.dat <<'EOF'
000001CPT00001+0000100020260225
000002CPT00001-0000050020260225
000003CPT00001-0000200020260225
EOF
run_test "TEST 1: Basic credit, debit, reject" /tmp/cobol_test1.dat

assert_eq "total transactions" "3" "$(grep 'Total transactions' output/batch_report.txt | grep -o '[0-9]*$')"
assert_eq "accepted count" "2" "$(grep 'Accepted' output/batch_report.txt | grep -o '[0-9]*$')"
assert_eq "rejected count" "1" "$(grep 'Rejected' output/batch_report.txt | grep -o '[0-9]*$')"
assert_line_count "1 account in balances" output/balances.dat "1"
assert_line_count "1 reject" output/rejects.dat "1"
assert_file_contains "reject is NEG" output/rejects.dat "NEG"
assert_file_contains "CPT00001 balance 500" output/balances.dat "CPT00001000000000500"
assert_eq "return code 4 (some rejects)" "4" "$LAST_RC"

# ============================================================
# TEST 2: Multiple accounts, all accepted
# ============================================================
cat > /tmp/cobol_test2.dat <<'EOF'
000001ACCT0001+0000500020260225
000002ACCT0002+0000300020260225
000003ACCT0001-0000200020260225
000004ACCT0002-0000100020260225
EOF
run_test "TEST 2: Multiple accounts, all accepted" /tmp/cobol_test2.dat

assert_eq "accepted count" "4" "$(grep 'Accepted' output/batch_report.txt | grep -o '[0-9]*$')"
assert_eq "rejected count" "0" "$(grep 'Rejected' output/batch_report.txt | grep -o '[0-9]*$')"
assert_line_count "2 accounts in balances" output/balances.dat "2"
assert_file_contains "ACCT0001 balance 3000" output/balances.dat "ACCT0001000000003000"
assert_file_contains "ACCT0002 balance 2000" output/balances.dat "ACCT0002000000002000"
assert_eq "return code 0 (all accepted)" "0" "$LAST_RC"

# ============================================================
# TEST 3: Debit on empty account -> reject
# ============================================================
cat > /tmp/cobol_test3.dat <<'EOF'
000001NEW00001-0000010020260225
EOF
run_test "TEST 3: Debit on new account (balance 0) -> reject" /tmp/cobol_test3.dat

assert_eq "rejected count" "1" "$(grep 'Rejected' output/batch_report.txt | grep -o '[0-9]*$')"
assert_eq "accepted count" "0" "$(grep 'Accepted' output/batch_report.txt | grep -o '[0-9]*$')"
assert_file_contains "reject is NEG" output/rejects.dat "NEG"
assert_eq "return code 8 (all rejected)" "8" "$LAST_RC"

# ============================================================
# TEST 4: Format error (bad operation type)
# ============================================================
cat > /tmp/cobol_test4.dat <<'EOF'
000001CPT00001X0000100020260225
EOF
run_test "TEST 4: Invalid operation type -> FMT reject" /tmp/cobol_test4.dat

assert_eq "rejected count" "1" "$(grep 'Rejected' output/batch_report.txt | grep -o '[0-9]*$')"
assert_file_contains "reject is FMT" output/rejects.dat "FMT"

# ============================================================
# TEST 5: Exact zero balance after debit -> accepted
# ============================================================
cat > /tmp/cobol_test5.dat <<'EOF'
000001CPT00001+0000100020260225
000002CPT00001-0000100020260225
EOF
run_test "TEST 5: Debit to exactly zero -> accepted" /tmp/cobol_test5.dat

assert_eq "accepted count" "2" "$(grep 'Accepted' output/batch_report.txt | grep -o '[0-9]*$')"
assert_eq "rejected count" "0" "$(grep 'Rejected' output/batch_report.txt | grep -o '[0-9]*$')"
assert_file_contains "CPT00001 balance 0" output/balances.dat "CPT00001000000000000"

# ============================================================
# TEST 6: Accounts sorted in output
# ============================================================
cat > /tmp/cobol_test6.dat <<'EOF'
000001ZZZ00001+0000100020260225
000002AAA00001+0000100020260225
000003MMM00001+0000100020260225
EOF
run_test "TEST 6: Accounts sorted alphabetically" /tmp/cobol_test6.dat

FIRST_ACCT=$(head -1 output/balances.dat | cut -c1-8)
LAST_ACCT=$(tail -1 output/balances.dat | cut -c1-8)
assert_eq "first account is AAA00001" "AAA00001" "$FIRST_ACCT"
assert_eq "last account is ZZZ00001" "ZZZ00001" "$LAST_ACCT"

# ============================================================
# SUMMARY
# ============================================================
echo ""
echo "=============================="
echo "RESULTS: $PASS/$TOTAL passed, $FAIL failed"
echo "=============================="

# Restore original data
cp /tmp/cobol_original.dat data/transactions.dat
rm -f /tmp/cobol_test*.dat /tmp/cobol_original.dat

exit $FAIL
