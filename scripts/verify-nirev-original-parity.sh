#!/usr/bin/env bash
set -euo pipefail
screen="lib/features/nirev/nirev_screen.dart"
service="lib/services/nirev_service.dart"
fail() { echo "NIREV parity check failed: $1" >&2; exit 1; }
[[ -f "$screen" ]] || fail "NIREV screen missing"
[[ -f "$service" ]] || fail "NIREV service missing"
for token in "Dashboard" "Assessment" "Analytics" "Progress" "Reports" "Classroom" "Settings" "_start()" "_score(" "_exportPdf" "_openClass" "_assign"; do
  grep -Fq "$token" "$screen" || fail "missing feature: $token"
done
for skill in grammar vocabulary writing reading; do
  grep -Fq "'$skill'" "$screen" || fail "missing assessment skill: $skill"
done
! grep -Fq "primaryEmail" "$screen" || fail "fixed default email reference remains"
! grep -Fq "reza.amrlife@gmail.com" "$service" || fail "personal email is hard-coded"
grep -Fq "currentRole=='teacher'?'teacher_id':'student_id'" "$screen" || fail "role-aware assignment loading missing"
echo "NIREV integration parity checks passed."
