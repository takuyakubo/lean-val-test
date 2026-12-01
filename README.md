# lean-val-test — 仕様書とコードを Lean で検証するトイプロブレム

AWS が発表した Project C2（[Publickey の記事](https://www.publickey1.jp/blog/26/awsproject_c2ailean.html)）は、
AI エージェントが **仕様とコードから Lean のプログラムを生成し、両者の振る舞いを比べてバグを見つける** 仕組みです。

このリポジトリでは、AWS の仕組みを使わずにその流れを **手で 1 段ずつ** 追えるようにしています。
C2 では AI がやる部分（Lean への翻訳）も、ここではファイルとして残し、読めるようにしています。

## 流れ（C2 のワークフローとの対応）

```
 仕様書 (docs/*.md)          コード (python/*.py)
      │                            │
      │ ① 形式化                    │ ② モデル化
      ▼                            ▼
 Lean の仕様 (Spec.lean)     Lean のモデル (Model.lean)
      └──────────┬─────────────────┘
                 │ ③ 境界付き探索で反例を探す (BoundedCheck.lean)
                 ▼
          反例（入力 / 実行トレース）
                 │ ④ 実コードで再現テストを書く (python/tests/)
                 ▼
          修正 (v1 → v2)
                 │ ⑤ 全入力について証明する (Proof.lean)
                 ▼
          「バグがないこと」の証明
                 │ ⑥ モデルと実コードの一致を確認 (差分テスト)
```

| 段階 | C2（記事より） | このリポジトリ |
|---|---|---|
| ①② | AI がコードとドキュメントから本来の振る舞いを導き、Lean で書く | `Spec.lean` / `Model.lean` を手書き |
| ③ | 境界付きモデル検査（幅優先探索）で Lean とコードの振る舞いを比べる | `BoundedCheck.lean`（全列挙・BFS） |
| ④ | AI が実コードにテストを書き、バグの実在を示す | `python/tests/test_*.py`（`xfail(strict=True)`） |
| ⑤ | 一致すれば「バグがない」ことを証明できる | `Proof.lean`（`v2_correct`） |
| ⑥ | Lean とコードが同じ振る舞いか比べる | `GenCases.lean` → `test_differential.py` |

## 題材

### 題材1: 在庫の一括引当（逐次処理のバグ）

- 仕様: [docs/01_inventory_spec.md](docs/01_inventory_spec.md)
- バグ: 各注文を **単独で** 在庫と比べている。在庫 5 に `[3, 3]` を引き当てると、どちらも 5 以下なので通り、在庫が -1 になる。
- 見どころ
  - Python の `int` に合わせて Lean でも `Int` を使う。`Nat` だと `5 - 6 = 0` に丸められ、**バグが消えてしまう**。モデル化を誤るとバグを見逃す例。
  - 形式化の途中で **仕様の穴**（空リストの扱い）が見つかり、仕様書を v1.1 に改訂した。C2 の説明にある「仕様側のバグも見つかる」にあたる。

### 題材2: 口座からの同時引き出し（並行処理のバグ）

- 仕様: [docs/02_bank_spec.md](docs/02_bank_spec.md)
- バグ: `read → check → write` がアトミックでない。残高 100 から 2 スレッドが同時に 80 ずつ引き出すと、両方成功して 160 払い出される（lost update）。
- 見どころ
  - BFS が **最短の反例トレース** を出す:
    ```
    T1: idle → read 100   (bal=100, paid=0)
    T2: idle → read 100   (bal=100, paid=0)
    T1: read 100 → done   (bal=20,  paid=80)
    T2: read 100 → done   (bal=20,  paid=160)   ← 100 しかないのに 160 払い出し
    ```
  - 「残高は負にならない（B1）」だけを検査すると **反例が出ない**。何を性質として書くかが検証の質を決める。
  - 普通にスレッドを走らせてもまず再現しない。Lean のトレースどおりに `Barrier` で実行順を固定して、Python で確実に再現している。
  - 修正版（compare-and-set）は、初期残高・引き出し額がいくつであっても、到達可能なすべての状態で B1 ∧ B2 が成り立つことを **帰納的不変条件** で証明している。

## 実行

前提: [elan](https://github.com/leanprover/elan)（Lean 4.36.0 を自動取得）、[uv](https://docs.astral.sh/uv/)。Mathlib は使っていない（ビルドは数秒）。

```sh
./verify.sh
```

内訳:

```sh
lake build            # Lean: 境界付き探索の結果表示 + すべての証明のチェック
lake exe gencases     # Lean モデルの出力を cases/inventory_cases.json に書き出す
uv run pytest -v      # Python: 再現テスト + 差分テスト
```

`lake build` の出力（抜粋）:

```
Inventory/BoundedCheck.lean: 2400       ← 試した入力数
Inventory/BoundedCheck.lean: 245        ← v1 の反例数
Inventory/BoundedCheck.lean: 0          ← v2 の反例数
Bank/BoundedCheck.lean: { counterexample := none, ... }    ← v1 を B1 だけで検査
Bank/BoundedCheck.lean: { counterexample := some ([...]) } ← v1 を B1∧B2 で検査
'Inventory.v2_correct' depends on axioms: [propext, Quot.sound]   ← sorry なし
'Bank.v2_correct' depends on axioms: [propext, Classical.choice, Quot.sound]
```

エディタ（VS Code + Lean 4 拡張）で `.lean` ファイルを開くと、`#eval` の結果や証明の途中のゴールを行ごとに見られる。

## ファイル構成

```
docs/                     仕様書（自然言語）
python/                   検証対象のコード（v1: バグあり / v2: 修正版）
python/tests/             再現テスト・差分テスト
LeanValTest/<題材>/
  Model.lean              ② コードを Lean に写したもの
  Spec.lean               ① 仕様を Lean の命題にしたもの
  BoundedCheck.lean       ③ 小さな範囲を全探索して反例を探す
  Proof.lean              ⑤ v1 の反例の証明 / v2 の正しさの証明
GenCases.lean             ⑥ 差分テスト用の期待値を生成
cases/                    生成された期待値（JSON）
```

## Lean で証明できること・できないこと

- 証明できるのは「Lean の **モデル** が Lean の **仕様** を満たす」ことまで。
  - モデルが実コードを正しく写しているか → 差分テスト（⑥）で確認しているが、これはテストなので網羅的ではない。
  - 仕様が本当に欲しいものか → 人間が `Spec.lean` を読んで判断するしかない。題材2の B1 だけの仕様のように、仕様が弱いと「正しいことが証明されたバグ入りコード」ができてしまう。
- 題材2のモデルは「Python の 1 行 = 1 ステップ」の粒度で切っている。実際の CPU やメモリモデルはもっと細かく混ざるので、粒度の選び方も前提の一つ。
- C2 は AI がこの「モデル化と形式化」を自動でやり、さらに AWS 規模の分散システムに適用している点が本質的に違う。ここでは、その中身が何をしているかを小さな例で見えるようにしている。
