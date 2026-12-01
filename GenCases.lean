import LeanValTest.Inventory.Model
import LeanValTest.Inventory.BoundedCheck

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

def main : IO Unit := do
  let lines := inputs.map fun (s, qs) => caseJson s qs
  let body := "[\n  " ++ ",\n  ".intercalate lines ++ "\n]\n"
  IO.FS.createDirAll "cases"
  IO.FS.writeFile "cases/inventory_cases.json" body
  IO.println s!"wrote {lines.length} cases to cases/inventory_cases.json"
