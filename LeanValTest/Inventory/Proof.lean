import LeanValTest.Inventory.Model
import LeanValTest.Inventory.Spec

/-!
# 題材1: 証明

* v1 は仕様を満たさない（反例付きで **否定を証明** する）
* v2 は仕様を満たす（**すべての** 在庫・注文リストについて証明する）

境界付きチェックは「5 以下の在庫、長さ 3 以下の注文」しか見ていなかったが、
ここでの証明は在庫が 10 億でも注文が 1 万件でも成り立つ。
-/

namespace Inventory

/-- `List.any` が false ⇔ 全要素で述語が false。証明で何度も使う補助定理。 -/
private theorem any_le_zero_false {qtys : List Int} :
    qtys.any (fun q => decide (q ≤ 0)) = false ↔ ∀ q ∈ qtys, 0 < q := by
  simp only [List.any_eq_false, decide_eq_true_eq, Int.not_le]

/-! ## v1 は仕様違反 -/

theorem v1_violates_R4 : ¬ R4 reserveAllV1 := by
  intro h
  have := h 5 [3, 3] (by decide)
  -- reserveAllV1 5 [3,3] = (true, -1) なので 0 ≤ -1 となり矛盾
  simp [reserveAllV1] at this

theorem v1_incorrect : ¬ Correct reserveAllV1 :=
  fun h => v1_violates_R4 h.2.2

/-! ## v2 は仕様を満たす -/

theorem v2_R2 : R2 reserveAllV2 := by
  intro stock qtys ⟨hpos, hsum⟩
  have : qtys.any (fun q => decide (q ≤ 0)) = false := any_le_zero_false.mpr hpos
  simp [reserveAllV2, this, hsum]

theorem v2_R3 : R3 reserveAllV2 := by
  intro stock qtys hnot
  unfold reserveAllV2
  split
  · rfl
  · rename_i hany
    have hpos : ∀ q ∈ qtys, 0 < q := any_le_zero_false.mp (by simpa using hany)
    have hsum : ¬ qtys.sum ≤ stock := fun h => hnot ⟨hpos, h⟩
    simp [hsum]

theorem v2_R4 : R4 reserveAllV2 := by
  intro stock qtys hstock
  unfold reserveAllV2
  split
  · exact hstock
  · split
    · simp only; omega
    · exact hstock

theorem v2_correct : Correct reserveAllV2 :=
  ⟨v2_R2, v2_R3, v2_R4⟩

/-! 証明が `sorry` などの抜け道に頼っていないことの確認。
    `propext` / `Classical.choice` / `Quot.sound` は Lean の標準的な公理なので問題ない。 -/
#print axioms v1_incorrect
#print axioms v2_correct

end Inventory
