import LeanValTest.Bank.Model

/-!
# 題材2: 境界付きモデル検査（幅優先探索）

初期状態から `next` を幅優先で辿り、仕様違反の状態に到達したら、そこまでの手順（トレース）を返す。
AWS の Marc Brooker 氏が「一種の幅優先探索」と説明していたのがこの段階に相当する。

幅優先なので、見つかる反例は **最短手順** のものになる（＝人間が読みやすい）。
-/

namespace Bank

/-- 探索結果 -/
structure Result where
  counterexample : Option (List String × State)
  explored : Nat
deriving Repr

/-- 深さ `depth` までの幅優先探索。`bad s = true` の状態を探す。 -/
def bfs (step : Step) (c : Config) (bad : State → Bool) (depth : Nat) : Result :=
  let s0 := initState c
  if bad s0 then ⟨some ([], s0), 1⟩ else go depth [(s0, [])] [s0]
where
  go : Nat → List (State × List String) → List State → Result
    | 0, _, visited => ⟨none, visited.length⟩
    | fuel + 1, frontier, visited =>
      -- frontier の各状態から 1 ステップ進める
      let (newFrontier, visited) := frontier.foldl (init := ([], visited))
        fun (acc, vis) (s, trace) =>
          (next step c s).foldl (init := (acc, vis)) fun (acc, vis) (l, s') =>
            if vis.contains s' then (acc, vis) else (acc ++ [(s', trace ++ [l])], vis ++ [s'])
      match newFrontier.find? (fun (s, _) => bad s) with
      | some (s, trace) => ⟨some (trace, s), visited.length⟩
      | none => if newFrontier.isEmpty then ⟨none, visited.length⟩ else go fuel newFrontier visited

/-- 仕様違反の判定（Bool 版） -/
def violatesB1 (_c : Config) (s : State) : Bool := s.bal < 0
def violatesB1B2 (c : Config) (s : State) : Bool := s.bal < 0 || s.bal + s.paid != c.init

/-- 例: 残高 100 の口座から、2 つのスレッドが同時に 80 ずつ引き出す。 -/
def cfg : Config := ⟨100, 80, 80⟩

-- (1) v1 を B1（残高は負にならない）だけで検査 → 反例なし。このバグは B1 では見えない
#eval bfs stepV1 cfg (violatesB1 cfg) 10
-- (2) v1 を B1 ∧ B2 で検査 → 反例あり。両スレッドが残高 100 を読んでから書く（lost update）
#eval bfs stepV1 cfg (violatesB1B2 cfg) 10
-- (3) v2 を B1 ∧ B2 で検査 → 反例なし（探索済み状態数も見ておく）
#eval bfs stepV2 cfg (violatesB1B2 cfg) 20

/-- いろいろな設定（残高 0..6, 引き出し額 0..4）でまとめて検査する。 -/
def configs : List Config := Id.run do
  let mut cs := []
  for i in List.range 7 do
    for a in List.range 5 do
      for b in List.range 5 do
        cs := cs ++ [⟨i, a, b⟩]
  return cs

-- v1: 反例が見つかる設定の数 / v2: 0
#eval (configs.filter fun c => (bfs stepV1 c (violatesB1B2 c) 20).counterexample.isSome).length
#eval (configs.filter fun c => (bfs stepV2 c (violatesB1B2 c) 20).counterexample.isSome).length

end Bank
