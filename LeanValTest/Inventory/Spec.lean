/-!
# 題材1: 在庫の一括引当 — 仕様の形式化

`docs/01_inventory_spec.md` の日本語仕様を、Lean の命題（Prop）に翻訳したもの。

仕様書の各要件と 1 対 1 に対応させてある。
ここに書いたものが「正しさの定義」になるので、レビューで一番見るべきはこのファイル。
-/

namespace Inventory

/-- 実装の型: 在庫と注文リストを受け取り、(成否, 処理後の在庫) を返す。 -/
abbrev Impl := Int → List Int → Bool × Int

/-- 「受け付けてよい注文か」: すべての数量が正、かつ合計が在庫以下（R1, R2）。 -/
def Acceptable (stock : Int) (qtys : List Int) : Prop :=
  (∀ q ∈ qtys, 0 < q) ∧ qtys.sum ≤ stock

/-- R2: 受け付けてよい注文なら、成功し、在庫は合計分だけ減る。 -/
def R2 (f : Impl) : Prop :=
  ∀ stock qtys, Acceptable stock qtys → f stock qtys = (true, stock - qtys.sum)

/-- R3: 受け付けられない注文なら、失敗し、在庫は変わらない（全部か無しか）。 -/
def R3 (f : Impl) : Prop :=
  ∀ stock qtys, ¬ Acceptable stock qtys → f stock qtys = (false, stock)

/-- R4: 在庫が 0 以上なら、処理後も 0 以上（在庫は負にならない）。 -/
def R4 (f : Impl) : Prop :=
  ∀ stock qtys, 0 ≤ stock → 0 ≤ (f stock qtys).2

/-- 仕様全体。 -/
def Correct (f : Impl) : Prop := R2 f ∧ R3 f ∧ R4 f

/-!
### 形式化して初めて気づいたこと（仕様の穴）

日本語仕様 v1.0 には「空の注文リスト `[]`」の扱いが書かれていなかった。
`Acceptable` をそのまま書くと `[]` は「全数量が正（空なので真）」かつ「合計 0 ≤ 在庫」で
**成功・在庫不変** になる。これは仕様書側で決めるべきことなので、
仕様書を v1.1 に改訂して「空リストは成功・在庫不変」と明記した。

（AWS Project C2 の説明で「コードのバグだけでなく仕様のバグも見つかる」とあるのは、
  こういう「形式化しようとすると書けない／決めないといけない箇所」が露出するため。）
-/

end Inventory
