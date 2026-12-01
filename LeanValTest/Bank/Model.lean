/-!
# 題材2: 口座からの同時引き出し — コードのモデル

`python/bank.py` の `withdraw_v1` / `withdraw_v2` を、**状態遷移系** として書き写したもの。

並行処理のバグは「どの順で命令が混ざるか（interleaving）」で起きるので、
関数をそのまま写すのではなく、スレッドごとの「今どこまで実行したか」（プログラムカウンタ）を
状態に持たせ、1 ステップずつ進める形にする。

Python の 1 行 ≒ Lean の 1 ステップ、という粒度で切っている:

```python
def withdraw_v1(account, amount):
    bal = account.balance            # ステップ A: 読む      (idle → read bal)
    if bal >= amount:                # ステップ B: 判定して書く (read v → done)
        account.balance = bal - amount
        return True
    return False
```

※ ステップ B を「判定」と「書き込み」に分けるとさらに細かい interleaving も扱えるが、
  このバグを見つけるにはこの粒度で十分。粒度の選び方はモデル化の重要な判断ポイント。
-/

namespace Bank

/-- 1 スレッドのプログラムカウンタ。 -/
inductive PC where
  | idle            -- まだ残高を読んでいない
  | read (v : Int)  -- 残高 v を読んでローカル変数に持っている
  | done            -- 終了
deriving DecidableEq, Repr

/-- システム全体の状態（2 スレッド）。`paid` は実際に払い出した総額（ATM から出たお金）。 -/
structure State where
  bal  : Int
  paid : Int
  pc1  : PC
  pc2  : PC
deriving DecidableEq, Repr

/-- 1 スレッドの 1 ステップ。引数は (引き出し額, 共有残高, 払出総額, 自分の pc)。
    進めるなら `some (新残高, 新払出総額, 新 pc)`、終了済みなら `none`。 -/
abbrev Step := Int → Int → Int → PC → Option (Int × Int × PC)

/-- v1（バグあり）: 読んだ値 `v` を信じて書き戻す（read-modify-write が非アトミック）。 -/
def stepV1 : Step := fun amt bal paid pc =>
  match pc with
  | .idle   => some (bal, paid, .read bal)
  | .read v => if amt ≤ v then some (v - amt, paid + amt, .done) else some (bal, paid, .done)
  | .done   => none

/-- v2（修正版）: compare-and-set。読んだ値と今の残高が一致するときだけ書き、違えばやり直す。

```python
def withdraw_v2(account, amount):
    while True:
        bal = account.balance                       # 読む
        if bal < amount:                            # 残高不足なら失敗
            return False
        if account.compare_and_set(bal, bal - amount):  # 一致すれば書く（アトミック）
            return True
        # 一致しなければ（他スレッドが割り込んだ）最初からやり直し
```
-/
def stepV2 : Step := fun amt bal paid pc =>
  match pc with
  | .idle   => some (bal, paid, .read bal)
  | .read v =>
    if v < amt then some (bal, paid, .done)
    else if bal = v then some (v - amt, paid + amt, .done)
    else some (bal, paid, .idle)
  | .done   => none

/-- 初期残高と、2 スレッドそれぞれの引き出し額。 -/
structure Config where
  init : Int
  amt1 : Int
  amt2 : Int
deriving Repr

def initState (c : Config) : State := ⟨c.init, 0, .idle, .idle⟩

/-- 状態 `s` から 1 ステップで行ける状態の一覧（どちらのスレッドを動かすかで分岐）。
    ラベルは反例トレースの表示用。 -/
def next (step : Step) (c : Config) (s : State) : List (String × State) :=
  let t1 := match step c.amt1 s.bal s.paid s.pc1 with
    | some (b, p, pc) => [(s!"T1: {repr s.pc1} → {repr pc}  (bal={b}, paid={p})",
                           { s with bal := b, paid := p, pc1 := pc })]
    | none => []
  let t2 := match step c.amt2 s.bal s.paid s.pc2 with
    | some (b, p, pc) => [(s!"T2: {repr s.pc2} → {repr pc}  (bal={b}, paid={p})",
                           { s with bal := b, paid := p, pc2 := pc })]
    | none => []
  t1 ++ t2

/-- 到達可能な状態（初期状態から `next` を何回か辿って行ける状態）。 -/
inductive Reachable (step : Step) (c : Config) : State → Prop
  | init : Reachable step c (initState c)
  | step {s s' : State} :
      Reachable step c s → s' ∈ (next step c s).map Prod.snd → Reachable step c s'

end Bank
