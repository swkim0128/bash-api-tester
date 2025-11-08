# run_tests.sh 스크립트 상세 설명

## 전체 구조 개요

run_tests.sh는 API 엔드포인트 테스트를 자동화하는 Bash 스크립트입니다. JSON 테스트 케이스 파일을 읽어 HTTP 요청을 실행하고 결과를 검증합니다.

---

## 초기 설정 (lines 3-17)

### Bash 옵션 설정
```bash
set -euo pipefail
```
- `e`: 명령 실패 시 즉시 스크립트 종료
- `u`: 미정의 변수 사용 시 에러 발생
- `pipefail`: 파이프라인에서 하나라도 실패하면 전체 실패로 처리

### 전역 변수
- **색상 코드**: 터미널 출력 시 가독성 향상 (GREEN, RED, YELLOW)
- **TEST_FILE**: 테스트 케이스 JSON 파일 경로 (기본값: test_cases.json)
- **카운터**: TOTAL_TESTS, PASSED_TESTS, FAILED_TESTS

---

## 함수별 상세 설명

### 1. check_dependencies() (lines 20-40)

**역할**: 필수 의존성(curl, jq) 설치 여부 확인

**로직**:
1. `command -v` 로 curl, jq 존재 여부 확인
2. 미설치 도구를 배열에 추가
3. 누락된 의존성 발견 시:
   - 에러 메시지 출력
   - OS별 설치 명령어 안내 (macOS, Ubuntu, CentOS)
   - exit 1로 스크립트 종료

**핵심 코드**:
```bash
if ! command -v curl &> /dev/null; then
    missing_deps+=("curl")
fi
```

---

### 2. print_header() (lines 43-49)

**역할**: 테스트 시작 시 헤더 출력

단순 UI 목적으로 테스트 러너 타이틀을 표시합니다.

---

### 3. run_test() (lines 52-125)

**역할**: 개별 테스트 케이스 실행 및 검증

**입력 파라미터**:
- `$1`: 테스트 케이스 배열 인덱스

**실행 흐름**:

#### A. 테스트 데이터 추출 (lines 54-62)
```bash
local test_data=$(jq ".[$index]" "$TEST_FILE")
```
jq를 사용해 JSON 배열에서 특정 인덱스의 테스트 케이스를 추출하고, 각 필드를 변수에 할당:
- name, url, method, body, expect_status, expect_contains

#### B. curl 명령어 동적 생성 (lines 68-83)

1. **기본 명령어**:
```bash
curl_cmd="curl -s -X $method"
```
- `-s`: silent mode (진행 상태 숨김)
- `-X`: HTTP 메서드 지정

2. **헤더 추가**:
```bash
local headers=$(echo "$test_data" | jq -r '.headers // {} | to_entries | .[] | "-H \"\(.key): \(.value)\""')
```
- `headers // {}`: headers가 없으면 빈 객체 사용
- `to_entries`: {key: value} → [{key: "key", value: "value"}]
- 각 항목을 `-H "key: value"` 형식으로 변환

3. **요청 본문 추가**:
```bash
if [ "$body" != "null" ]; then
    curl_cmd="$curl_cmd -d '$body'"
fi
```
- body가 null이 아닐 때만 `-d` 옵션으로 추가

4. **응답 형식 설정**:
```bash
curl_cmd="$curl_cmd \"$url\" -w \"\\n%{http_code}\""
```
- `-w`: 응답 본문 뒤에 HTTP 상태 코드 추가

#### C. 요청 실행 및 응답 분리 (lines 86-88)
```bash
local response=$(eval $curl_cmd)
local http_body=$(echo "$response" | head -n -1)
local http_status=$(echo "$response" | tail -n 1)
```
- `eval`로 동적 생성된 curl 명령 실행
- `head -n -1`: 마지막 줄 제외 (응답 본문)
- `tail -n 1`: 마지막 줄만 (HTTP 상태 코드)

#### D. 검증 로직 (lines 91-112)

1. **상태 코드 검증**:
```bash
if [ "$http_status" != "$expect_status" ]; then
    echo "Expected: $expect_status / Received: $http_status"
    test_passed=false
fi
```

