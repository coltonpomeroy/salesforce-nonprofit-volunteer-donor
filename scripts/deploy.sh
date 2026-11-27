#!/usr/bin/env bash
# One shot setup: deploy, assign permissions, run tests, load fictional sample data, schedule the nightly job.
# Usage: ./scripts/deploy.sh <org alias>
set -euo pipefail
ORG="${1:-nonprofit-hub}"
TESTS=(ShiftSignupServiceTest DonorStatsServiceTest RecurringGiftServiceTest NonprofitDashboardControllerTest NonprofitSettingsTest)
DEPLOY_ARGS=(); RUN_ARGS=()
for t in "${TESTS[@]}"; do DEPLOY_ARGS+=(--tests "$t"); RUN_ARGS+=(--class-names "$t"); done
sf project deploy start --source-dir force-app --target-org "$ORG" --test-level RunSpecifiedTests "${DEPLOY_ARGS[@]}" --wait 30
sf org assign permset --name Nonprofit_Hub_Admin --target-org "$ORG" || true
sf apex run test --target-org "$ORG" "${RUN_ARGS[@]}" --code-coverage --result-format human --wait 30
sf apex run --file scripts/apex/load-sample-data.apex --target-org "$ORG"
sf apex run --file scripts/apex/schedule-nightly.apex --target-org "$ORG" || echo "Nightly job already scheduled."
echo "Done. Open the dashboard: sf org open --target-org $ORG --path lightning/n/Nonprofit_Dashboard"
