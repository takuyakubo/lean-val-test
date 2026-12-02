#!/usr/bin/env bash
# すべての TLC 検査を実行し、期待どおりの結果（反例あり / なし）になったかを表示する。
set -uo pipefail
cd "$(dirname "$0")"
mkdir -p out
fail=0
# 形式: <spec> <cfg> <期待: ok | violation>
while read -r spec cfg expect; do
  [ -z "$spec" ] && continue
  name="$(basename "$cfg" .cfg)"
  start=$(date +%s)
  ./tlc.sh "$spec" "cfg/$cfg" > "out/$name.txt" 2>&1
  code=$?
  secs=$(( $(date +%s) - start ))
  states=$(grep -Eo '[0-9,]+ distinct states found' "out/$name.txt" | tail -1 | tr -d ',' | cut -d' ' -f1)
  if grep -q "No error has been found" "out/$name.txt"; then got=ok
  elif grep -qE "is violated|Temporal properties were violated" "out/$name.txt"; then got=violation
  else got="error(exit=$code)"; fi
  mark=$([ "$got" = "$expect" ] && echo "✔" || { fail=1; echo "✖"; })
  printf '%s %-22s expect=%-9s got=%-9s states=%-6s %ss\n' "$mark" "$name" "$expect" "$got" "${states:-?}" "$secs"
done <<'LIST'
Inventory.tla InventoryV1.cfg       violation
Inventory.tla InventoryV2.cfg       ok
Bank.tla      BankV1_B1only.cfg     ok
Bank.tla      BankV1.cfg            violation
Bank.tla      BankV2.cfg            ok
Approval.tla  ApprovalV1_P3.cfg     violation
Approval.tla  ApprovalV1_P4.cfg     violation
Approval.tla  ApprovalV2.cfg        ok
Approval.tla  ApprovalV2_W3.cfg     violation
Approval.tla  ApprovalV2_NoFairness.cfg violation
LIST
echo "TLC の出力（反例トレースを含む）は tla/out/ にある"
exit $fail
