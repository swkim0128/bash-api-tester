# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

bash-api-tester is a lightweight smoke testing tool for API endpoints. It's designed for DevOps engineers to verify that critical APIs are functioning correctly after deployment or during operations. The tool uses only basic Linux utilities (Bash, curl, jq) without requiring complex frameworks.

## Core Architecture

### Main Components

**run_tests.sh**: The main test runner script that:
- Checks for required dependencies (curl, jq)
- Parses test cases from JSON files
- Dynamically constructs curl commands with headers and body
- Executes HTTP requests and captures responses
- Validates response status codes and body content
- Provides colored terminal output for test results

**test_cases.json**: Test case definitions in JSON array format containing:
- Test metadata (name, url, method)
- Request configuration (headers, body)
- Validation rules (expected status code, body content to match)

### Test Execution Flow

1. Dependency validation → 2. JSON parsing → 3. Curl command construction → 4. Request execution → 5. Response validation → 6. Result reporting

The script uses `jq` to extract test case data, constructs curl commands with dynamic headers/body, separates HTTP status from response body using `curl -w`, and validates against expected values.

## Development Commands

### Running Tests

```bash
# Run tests with default test file (test_cases.json)
./run_tests.sh

# Run tests with custom test file
./run_tests.sh custom_tests.json
```

### Test File Structure

Each test case in JSON must include:
- `name`: Test identifier
- `url`: Target endpoint
- `method`: HTTP verb (GET, POST, PUT, DELETE, etc.)
- `headers`: Key-value object (can be empty `{}`)
- `body`: JSON object or `null` for GET requests
- `expect.status_code`: Expected HTTP status (required)
- `expect.body_contains`: String to find in response (optional)

### Adding New Test Cases

Edit `test_cases.json` or create a new JSON file following the same array structure. Each test case is validated independently.

## Key Implementation Details

**Header Handling**: Headers are extracted using jq and converted to `-H` flags for curl:
```bash
jq -r '.headers // {} | to_entries | .[] | "-H \"\(.key): \(.value)\""'
```

**Response Separation**: The script uses curl's `-w "\n%{http_code}"` to append status code, then splits it:
```bash
http_body=$(echo "$response" | head -n -1)
http_status=$(echo "$response" | tail -n 1)
```

**Body Validation**: Uses `grep -q` for simple substring matching in response body.

## Dependencies

- **bash**: Shell environment (system default)
- **curl**: HTTP client for API requests
- **jq**: JSON processor for parsing test files

The script will check for these dependencies and provide platform-specific installation instructions if missing.

## Use Cases

- Post-deployment smoke tests in CI/CD pipelines
- Health checks for production services
- Basic regression testing of critical endpoints
- Local/staging environment validation
