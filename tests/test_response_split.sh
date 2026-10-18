#!/usr/bin/env bash
# 응답 본문/상태코드 분리 회귀 테스트 — 네트워크 없이 실행된다.
#  1) 분리 함수 단위 테스트 (run_tests.sh 를 source 해 함수만 호출)
#  2) 가짜 curl 을 PATH 앞에 둔 러너 전체 실행 (멀티라인 200 · 빈 본문 204 · body_contains 불일치)
# 사용: bash tests/test_response_split.sh   (종료코드 0 = 전부 통과)

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNNER="$ROOT/run_tests.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
FAILS=0

main() {
    make_fake_curl
    test_split_multiline_200
    test_split_empty_204
    test_runner_all_pass
    test_runner_body_contains_miss

    echo ""
    if [ "$FAILS" -eq 0 ]; then
        echo "ALL OK"
        exit 0
    fi
    echo "FAILED: $FAILS assertion(s)"
    exit 1
}

# --- 테스트 ---

test_split_multiline_200() {
    echo "[unit] 멀티라인 본문 + 200"
    local input=$'{\n  "line": 1,\n  "status": "ok"\n}\n200'
    assert_eq "status" "200" "$(call_fn split_response_status "$input")"
    assert_eq "body" $'{\n  "line": 1,\n  "status": "ok"\n}' "$(call_fn split_response_body "$input")"
}

test_split_empty_204() {
    echo "[unit] 빈 본문 + 204"
    local input=$'\n204'
    assert_eq "status" "204" "$(call_fn split_response_status "$input")"
    assert_eq "body" "" "$(call_fn split_response_body "$input")"
}

test_runner_all_pass() {
    echo "[e2e] 멀티라인 200 + 빈 본문 204 → 전부 PASS"
    write_cases "$WORK/pass.json" multi empty
    run_runner "$WORK/pass.json"
    assert_eq "exit code" "0" "$RUN_CODE"
    assert_eq "stderr (tool error 없음)" "" "$RUN_ERR"
    assert_eq "Total" "Total Tests: 2" "$(grep -m1 '^Total Tests:' <<<"$RUN_OUT")"
    assert_eq "Passed" "Passed: 2" "$(grep -m1 '^Passed:' <<<"$RUN_OUT")"
    assert_eq "Failed" "Failed: 0" "$(grep -m1 '^Failed:' <<<"$RUN_OUT")"
}

test_runner_body_contains_miss() {
    echo "[e2e] body_contains 불일치 포함 → 실패 1건, 0 아닌 종료"
    write_cases "$WORK/miss.json" multi empty miss
    run_runner "$WORK/miss.json"
    assert_eq "exit code" "1" "$RUN_CODE"
    assert_eq "stderr (tool error 없음)" "" "$RUN_ERR"
    assert_eq "Total" "Total Tests: 3" "$(grep -m1 '^Total Tests:' <<<"$RUN_OUT")"
    assert_eq "Passed" "Passed: 2" "$(grep -m1 '^Passed:' <<<"$RUN_OUT")"
    assert_eq "Failed" "Failed: 1" "$(grep -m1 '^Failed:' <<<"$RUN_OUT")"
    assert_eq "miss message count" "1" "$(grep -c 'Body does not contain expected text' <<<"$RUN_OUT")"
}

# --- 헬퍼 ---

# run_tests.sh 를 source 해 분리 함수 하나를 호출한다(빈 작업 디렉터리 → 실수로 main 이 돌아도 네트워크 없음).
call_fn() {
    (cd "$WORK" && bash -c 'source "$1" && "$2" "$3"' _ "$RUNNER" "$1" "$2" 2>/dev/null)
}

make_fake_curl() {
    mkdir -p "$WORK/bin"
    cat > "$WORK/bin/curl" <<'EOF'
#!/usr/bin/env bash
# curl -s ... "<url>" -w "\n%{http_code}" 를 흉내 낸다: 본문 + 개행 + 상태코드
url=""
for a in "$@"; do
    case "$a" in http://*|https://*) url="$a" ;; esac
done
case "$url" in
    */multi) printf '{\n  "line": 1,\n  "status": "ok"\n}\n\n200' ;;
    */empty) printf '\n204' ;;
    */miss)  printf '{"status":"error"}\n200' ;;
    *)       printf '\n000'; exit 7 ;;
esac
EOF
    chmod +x "$WORK/bin/curl"
}

write_cases() {
    local file=$1; shift
    local items=() kind
    for kind in "$@"; do
        case "$kind" in
            multi) items+=('{"name":"multi","url":"http://stub/multi","method":"GET","body":null,"expect":{"status_code":200,"body_contains":"ok"}}') ;;
            empty) items+=('{"name":"empty","url":"http://stub/empty","method":"DELETE","body":null,"expect":{"status_code":204}}') ;;
            miss)  items+=('{"name":"miss","url":"http://stub/miss","method":"GET","body":null,"expect":{"status_code":200,"body_contains":"ok"}}') ;;
        esac
    done
    local IFS=,
    printf '[%s]\n' "${items[*]}" > "$file"
}

run_runner() {
    local out_file="$WORK/out" err_file="$WORK/err"
    PATH="$WORK/bin:$PATH" bash "$RUNNER" "$1" >"$out_file" 2>"$err_file"
    RUN_CODE=$?
    RUN_OUT="$(sed $'s/\x1b\\[[0-9;]*m//g' "$out_file")"
    RUN_ERR="$(cat "$err_file")"
}

assert_eq() {
    if [ "$2" == "$3" ]; then
        echo "  ok   $1"
    else
        echo "  FAIL $1"
        echo "       expected: $(printf '%q' "$2")"
        echo "       actual:   $(printf '%q' "$3")"
        FAILS=$((FAILS + 1))
    fi
}

main "$@"
