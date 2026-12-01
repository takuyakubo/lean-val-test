import LeanValTest.Inventory.Model

/-!
# 題材1: 境界付きチェック（反例探索）

証明に取りかかる前に、小さな範囲の入力を **全部** 試して仕様違反を探す。
AWS Project C2 の説明でいう bounded model checking に相当する段階
（ここでは状態遷移がない純粋関数なので、単なる全列挙になる）。

* 在庫: 0〜5
* 注文: 長さ 0〜3、各数量 -1〜5

「この範囲で反例がない」は証明ではない。しかし反例が **ある** なら、それは確定したバグである。
-/

namespace Inventory

/-- 仕様の判定版（Bool）。`Spec.lean` の `R2 ∧ R3 ∧ R4` を 1 入力について計算する。 -/
def checkOne (f : Int → List Int → Bool × Int) (stock : Int) (qtys : List Int) : Bool :=
  let acceptable := qtys.all (fun q => 0 < q) && decide (qtys.sum ≤ stock)
  let r := f stock qtys
  let r23 := if acceptable then r == (true, stock - qtys.sum) else r == (false, stock)
  let r4 := !decide (0 ≤ stock) || decide (0 ≤ r.2)   -- 「在庫≥0 ならば 結果≥0」
  r23 && r4

/-- `xs` から長さ `n` 以下のリストをすべて作る。 -/
def listsUpTo (xs : List Int) : Nat → List (List Int)
  | 0 => [[]]
  | n + 1 => [] :: (xs.flatMap fun x => (listsUpTo xs n).map (x :: ·))

def stocks : List Int := (List.range 6).map Int.ofNat
def qtyValues : List Int := (List.range 7).map (fun n => Int.ofNat n - 1)  -- -1..5
def inputs : List (Int × List Int) :=
  stocks.flatMap fun s => (listsUpTo qtyValues 3).map (s, ·)

/-- 反例を集める。 -/
def counterexamples (f : Int → List Int → Bool × Int) : List (Int × List Int × (Bool × Int)) :=
  inputs.filterMap fun (s, qs) =>
    if checkOne f s qs then none else some (s, qs, f s qs)

-- 試す入力の数
#eval inputs.length
-- v1: 反例が見つかる。最小は 在庫 1 に [1, 1] → 成功して在庫 -1
#eval (counterexamples reserveAllV1).length
#eval (counterexamples reserveAllV1).take 5
-- v2: この範囲では反例なし
#eval (counterexamples reserveAllV2).length

/-- 見つかった反例（わかりやすいもの）を「定理」として固定しておく（回帰防止）。 -/
theorem v1_counterexample : reserveAllV1 5 [3, 3] = (true, -1) := by decide

end Inventory
