# 仕様書: 口座からの引き出し (v1.0)

## 概要

`withdraw(account, amount)` は口座から `amount` を引き出す。
残高が足りれば成功（`True`）して払い出し、足りなければ失敗（`False`）する。
**複数のスレッドから同時に呼ばれる** ことがある。

## 要件

| ID | 内容 |
|----|------|
| B1 | 残高は負にならない |
| B2 | どのタイミングでも「残高 + 払い出し総額 = 初期残高」が成り立つ（お金が消えたり湧いたりしない） |

## メモ

B1 だけを書いて満足しがちだが、それでは「二重払い出し」（lost update）は検出できない。
`LeanValTest/Bank/BoundedCheck.lean` の (1) と (2) を比べると、B1 だけでは反例が出ず、B2 を加えると出ることがわかる。

## 対応するファイル

- 実装: `python/bank.py`
- Lean モデル: `LeanValTest/Bank/Model.lean`
- 形式仕様: `LeanValTest/Bank/Spec.lean`
