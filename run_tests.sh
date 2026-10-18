#!/usr/bin/env bash

set -euo pipefail

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test file location
TEST_FILE="${1:-test_cases.json}"

# Counters
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0

# Function to check dependencies
check_dependencies() {
    local missing_deps=()

    if ! command -v curl &> /dev/null; then
        missing_deps+=("curl")
    fi

    if ! command -v jq &> /dev/null; then
        missing_deps+=("jq")
    fi

    if [ ${#missing_deps[@]} -gt 0 ]; then
        echo -e "${RED}Error: Missing required dependencies: ${missing_deps[*]}${NC}"
        echo "Please install them before running this script."
        echo ""
        echo "On macOS: brew install ${missing_deps[*]}"
        echo "On Ubuntu/Debian: sudo apt-get install ${missing_deps[*]}"
        echo "On CentOS/RHEL: sudo yum install ${missing_deps[*]}"
        exit 1
    fi
}

# Function to print test header
print_header() {
    echo ""
    echo "======================================"
    echo "  API Smoke Test Runner"
    echo "======================================"
    echo ""
}

# Split curl output ("<body>\n<status>") portably (GNU/BSD) — pure bash, no head -n -1
split_response_body() {
    printf '%s' "${1%$'\n'*}"
}

split_response_status() {
    printf '%s' "${1##*$'\n'}"
}

# Function to run a single test
run_test() {
    local index=$1
    local test_data=$(jq ".[$index]" "$TEST_FILE")

    # Extract test case details
    local name=$(echo "$test_data" | jq -r '.name')
    local url=$(echo "$test_data" | jq -r '.url')
    local method=$(echo "$test_data" | jq -r '.method')
    local body=$(echo "$test_data" | jq -c '.body')
    local expect_status=$(echo "$test_data" | jq -r '.expect.status_code')
    local expect_contains=$(echo "$test_data" | jq -r '.expect.body_contains // empty')

    echo -e "${YELLOW}[TEST $((index + 1))]${NC} $name"
    echo "  Method: $method"
    echo "  URL: $url"

    # Build curl command
    local curl_cmd="curl -s -X $method"

    # Add headers
    local headers=$(echo "$test_data" | jq -r '.headers // {} | to_entries | .[] | "-H \"\(.key): \(.value)\""' | tr '\n' ' ')
    if [ -n "$headers" ]; then
        curl_cmd="$curl_cmd $headers"
    fi

    # Add body if present
    if [ "$body" != "null" ]; then
        curl_cmd="$curl_cmd -d '$body'"
    fi

    # Add URL and status code output
    curl_cmd="$curl_cmd \"$url\" -w \"\\n%{http_code}\""

    # Execute curl command
    local response=$(eval $curl_cmd)
    local http_body http_status
    http_body=$(split_response_body "$response")
    http_status=$(split_response_status "$response")

    # Validation
    local test_passed=true

    # Check status code
    if [ "$http_status" != "$expect_status" ]; then
        echo -e "  ${RED}✗ FAIL${NC} - Status code mismatch"
        echo "    Expected: $expect_status"
        echo "    Received: $http_status"
        test_passed=false
    else
        echo -e "  ${GREEN}✓${NC} Status code: $http_status"
    fi

    # Check body contains (if specified)
    if [ -n "$expect_contains" ]; then
        if echo "$http_body" | grep -q "$expect_contains"; then
            echo -e "  ${GREEN}✓${NC} Body contains: \"$expect_contains\""
        else
            echo -e "  ${RED}✗ FAIL${NC} - Body does not contain expected text"
            echo "    Expected to find: \"$expect_contains\""
            test_passed=false
        fi
    fi

    # Update counters
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    if [ "$test_passed" = true ]; then
        echo -e "  ${GREEN}✓ PASS${NC}"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo -e "  ${RED}✗ FAIL${NC}"
        FAILED_TESTS=$((FAILED_TESTS + 1))
    fi

    echo ""
}

# Function to print summary
print_summary() {
    echo "======================================"
    echo "  Test Summary"
    echo "======================================"
    echo "Total Tests: $TOTAL_TESTS"
    echo -e "Passed: ${GREEN}$PASSED_TESTS${NC}"
    echo -e "Failed: ${RED}$FAILED_TESTS${NC}"
    echo ""

    if [ $FAILED_TESTS -eq 0 ]; then
        echo -e "${GREEN}All tests passed!${NC}"
        exit 0
    else
        echo -e "${RED}Some tests failed!${NC}"
        exit 1
    fi
}

# Main execution
main() {
    # Check dependencies first
    check_dependencies

    # Check if test file exists
    if [ ! -f "$TEST_FILE" ]; then
        echo -e "${RED}Error: Test file '$TEST_FILE' not found${NC}"
        echo "Usage: $0 [test_cases.json]"
        exit 1
    fi

    print_header

    # Get number of test cases
    local test_count=$(jq '. | length' "$TEST_FILE")

    if [ "$test_count" -eq 0 ]; then
        echo -e "${YELLOW}Warning: No test cases found in $TEST_FILE${NC}"
        exit 0
    fi

    echo "Found $test_count test case(s) in $TEST_FILE"
    echo ""

    # Run all tests
    for (( i=0; i<$test_count; i++ )); do
        run_test $i
    done

    # Print summary
    print_summary
}

# Run main function (skipped when sourced, e.g. by tests/test_response_split.sh)
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main
fi