2. **응답 본문 검증** (선택적):
```bash
if [ -n "$expect_contains" ]; then
    if echo "$http_body" | grep -q "$expect_contains"; then
        # Pass
    else
        test_passed=false
    fi
fi
```
- `grep -q`: quiet mode로 문자열 포함 여부만 확인

#### E. 결과 집계 (lines 115-122)
```bash
TOTAL_TESTS=$((TOTAL_TESTS + 1))
if [ "$test_passed" = true ]; then
    PASSED_TESTS=$((PASSED_TESTS + 1))
else
    FAILED_TESTS=$((FAILED_TESTS + 1))
fi
```

---

### 4. print_summary() (lines 128-144)

**역할**: 전체 테스트 결과 요약 출력

**로직**:
- 총 테스트 수, 통과/실패 개수 출력
- 실패한 테스트가 있으면 exit 1 (CI/CD 파이프라인에서 실패 감지 가능)
- 모두 통과하면 exit 0

```bash
if [ $FAILED_TESTS -eq 0 ]; then
    exit 0
else
    exit 1
fi
```

---

### 5. main() (lines 147-178)

**역할**: 전체 실행 흐름 제어

**실행 순서**:

1. **의존성 체크** (line 149)
```bash
check_dependencies
```

2. **테스트 파일 존재 확인** (lines 152-156)
```bash
if [ ! -f "$TEST_FILE" ]; then
    echo "Error: Test file '$TEST_FILE' not found"
    exit 1
fi
```

3. **테스트 개수 확인** (lines 161-166)
```bash
local test_count=$(jq '. | length' "$TEST_FILE")
```
- JSON 배열의 길이를 가져와 테스트 케이스 수 확인

4. **모든 테스트 순차 실행** (lines 172-174)
```bash
for (( i=0; i<$test_count; i++ )); do
    run_test $i
done
```
- C 스타일 for 루프로 각 인덱스에 대해 run_test 호출

5. **결과 요약 출력** (line 177)
```bash
print_summary
```

---

## 전체 실행 흐름도

```
시작
  ↓
check_dependencies() ← curl, jq 설치 확인
  ↓
테스트 파일 존재 확인
  ↓
print_header() ← 헤더 출력
  ↓
테스트 개수 확인 (jq '. | length')
  ↓
for each test case:
  ↓
  run_test(index)
    ├─ JSON에서 테스트 데이터 추출
    ├─ curl 명령어 동적 생성
    │   ├─ 헤더 추가
    │   ├─ 본문 추가
    │   └─ 상태 코드 출력 설정
    ├─ HTTP 요청 실행
    ├─ 응답 분리 (본문 / 상태 코드)
    ├─ 검증
    │   ├─ 상태 코드 비교
    │   └─ 본문 문자열 검색
    └─ 결과 집계
  ↓
print_summary() ← 최종 결과 출력 및 exit code 설정
  ↓
종료
```

---

## 핵심 기술 포인트

### 1. jq를 이용한 JSON 처리
- JSON 배열 순회, 필드 추출, 중첩 객체 처리
- null 값 처리: `// empty`, `// {}`

### 2. 동적 명령어 생성
- 문자열 조합으로 curl 명령 생성
- `eval`로 실행

### 3. curl의 응답 분리 기법
- `-w "\n%{http_code}"`로 상태 코드를 응답 끝에 추가
- `head`/`tail`로 본문과 상태 코드 분리

### 4. Bash 배열 및 조건문 활용
- 의존성 목록 배열 관리
- 색상 코드로 가독성 높은 출력
- exit code로 CI/CD 통합

---

## 확장 가능성

이 구조는 다음과 같은 확장이 가능합니다:
- 추가 검증 규칙 (JSON 스키마 검증, 정규식 매칭 등)
- 다양한 리포트 형식 (JUnit XML, HTML 등)
- 병렬 테스트 실행
- 응답 시간 측정 및 성능 검증
- 환경 변수를 통한 동적 URL/헤더 설정
