#!/usr/bin/env bash
# 레포 전체 보안 점검 스크립트
# 사용법: bash scripts/scan-all.sh
# 결과: scan-results/<날짜>-<커밋>/ 에 도구별 원본 출력과 summary.txt 저장
set -u
cd "$(git rev-parse --show-toplevel)"
export PATH="$HOME/go/bin:$PATH"

OUT="scan-results/$(date +%Y%m%d-%H%M)-$(git rev-parse --short HEAD)"
mkdir -p "$OUT"
SUMMARY="$OUT/summary.txt"
: > "$SUMMARY"

log() { echo "$*" | tee -a "$SUMMARY"; }
need() { command -v "$1" >/dev/null || { log "[$1] 설치되지 않음 - 건너뜀"; return 1; }; }

log "# 보안 점검 요약 ($(git rev-parse --short HEAD), $(date '+%Y-%m-%d %H:%M'))"

# 1) 시크릿: 현재 파일 / git 히스토리
if need gitleaks; then
  gitleaks dir . --redact --no-banner -r "$OUT/gitleaks-dir.json" -f json \
    >/dev/null 2>&1
  log "gitleaks (현재 파일)   : $(jq length "$OUT/gitleaks-dir.json")건"
  gitleaks git . --redact --no-banner -r "$OUT/gitleaks-git.json" -f json \
    >/dev/null 2>&1
  log "gitleaks (git 히스토리): $(jq length "$OUT/gitleaks-git.json")건"
fi

# 2) Go 의존성 / 코드
for s in auth-service api-service; do
  if need govulncheck; then
    (cd "$s" && govulncheck ./... > "../$OUT/govulncheck-$s.txt" 2>&1)
    n=$(grep -oE 'affected by [0-9]+' "$OUT/govulncheck-$s.txt" | grep -oE '[0-9]+' || echo 0)
    log "govulncheck $s : ${n}건 (실제 호출 경로)"
  fi
  if need gosec; then
    (cd "$s" && gosec -fmt json -out "../$OUT/gosec-$s.json" ./... >/dev/null 2>&1)
    log "gosec $s       : $(jq '.Stats.found' "$OUT/gosec-$s.json")건"
  fi
done

# 3) npm 의존성
if need npm; then
  (cd frontend && npm audit --json > "../$OUT/npm-audit.json" 2>/dev/null)
  log "npm audit             : $(jq '.metadata.vulnerabilities.total' "$OUT/npm-audit.json")건"
fi

# 4) 전체 의존성 교차 검증
if need osv-scanner; then
  osv-scanner scan -r . --format json > "$OUT/osv.json" 2>/dev/null
  # 같은 취약점이 GO-/GHSA-/CVE- 별칭으로 중복 집계되지 않도록 groups 기준으로 센다
  log "osv-scanner           : $(jq '[.results[]?.packages[]? | .groups | length] | add // 0' "$OUT/osv.json")건 (고유 취약점, Go 모듈 기준)"
fi

# 5) Dockerfile
if need hadolint; then
  hadolint --no-fail */Dockerfile > "$OUT/hadolint.txt" 2>&1
  log "hadolint              : $(grep -c ' DL' "$OUT/hadolint.txt")건"
fi
if need trivy; then
  trivy config --quiet --format json . > "$OUT/trivy-config.json" 2>/dev/null
  for sev in CRITICAL HIGH MEDIUM LOW; do
    c=$(jq "[.Results[]?.Misconfigurations[]? | select(.Severity==\"$sev\")] | length" "$OUT/trivy-config.json")
    log "trivy config $sev : ${c}건"
  done
fi

echo
echo "결과 저장 위치: $OUT"
