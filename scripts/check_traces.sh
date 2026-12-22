#!/bin/bash
# Usage: ./check_traces.sh <tempo-url>, after the acceptance test
set -euo pipefail

TEMPO="${1:?Usage: $0 <tempo-url>}"
TEMPO="${TEMPO%/}"
MAX_TRACES=5000
# Short, so that an earlier good run can't hide that traces stopped arriving
WINDOW=$((15 * 60))
# Services export every few seconds, and Tempo's search leaves out the newest 30 seconds
SEARCH_DELAY=45

get() {
  curl -fsS --max-time 30 "$@"
}

search() {
  local now
  now=$(date +%s)
  # Tempo returns its newest traces whatever the start and end, so the results are filtered by age too
  get -G "$TEMPO/api/search" --data-urlencode "q=$1" --data-urlencode "limit=$MAX_TRACES" \
    --data-urlencode "start=$((now - WINDOW))" --data-urlencode "end=$((now + 60))" |
    jq -r --argjson from "$((now - WINDOW))" '.traces[]? | select((.startTimeUnixNano[0:-9] | tonumber) >= $from) | .traceID'
}

# A new trace takes over 30 seconds to become searchable, so this polls.
# One matching trace is enough: overlapping registrations can put an email into the other one's trace.
expect_trace() {
  local operation=$1 other=$2 attempt ours theirs id
  for attempt in {1..18}; do
    # Not one "{...} && {...}" query: it misses a trace whose spans Tempo stored in different blocks
    ours=$(search "{ resource.service.name = \"back-office\" && name = \"$operation\" }") || ours=""
    theirs=$(search "{ resource.service.name = \"$other\" }") || theirs=""
    id=$(grep -Fx -f <(echo "$theirs") <<<"$ours" | head -n 1) || true
    if [[ -n "$id" ]]; then
      echo "OK: '$operation' trace $id contains back-office and $other"
      return 0
    fi
    sleep 5
  done
  echo "FAIL: no '$operation' trace of the last $((WINDOW / 60)) minutes contains both back-office and $other"
  return 1
}

# Prints one line per span that must not be stored, without the URL, which may hold a token
bad_spans() {
  jq -rs --arg id "$1" '
    def actuator: test("^(https?://[^/]+)?/actuator([/?]|$)");
    [.[].batches[]?] as $batches
    | if any($batches[].scopeSpans[]?.spans[]?; true) | not then "FAIL: empty trace \($id)" else
    $batches[]
    | (first(.resource.attributes[]? | select(.key == "service.name") | .value.stringValue) // "unknown") as $service
    | .scopeSpans[].spans[]
    | . as $span
    | "trace \($id), service \($service), span \"\($span.name | gsub("token=[^& \"]*"; "token=..."))\"" as $where
    | (if any(.attributes[]?;
            (.key | IN("http.url", "url.full", "url.path", "http.target", "uri"))
            and (.value.stringValue // "" | actuator))
          or ($span.name | test(" /actuator([/? ]|$)"))
       then "FAIL: actuator span: \($where)" else empty end),
      (if any(.attributes[]?; .key == "http.url" and (.value.stringValue // "" | test("^https?://vault[.]loans[.]svc[.]cluster[.]local:8200/")))
       then "FAIL: Vault span: \($where)" else empty end),
      (if (.parentSpanId // "") == "" and (.name | startswith("task "))
       then "FAIL: trace started by the scheduler: \($where)" else empty end),
      (if any(.. | strings; test("token=(?!REDACTED(&|$))|\\[token\\] with value \\[(?!REDACTED\\])"))
       then "FAIL: unredacted token: \($where)" else empty end)
    end'
}

get "$TEMPO/api/echo" >/dev/null || {
  echo "FAIL: Tempo isn't reachable at $TEMPO"
  exit 1
}

failed=0
expect_trace "http post /api/v1/clients" notification-service || failed=1
expect_trace "http post /api/v1/loans" risk-checker || failed=1

# Polling can't show that no more spans are coming, so wait until all sent before the start are searchable
while ((SECONDS < SEARCH_DELAY)); do sleep 1; done

ids=$(search '{}') || {
  echo "FAIL: couldn't search for traces"
  exit 1
}
count=$(wc -w <<<"$ids")
if ((count == 0 || count >= MAX_TRACES)); then
  echo "FAIL: found $((count)) traces in the last $((WINDOW / 60)) minutes, so not all of them could be checked"
  exit 1
fi

found=""
for id in $ids; do
  if ! trace=$(get "$TEMPO/api/traces/$id") || ! lines=$(bad_spans "$id" <<<"$trace"); then
    lines="FAIL: couldn't check trace $id"
  fi
  found+=$lines$'\n'
done
found=$(sed '/^$/d' <<<"$found")
if [[ -n "$found" ]]; then
  echo "$found"
  failed=1
else
  echo "OK: no actuator or Vault span, scheduler trace or unredacted token in the $((count)) traces of the last $((WINDOW / 60)) minutes"
fi

exit "$failed"
