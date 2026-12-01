import LeanValTest.Inventory.Model
import LeanValTest.Inventory.BoundedCheck
import LeanValTest.Approval.Model

/-!
# 差分テスト用のケース生成

Lean のモデル（`reserveAllV1` / `reserveAllV2`）に入力を流し、期待出力を JSON に書き出す。
Python 側（`python/tests/test_differential.py`）が同じ入力を本物の実装に流して比較する。

**なぜ必要か**: Lean で証明したのは「Lean のモデル」の性質であって、Python コードそのものではない。
モデルが実装を正しく写せているか（忠実性）は、別途こうした突き合わせで確認する必要がある。
AWS Project C2 でも「Lean プログラムと実コードが同じ振る舞いをするか」を比較する段階がある。
-/

open Inventory

def boolJson (b : Bool) : String := if b then "true" else "false"

def caseJson (s : Int) (qs : List Int) : String :=
  let (ok1, st1) := reserveAllV1 s qs
  let (ok2, st2) := reserveAllV2 s qs
  s!"\{\"stock\": {s}, \"qtys\": {qs}, " ++
  s!"\"v1\": [{boolJson ok1}, {st1}], \"v2\": [{boolJson ok2}, {st2}]}"

/-! ## 題材3: ランダムな操作列（決定的な疑似乱数）を Lean モデルで実行し、各ステップ後の状態を記録 -/

namespace ApprovalCases
open Approval

def statusName : Status → String
  | .draft => "draft" | .submitted => "submitted" | .partlyApproved => "partlyApproved"
  | .approved => "approved" | .returned => "returned" | .rejected => "rejected"
  | .cancelled => "cancelled" | .paid => "paid"

/-- 線形合同法。Python 側では乱数を使わず、ここで作った操作列をそのまま再生する。 -/
def lcg (x : Nat) : Nat := (x * 1103515245 + 12345) % 2147483648

def opJson : Op → String
  | .submit => "[\"submit\"]" | .approve => "[\"approve\"]" | .ret => "[\"return_\"]"
  | .reject => "[\"reject\"]" | .cancel => "[\"cancel\"]" | .pay => "[\"pay\"]"
  | .edit n => s!"[\"edit\", {n}]"

def opsPool : List Op := [.submit, .approve, .ret, .reject, .cancel, .edit 80, .edit 5, .pay]

def reqJson (ok : Bool) (r : Req) : String :=
  let aps := (r.approvals.mergeSort (fun a b => a.1 ≤ b.1)).map fun (p, m) => s!"[{p}, {m}]"
  s!"\{\"ok\": {boolJson ok}, \"status\": \"{statusName r.status}\", \"amount\": {r.amount}, " ++
  s!"\"approvals\": [{", ".intercalate aps}], \"paid_out\": {boolJson r.paidOut}}"

/-- 1 本の操作列を v1/v2 で実行して JSON にする。 -/
def sequenceJson (seed len : Nat) : String × Nat := Id.run do
  let mut x := seed
  let mut steps : List String := []
  let mut r1 := initReq
  let mut r2 := initReq
  for _ in [0:len] do
    x := lcg x
    let actor := (x / 65536) % 4
    x := lcg x
    let op := opsPool.getD ((x / 65536) % opsPool.length) .submit
    let (ok1, r1') := match stepV1 r1 actor op with | some r => (true, r) | none => (false, r1)
    let (ok2, r2') := match stepV2 r2 actor op with | some r => (true, r) | none => (false, r2)
    r1 := r1'; r2 := r2'
    steps := steps ++ [s!"\{\"actor\": {actor}, \"op\": {opJson op}, " ++
      s!"\"v1\": {reqJson ok1 r1}, \"v2\": {reqJson ok2 r2}}"]
  return ("[" ++ ",\n    ".intercalate steps ++ "]", x)

end ApprovalCases

def main : IO Unit := do
  IO.FS.createDirAll "cases"
  let lines := inputs.map fun (s, qs) => caseJson s qs
  let body := "[\n  " ++ ",\n  ".intercalate lines ++ "\n]\n"
  IO.FS.writeFile "cases/inventory_cases.json" body
  IO.println s!"wrote {lines.length} cases to cases/inventory_cases.json"

  -- 題材3: 500 本 × 15 ステップ
  let mut seed := 42
  let mut seqs : List String := []
  for _ in [0:500] do
    let (j, seed') := ApprovalCases.sequenceJson seed 15
    seqs := seqs ++ [j]
    seed := seed'
  IO.FS.writeFile "cases/approval_cases.json" ("[\n  " ++ ",\n  ".intercalate seqs ++ "\n]\n")
  IO.println s!"wrote {seqs.length} sequences to cases/approval_cases.json"
