import LeanValTest.Approval.Model
import LeanValTest.Approval.Spec

/-!
# 題材3: 証明

* v1: BFS が見つけた 2 つのトレースを `Reachable` の証明に起こし、P3・P4 違反を証明する。
* v2: 人数も金額も任意（自然数すべて）のもとで、到達可能な全状態が P1〜P4 を満たすことを証明する。

v2 の証明では、P1〜P4 そのままでは帰納法が回らない
（「1 ステップ後も成り立つ」を示すのに情報が足りない）ので、補助的な条件を足した
**帰納的不変条件** `Inv` を使う。補助条件は次のとおり（どれも状態遷移表から読み取れる事実）:

* 下書き・申請中・差戻しでは、承認は 1 件もない
* 一次承認済では、承認はちょうど 1 件
* 一次承認済でも、承認はすべて今の金額に対するもの
-/

namespace Approval

def Inv (r : Req) : Prop :=
  applicant ∉ approverIds r ∧
  (approverIds r).Nodup ∧
  (r.paidOut = true ↔ r.status = .paid) ∧
  ((r.status = .draft ∨ r.status = .submitted ∨ r.status = .returned) → r.approvals = []) ∧
  (r.status = .partlyApproved → r.approvals.length = 1) ∧
  ((r.status = .partlyApproved ∨ r.status = .approved ∨ r.status = .paid) →
    ∀ x ∈ r.approvals, x.2 = r.amount) ∧
  ((r.status = .approved ∨ r.status = .paid) →
    1 ≤ r.approvals.length ∧ (threshold ≤ r.amount → 2 ≤ r.approvals.length))

theorem inv_init : Inv initReq := by
  simp [Inv, initReq, approverIds]

theorem stepV2_inv {r r' : Req} {a : Nat} {op : Op}
    (hi : Inv r) (h : stepV2 r a op = some r') : Inv r' := by
  rcases r with ⟨st, amt, aps, po⟩
  obtain ⟨i1, i2, i3, i4, i5, i6, i7⟩ := hi
  cases op <;> simp only [stepV2] at h <;> split at h <;>
    simp only [Option.some.injEq, reduceCtorEq] at h <;> subst h
  all_goals
    rename_i hc
    try simp only [afterApprove] at *
    try split
    all_goals
      cases st <;>
      simp_all [Inv, approverIds, editable, inReview, applicant, threshold, @eq_comm Nat 0] <;>
      exact i6

/-- 不変条件から仕様 P1〜P4 が出る。 -/
theorem safe_of_inv {r : Req} (hi : Inv r) : Safe r := by
  obtain ⟨i1, i2, i3, -, -, i6, i7⟩ := hi
  refine ⟨i1, fun h => ⟨i2, i7 h⟩, fun h => i6 ?_, i3⟩
  rcases h with h | h <;> simp [h]

theorem v2_correct : Correct stepV2 := by
  intro r hr
  apply safe_of_inv
  induction hr with
  | init => exact inv_init
  | step _ _ _ h ih => exact stepV2_inv ih h

/-! ## v1 は正しくない（BFS のトレースを証明に起こす） -/

/-- P3 違反: 課長が 50 万で承認 → 課長が差戻し → 80 万に増額 → 再申請 → 部長が承認。
    承認済になるが、課長の承認は 50 万に対するもの。 -/
theorem v1_violates_P3 : ¬ Correct stepV1 := by
  intro h
  have r1 := Reachable.step (step := stepV1) 0 .submit .init rfl
  have r2 := Reachable.step 1 .approve r1 rfl
  have r3 := Reachable.step 1 .ret r2 rfl
  have r4 := Reachable.step 0 (.edit 80) r3 rfl
  have r5 := Reachable.step 0 .submit r4 rfl
  have r6 : Reachable stepV1 ⟨.approved, 80, [(2, 80), (1, 50)], false⟩ :=
    Reachable.step 2 .approve r5 rfl
  have := (h _ r6).2.2.1
  simp [P3, approvedLike] at this

/-- P4 違反: 承認 → 支払 → 申請者が取消し。振込済なのに状態は「取消し」。 -/
theorem v1_violates_P4 : ¬ Correct stepV1 := by
  intro h
  have r1 := Reachable.step (step := stepV1) 0 .submit .init rfl
  have r2 := Reachable.step 1 .approve r1 rfl
  have r3 := Reachable.step 2 .approve r2 rfl
  have r4 := Reachable.step 3 .pay r3 rfl
  have r5 := Reachable.step 0 .cancel r4 rfl
  have := (h _ r5).2.2.2
  simp [P4] at this

#print axioms v1_violates_P3
#print axioms v1_violates_P4
#print axioms v2_correct

end Approval
