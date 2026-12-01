/-!
# 題材1: 在庫の一括引当 — コードのモデル

`python/inventory.py` の 2 つの関数を、Lean の関数として **そのまま書き写した** もの。

* Python の `int` は多倍長整数で負にもなるので、Lean でも `Int` を使う
  （`Nat` を使うと `3 - 5 = 0` に丸められ、バグが隠れてしまう）。
* Python の「for で回して条件に当たったら早期 return」は `List.any` と同じ意味になる。

このファイルは「仕様」ではなく「実装の写し」である点に注意。
仕様は `Spec.lean` に別に書く。
-/

namespace Inventory

/-- v1（バグあり）: 各注文を「単独で」在庫と比べている。 -/
def reserveAllV1 (stock : Int) (qtys : List Int) : Bool × Int :=
  if qtys.any (fun q => q ≤ 0 || q > stock) then
    (false, stock)
  else
    (true, stock - qtys.sum)

/-- v2（修正版）: 数量の妥当性を見たうえで「合計」を在庫と比べる。 -/
def reserveAllV2 (stock : Int) (qtys : List Int) : Bool × Int :=
  if qtys.any (fun q => q ≤ 0) then
    (false, stock)
  else if qtys.sum ≤ stock then
    (true, stock - qtys.sum)
  else
    (false, stock)

end Inventory
