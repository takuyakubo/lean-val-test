import LeanValTest.Bank.Model
import LeanValTest.Bank.Spec

/-!
# 題材2: 証明

* v1: BFS で見つけた反例トレースを、そのまま `Reachable` の証明として組み立て、仕様違反を証明する。
* v2: **初期残高・引き出し額が何であっても**、到達可能な全状態で B1 ∧ B2 が成り立つことを証明する。

v2 の証明の形は「帰納的不変条件」:
1. 初期状態で成り立つ
2. 成り立っている状態から 1 ステップ進んでも成り立つ
⇒ 到達可能な全状態で成り立つ（`Reachable` に関する帰納法）

BFS は状態を列挙するので有限の範囲しか見られないが、この証明は無限の状態空間をカバーする。
-/

namespace Bank

/-! ## 一般的な補題: 「1 ステップが不変条件を保つ」なら「到達可能な全状態で成り立つ」 -/

/-- 1 スレッドのステップが、残高の非負性と（残高 + 払出総額）を保つこと。 -/
def StepPreserves (step : Step) : Prop :=
  ∀ amt bal paid pc b p pc', 0 ≤ bal → step amt bal paid pc = some (b, p, pc') →
    0 ≤ b ∧ b + p = bal + paid

/-- `next` で行ける状態は「T1 を 1 ステップ進めた状態」か「T2 を 1 ステップ進めた状態」のどちらか。 -/
theorem mem_next {step : Step} {c : Config} {s s' : State}
    (h : s' ∈ (next step c s).map Prod.snd) :
    (∃ b p pc, step c.amt1 s.bal s.paid s.pc1 = some (b, p, pc) ∧
      s' = { s with bal := b, paid := p, pc1 := pc }) ∨
    (∃ b p pc, step c.amt2 s.bal s.paid s.pc2 = some (b, p, pc) ∧
      s' = { s with bal := b, paid := p, pc2 := pc }) := by
  unfold next at h
  rcases h1 : step c.amt1 s.bal s.paid s.pc1 with _ | ⟨b1, p1, q1⟩ <;>
  rcases h2 : step c.amt2 s.bal s.paid s.pc2 with _ | ⟨b2, p2, q2⟩ <;>
  simp_all <;>
  rcases h with rfl | rfl <;> simp

theorem next_preserves {step : Step} (hstep : StepPreserves step) (c : Config)
    {s s' : State} (hinv : 0 ≤ s.bal ∧ s.bal + s.paid = c.init)
    (hmem : s' ∈ (next step c s).map Prod.snd) : 0 ≤ s'.bal ∧ s'.bal + s'.paid = c.init := by
  rcases mem_next hmem with ⟨b, p, pc, heq, rfl⟩ | ⟨b, p, pc, heq, rfl⟩ <;>
  · have := hstep _ _ _ _ _ _ _ hinv.1 heq
    exact ⟨this.1, by simp only; omega⟩

theorem correct_of_stepPreserves {step : Step} (hstep : StepPreserves step) : Correct step := by
  intro c hinit s hreach
  induction hreach with
  | init => exact ⟨hinit, by simp [B2, initState]⟩
  | step _ hmem ih => exact next_preserves hstep c ih hmem

/-! ## v2 は正しい -/

theorem stepV2_preserves : StepPreserves stepV2 := by
  intro amt bal paid pc b p pc' hbal h
  unfold stepV2 at h
  split at h
  · -- idle → read: 共有状態は変わらない
    simp only [Option.some.injEq, Prod.mk.injEq] at h
    omega
  · rename_i v
    split at h
    · -- 残高不足で失敗: 変わらない
      simp only [Option.some.injEq, Prod.mk.injEq] at h
      omega
    · split at h
      · -- CAS 成功: bal = v かつ amt ≤ v
        simp only [Option.some.injEq, Prod.mk.injEq] at h
        omega
      · -- CAS 失敗でやり直し: 変わらない
        simp only [Option.some.injEq, Prod.mk.injEq] at h
        omega
  · simp at h

theorem v2_correct : Correct stepV2 :=
  correct_of_stepPreserves stepV2_preserves

/-! ## v1 は正しくない（BFS が見つけたトレースを証明に起こす） -/

/-- 反例トレース: 残高 100、T1 と T2 が 80 ずつ。
    T1 読む(100) → T2 読む(100) → T1 書く(20) → T2 書く(20)。
    最終状態で 残高 20 + 払出 160 = 180 ≠ 100。 -/
theorem v1_incorrect : ¬ Correct stepV1 := by
  intro h
  have r0 : Reachable stepV1 ⟨100, 80, 80⟩ ⟨100, 0, .idle, .idle⟩ := .init
  have r1 : Reachable stepV1 ⟨100, 80, 80⟩ ⟨100, 0, .read 100, .idle⟩ :=
    .step r0 (by decide)
  have r2 : Reachable stepV1 ⟨100, 80, 80⟩ ⟨100, 0, .read 100, .read 100⟩ :=
    .step r1 (by decide)
  have r3 : Reachable stepV1 ⟨100, 80, 80⟩ ⟨20, 80, .done, .read 100⟩ :=
    .step r2 (by decide)
  have r4 : Reachable stepV1 ⟨100, 80, 80⟩ ⟨20, 160, .done, .done⟩ :=
    .step r3 (by decide)
  have := (h _ (by decide) _ r4).2
  simp [B2] at this

/-! 証明が `sorry` などの抜け道に頼っていないことの確認。
    `propext` / `Classical.choice` / `Quot.sound` は Lean の標準的な公理なので問題ない。 -/
#print axioms v1_incorrect
#print axioms v2_correct

end Bank
