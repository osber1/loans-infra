#!/bin/bash
# Usage: ./check_traces.sh <tempo-url>, after the acceptance test
set -euo pipefail

TEMPO="${1:?Usage: $0 <tempo-url>}"
TEMPO="${TEMPO%/}"
MAX_TRACES=5000
RECENT=3600
RETENTION=$((72 * 3600))
# Services export every few seconds, and Tempo's search leaves out the newest 30 seconds
SEARCH_DELAY=45

get() {
  curl -fsS --max-time 30 "$@"
}

search() {
  local now
  now=$(date +%s)
  get -G "$TEMPO/api/search" --data-urlencode "q=$1" --data-urlencode "limit=$MAX_TRACES" \
    --data-urlencode "start=$((now - $2))" --data-urlencode "end=$((now + 60))" | jq -r '.traces[]?.traceID'
}

# A new trace takes over 30 seconds to become searchable, so this polls.
# One matching trace is enough: overlapping registrations can put an email into the other one's trace.
expect_trace() {
  local operation=$1 other=$2 attempt ids id
  for attempt in {1..18}; do
    ids=$(search "{ resource.service.name = \"back-office\" && name = \"$operation\" }" "$RECENT")
    for id in $ids; do
      if get "$TEMPO/api/traces/$id" | jq -e --arg other "$other" \
        '[.batches[].resource.attributes[] | select(.key == "service.name") | .value.stringValue]
         | index("back-office") != null and index($other) != null' >/dev/null; then
        echo "OK: '$operation' trace $id contains back-office and $other"
        return 0
      fi
    done
    sleep 5
  done
  echo "FAIL: no recent '$operation' trace contains both back-office and $other"
  return 1
}

# Prints one line per span that must not be stored, without the URL, which may hold a token
bad_spans() {
  jq -r --arg id "$1" '
    def actuator: test("^(https?://[^/]+)?/actuator([/?]|$)");
    .batches[]
    | (first(.resource.attributes[]? | select(.key == "service.name") | .value.stringValue) // "unknown") as $service
    | .scopeSpans[].spans[]
    | . as $span
    | "trace \($id), service \($service), span \"\($span.name | gsub("token=[^& \"]*"; "token=..."))\"" as $where
    | (if any(.attributes[]?;
            (.key | IN("http.url", "url.full", "url.path", "http.target", "uri"))
            and (.value.stringValue // "" | actuator))
          or ($span.name | test(" /actuator([/? ]|$)"))
       then "FAIL: actuator span: \($where)" else empty end),
      (if (.parentSpanId // "") == "" and (.name | startswith("task "))
       then "FAIL: trace started by the scheduler: \($where)" else empty end),
      (if any(.. | strings; test("token=(?!REDACTED(&|$))"))
       then "FAIL: unredacted token: \($where)" else empty end)'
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

ids=$(search '{}' "$RETENTION")
count=$(wc -w <<<"$ids")
if ((count == 0 || count >= MAX_TRACES)); then
  echo "FAIL: found $((count)) stored traces, so not all of them could be checked"
  exit 1
fi

found=""
for id in $ids; do
  trace=$(get "$TEMPO/api/traces/$id")
  found+=$(bad_spans "$id" <<<"$trace")$'\n'
done
found=$(sed '/^$/d' <<<"$found")
if [[ -n "$found" ]]; then
  echo "$found"
  failed=1
else
  echo "OK: no actuator span, scheduler trace or unredacted token in $((count)) traces"
fi

exit "$failed"
