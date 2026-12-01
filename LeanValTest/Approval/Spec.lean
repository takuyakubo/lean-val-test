import LeanValTest.Approval.Model

/-!
# 題材3: 仕様の形式化

`docs/03_approval/3_requirements.md` の要件のうち、検証方法を「形式」とした 4 つを、
到達可能なすべての状態で成り立つべき性質として書く。

| 性質 | 要件 | 内容 |
|---|---|---|
| P1 | RQ2   | 申請者本人は承認者に含まれない |
| P2 | RQ3   | 承認済・支払済なら、承認者は重複せず、高額なら 2 人以上 |
| P3 | RQ3-2 | 承認済・支払済なら、どの承認も **今の金額** に対して行われている（v1.1 で追加） |
| P4 | RQ5   | 振込が実行されているのは、状態が支払済のときだけ（v1.1 で明確化） |

RQ7（承認履歴）、RQ8（5 営業日以内）は形式検証の対象外（`3_requirements.md` の「検証方法」欄）。
-/

namespace Approval

def approvedLike (s : Status) : Prop := s = .approved ∨ s = .paid
instance : DecidablePred approvedLike := fun s => by unfold approvedLike; infer_instance

def P1 (r : Req) : Prop := applicant ∉ approverIds r

def P2 (r : Req) : Prop :=
  approvedLike r.status →
    (approverIds r).Nodup ∧ 1 ≤ r.approvals.length ∧
    (threshold ≤ r.amount → 2 ≤ r.approvals.length)

def P3 (r : Req) : Prop :=
  approvedLike r.status → ∀ x ∈ r.approvals, x.2 = r.amount

def P4 (r : Req) : Prop := r.paidOut = true ↔ r.status = .paid

def Safe (r : Req) : Prop := P1 r ∧ P2 r ∧ P3 r ∧ P4 r

def Correct (step : Step) : Prop := ∀ r, Reachable step r → Safe r

instance : DecidablePred P1 := fun r => by unfold P1; infer_instance
instance : DecidablePred P2 := fun r => by unfold P2; infer_instance
instance : DecidablePred P3 := fun r => by unfold P3; infer_instance
instance : DecidablePred P4 := fun r => by unfold P4; infer_instance
instance : DecidablePred Safe := fun r => by unfold Safe; infer_instance

end Approval
