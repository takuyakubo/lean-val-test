/-!
# 題材3: 経費精算の承認ワークフロー — コードのモデル

`python/approval.py` の `ExpenseRequestV1` / `ExpenseRequestV2` を状態遷移系として写したもの。

* 1 つの申請の状態と、「誰が・どの操作をしたか」による遷移を表す。
* Python で例外（`WorkflowError`）になる操作は `none`（状態は変わらない）。
* 登場人物は番号で表す: 0 = 申請者, 1 = 課長, 2 = 部長, 3 = 経理。
  ただし **誰でもどの操作でも試せる** ものとしてモデル化する（権限チェックはコード側の責任）。
* 金額の単位は万円。

v1 は要件 v1.0 から、v2 は要件 v1.1 から実装したもの（`docs/03_approval/` 参照）。
-/

namespace Approval

/-- 申請の状態（`docs/03_approval/4_state_table.md` の状態遷移表と対応）。 -/
inductive Status where
  | draft           -- 下書き
  | submitted       -- 申請中
  | partlyApproved  -- 一次承認済（高額で、まだ 1 人しか承認していない）
  | approved        -- 承認済
  | returned        -- 差戻し
  | rejected        -- 却下
  | cancelled       -- 取消し
  | paid            -- 支払済
deriving DecidableEq, Repr

/-- 操作 -/
inductive Op where
  | submit             -- 申請する
  | approve            -- 承認する
  | ret                -- 差し戻す
  | reject             -- 却下する
  | cancel             -- 取り消す
  | edit (amount : Nat) -- 金額を修正する
  | pay                -- 支払う
deriving DecidableEq, Repr

/-- 申請 1 件の状態。Python の `ExpenseRequest` のフィールドと 1 対 1 に対応する。 -/
structure Req where
  status    : Status
  amount    : Nat
  approvals : List (Nat × Nat)  -- (承認者, 承認したときの金額)
  paidOut   : Bool              -- 実際に振込を実行したか
deriving DecidableEq, Repr

def applicant  : Nat := 0
def accountant : Nat := 3
/-- 高額とみなす金額（万円） -/
def threshold  : Nat := 10

def initReq : Req := ⟨.draft, 50, [], false⟩

def approverIds (r : Req) : List Nat := r.approvals.map Prod.fst

/-- 承認を 1 件記録し、必要な人数がそろえば承認済にする（v1/v2 共通）。 -/
def afterApprove (actor : Nat) (r : Req) : Req :=
  let approvals := (actor, r.amount) :: r.approvals
  if r.amount < threshold ∨ 2 ≤ approvals.length then
    { r with approvals, status := .approved }
  else
    { r with approvals, status := .partlyApproved }

/-- 承認者側の操作（承認・差戻し・却下）ができる状態か -/
def inReview (s : Status) : Prop := s = .submitted ∨ s = .partlyApproved
instance : DecidablePred inReview := fun s => by unfold inReview; infer_instance

/-- 申請者が編集・申請できる状態か -/
def editable (s : Status) : Prop := s = .draft ∨ s = .returned
instance : DecidablePred editable := fun s => by unfold editable; infer_instance

/-- v1（要件 v1.0 から実装）。 -/
def stepV1 (r : Req) (actor : Nat) : Op → Option Req
  | .submit =>
    if actor = applicant ∧ editable r.status then some { r with status := .submitted } else none
  | .approve =>
    if actor ≠ applicant ∧ actor ∉ approverIds r ∧ inReview r.status
    then some (afterApprove actor r) else none
  | .ret =>
    -- 差し戻しても、それまでの承認は残る
    if actor ≠ applicant ∧ inReview r.status then some { r with status := .returned } else none
  | .reject =>
    if actor ≠ applicant ∧ inReview r.status then some { r with status := .rejected } else none
  | .cancel =>
    -- 要件 v1.0「申請者はいつでも申請を取り消せる」をそのまま実装
    if actor = applicant ∧ r.status ≠ .rejected ∧ r.status ≠ .cancelled
    then some { r with status := .cancelled } else none
  | .edit n =>
    if actor = applicant ∧ editable r.status then some { r with amount := n } else none
  | .pay =>
    if actor = accountant ∧ r.status = .approved
    then some { r with status := .paid, paidOut := true } else none

/-- v2（要件 v1.1 から実装）。v1 との違いは `ret` と `cancel` の 2 か所だけ。 -/
def stepV2 (r : Req) (actor : Nat) : Op → Option Req
  | .submit =>
    if actor = applicant ∧ editable r.status then some { r with status := .submitted } else none
  | .approve =>
    if actor ≠ applicant ∧ actor ∉ approverIds r ∧ inReview r.status
    then some (afterApprove actor r) else none
  | .ret =>
    -- RQ3-2: 差し戻したら、それまでの承認はリセットする
    if actor ≠ applicant ∧ inReview r.status
    then some { r with status := .returned, approvals := [] } else none
  | .reject =>
    if actor ≠ applicant ∧ inReview r.status then some { r with status := .rejected } else none
  | .cancel =>
    -- RQ5: 支払済・却下・取消し済は取り消せない
    if actor = applicant ∧ r.status ≠ .rejected ∧ r.status ≠ .cancelled ∧ r.status ≠ .paid
    then some { r with status := .cancelled } else none
  | .edit n =>
    if actor = applicant ∧ editable r.status then some { r with amount := n } else none
  | .pay =>
    if actor = accountant ∧ r.status = .approved
    then some { r with status := .paid, paidOut := true } else none

abbrev Step := Req → Nat → Op → Option Req

/-- 到達可能な状態: 初期状態から、誰かが何かの操作を成功させ続けて行ける状態。
    人も金額も **任意の自然数** を許すので、BFS より広い（無限の）範囲を表す。 -/
inductive Reachable (step : Step) : Req → Prop
  | init : Reachable step initReq
  | step {r r' : Req} (actor : Nat) (op : Op) :
      Reachable step r → step r actor op = some r' → Reachable step r'

end Approval
