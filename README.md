# API 최종 단계 테스트 도구 (Bash + curl)

배포 직후 또는 운영 중인 서비스의 핵심 API가 정상 작동하는지 확인하기 위한 스모크 테스트(Smoke Test)용 도구입니다. 복잡한 프레임워크 없이 Bash Shell Script와 기본 리눅스 도구만으로 동작합니다.

## 기능

- **간단한 설정**: JSON 파일로 테스트 케이스 관리
- **다양한 HTTP 메서드 지원**: GET, POST, PUT, DELETE 등
- **헤더 및 바디 커스터마이징**: 자유로운 요청 구성
- **응답 검증**: HTTP 상태 코드 및 응답 본문 내용 확인
- **시각적 결과 출력**: 색상으로 구분된 성공/실패 표시
- **의존성 체크**: 필요한 도구가 설치되어 있는지 자동 확인

## 의존성

다음 도구들이 시스템에 설치되어 있어야 합니다:

- `curl`: HTTP 요청 전송
- `jq`: JSON 파싱 및 처리
- `bash`: 스크립트 실행 환경

### 설치 방법

**macOS:**
```bash
brew install curl jq
```

**Ubuntu/Debian:**
```bash
sudo apt-get update
sudo apt-get install curl jq
```

**CentOS/RHEL:**
```bash
sudo yum install curl jq
```

## 사용 방법

### 1. 기본 실행

```bash
./run_tests.sh
```

기본적으로 `test_cases.json` 파일을 읽어서 테스트를 실행합니다.

### 2. 다른 테스트 파일 지정

```bash
./run_tests.sh my_custom_tests.json
```

### 3. 실행 결과 예시

```
======================================
  API Smoke Test Runner
======================================

Found 5 test case(s) in test_cases.json

[TEST 1] GET request - Success case
  Method: GET
  URL: https://httpbin.org/get
  ✓ Status code: 200
  ✓ Body contains: "headers"
  ✓ PASS

[TEST 2] POST request with JSON body - Success case
  Method: POST
  URL: https://httpbin.org/post
  ✓ Status code: 200
  ✓ Body contains: "test": "data"
  ✓ PASS

======================================
  Test Summary
======================================
Total Tests: 5
Passed: 5
Failed: 0

All tests passed!
```

## 테스트 케이스 작성

`test_cases.json` 파일은 다음과 같은 구조를 가진 JSON 배열입니다:

```json
[
  {
    "name": "테스트 이름",
    "url": "https://api.example.com/endpoint",
    "method": "GET",
    "headers": {
      "Content-Type": "application/json",
      "Authorization": "Bearer token"
    },
    "body": {
      "key": "value"
    },
    "expect": {
      "status_code": 200,
      "body_contains": "expected text"
    }
  }
]
```

### 필드 설명

- **name** (필수): 테스트 케이스의 이름
- **url** (필수): 요청을 보낼 URL
- **method** (필수): HTTP 메서드 (GET, POST, PUT, DELETE, PATCH 등)
- **headers** (선택): HTTP 헤더 객체 (Key-Value 형태)
- **body** (선택): 요청 본문 (JSON 객체, GET 요청의 경우 `null`)
- **expect** (필수): 검증할 기대값
  - **status_code** (필수): 기대하는 HTTP 상태 코드
  - **body_contains** (선택): 응답 본문에 포함되어야 하는 문자열

### 예제 패턴

#### GET 요청
```json
{
  "name": "사용자 정보 조회",
  "url": "https://api.example.com/users/1",
  "method": "GET",
  "headers": {
    "Accept": "application/json"
  },
  "body": null,
  "expect": {
    "status_code": 200,
    "body_contains": "\"id\": 1"
  }
}
```

#### POST 요청
```json
{
  "name": "사용자 생성",
  "url": "https://api.example.com/users",
  "method": "POST",
  "headers": {
    "Content-Type": "application/json"
  },
  "body": {
    "name": "홍길동",
    "email": "hong@example.com"
  },
  "expect": {
    "status_code": 201,
    "body_contains": "\"name\": \"홍길동\""
  }
}
```

#### 에러 케이스 검증
```json
{
  "name": "존재하지 않는 리소스",
  "url": "https://api.example.com/users/99999",
  "method": "GET",
  "headers": {},
  "body": null,
  "expect": {
    "status_code": 404
  }
}
```

## 활용 시나리오

1. **배포 후 스모크 테스트**: CI/CD 파이프라인에서 배포 후 핵심 API 동작 확인
2. **헬스 체크**: 정기적으로 실행하여 서비스 상태 모니터링
3. **회귀 테스트**: 주요 API 엔드포인트의 기본 동작 검증
4. **개발 환경 검증**: 로컬 또는 스테이징 환경의 API 동작 확인

## 프로젝트 구조

```
bash-api-tester/
├── run_tests.sh       # 메인 테스트 실행 스크립트
├── test_cases.json    # 테스트 케이스 정의 파일
├── README.md          # 사용 설명서
└── CLAUDE.md          # Claude Code를 위한 가이드
```

## 제한사항

- 복잡한 인증 플로우(OAuth 등)는 지원하지 않습니다
- 응답 본문 검증은 단순 문자열 포함 여부만 확인합니다
- JSON Schema 검증 등의 고급 기능은 포함되어 있지 않습니다

## 라이선스

MIT License
