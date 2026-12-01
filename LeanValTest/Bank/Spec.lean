import LeanValTest.Bank.Model

/-!
# 題材2: 仕様の形式化

`docs/02_bank_spec.md` の要件を、「到達可能なすべての状態で成り立つべき性質（不変条件）」として書く。

* B1: 残高は負にならない
* B2: 残高 + 払い出し総額 = 初期残高（お金が消えたり湧いたりしない）

B1 だけだと v1 のバグは **見逃される**（`BoundedCheck.lean` で確認できる）。
「何を検証するか」を決めるのは人間（あるいは仕様書）の仕事で、
Lean は「決めた性質が成り立つか」を厳密に判定するだけ、という分担がよくわかる例。
-/

namespace Bank

def B1 (_c : Config) (s : State) : Prop := 0 ≤ s.bal
def B2 (c : Config) (s : State) : Prop := s.bal + s.paid = c.init

/-- 実装 `step` が仕様を満たす: 初期残高が 0 以上なら、到達可能などの状態でも B1 ∧ B2。 -/
def Correct (step : Step) : Prop :=
  ∀ c : Config, 0 ≤ c.init → ∀ s, Reachable step c s → B1 c s ∧ B2 c s

end Bank
