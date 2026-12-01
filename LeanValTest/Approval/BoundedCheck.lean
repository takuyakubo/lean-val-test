import LeanValTest.Approval.Model
import LeanValTest.Approval.Spec

/-!
# 題材3: 境界付きモデル検査（幅優先探索）

人は 4 人（申請者・課長・部長・経理）、金額の修正は 5 万か 80 万、という有限の範囲で
すべての操作の組み合わせを幅優先で探索し、P1〜P4 それぞれについて最短の反例を探す。
-/

namespace Approval

def actorName : Nat → String
  | 0 => "申請者" | 1 => "課長" | 2 => "部長" | 3 => "経理" | n => s!"人{n}"

def actors : List Nat := [0, 1, 2, 3]
def ops : List Op := [.submit, .approve, .ret, .reject, .cancel, .edit 80, .edit 5, .pay]

def next (step : Step) (r : Req) : List (String × Req) :=
  actors.flatMap fun a => ops.filterMap fun op =>
    (step r a op).map fun r' => (s!"{actorName a}: {repr op}", r')

structure Result where
  counterexample : Option (List String × Req)
  explored : Nat
deriving Repr

def bfs (step : Step) (bad : Req → Bool) (depth : Nat) : Result :=
  if bad initReq then ⟨some ([], initReq), 1⟩ else go depth [(initReq, [])] [initReq]
where
  go : Nat → List (Req × List String) → List Req → Result
    | 0, _, visited => ⟨none, visited.length⟩
    | fuel + 1, frontier, visited =>
      let (newFrontier, visited) := frontier.foldl (init := ([], visited))
        fun (acc, vis) (s, trace) =>
          (next step s).foldl (init := (acc, vis)) fun (acc, vis) (l, s') =>
            if vis.contains s' then (acc, vis) else (acc ++ [(s', trace ++ [l])], vis ++ [s'])
      match newFrontier.find? (fun (s, _) => bad s) with
      | some (s, trace) => ⟨some (trace, s), visited.length⟩
      | none => if newFrontier.isEmpty then ⟨none, visited.length⟩ else go fuel newFrontier visited

-- v1: P1, P2 は反例なし
#eval bfs stepV1 (fun r => !decide (P1 r)) 12
#eval bfs stepV1 (fun r => !decide (P2 r)) 12
-- v1: P3 の反例。課長が 50 万で一次承認 → 課長が差戻し → 80 万に増額して再申請 → 部長の承認だけで承認済
#eval bfs stepV1 (fun r => !decide (P3 r)) 12
-- v1: P4 の反例。支払済のあと申請者が取り消すと、振込済なのに状態は「取消し」
#eval bfs stepV1 (fun r => !decide (P4 r)) 12
-- v2: どれも反例なし（探索した状態数も表示）
#eval bfs stepV2 (fun r => !decide (Safe r)) 12

/-! ### 仕様は満たすが、要望は満たさない状態

部長の要望（W3）は「高額なものは **自分も** 見たい」だった。
要件 RQ3 ではこれを「異なる 2 人の承認」と書き換えたので、部長が関わらない承認も仕様上は正しい。
Lean は「書いた仕様」しか検査しないので、この食い違いは P1〜P4 の検査では出てこない。
要望に戻って「部長が承認者に含まれない高額承認」を明示的に探すと、すぐ見つかる。 -/
#eval bfs stepV2 (fun r => r.status == .approved && threshold ≤ r.amount && !(approverIds r).contains 2) 12

end Approval
