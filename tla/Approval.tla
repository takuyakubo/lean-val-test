------------------------------ MODULE Approval ------------------------------
(***************************************************************************)
(* 題材3: 経費精算の承認ワークフロー — TLA+ 版                               *)
(*                                                                         *)
(* Lean 版: LeanValTest/Approval/                                           *)
(* Python : python/approval.py                                             *)
(* 要件   : docs/03_approval/3_requirements.md                              *)
(*                                                                         *)
(* イベント駆動（誰かが何かの操作をする）なので PlusCal ではなく素の TLA+ で書く。  *)
(* v1 と v2 の違いは Return と Cancel の 2 か所だけで、定数 Version で切り替える。 *)
(***************************************************************************)
EXTENDS Naturals, FiniteSets

CONSTANTS Version,      \* "v1"（要件 v1.0 から実装）または "v2"（要件 v1.1）
          People,       \* 登場人物の集合（例: {0, 1, 2, 3}）
          Applicant,    \* 申請者
          Accountant,   \* 経理
          Bucho,        \* 部長（要望 W3 の確認にだけ使う）
          Threshold,    \* 高額とみなす金額（万円）
          InitAmount,   \* 申請の初期金額
          EditAmounts   \* 修正で選べる金額の集合

VARIABLES status, amount, approvals, paidOut
vars == <<status, amount, approvals, paidOut>>

\* approvals は「承認者と、承認したときの金額」の組の集合
ApproverIds == {a.who : a \in approvals}
Editable == status \in {"draft", "returned"}
InReview == status \in {"submitted", "partlyApproved"}

Init ==
  /\ status = "draft"
  /\ amount = InitAmount
  /\ approvals = {}
  /\ paidOut = FALSE

Submit(p) ==
  /\ p = Applicant /\ Editable
  /\ status' = "submitted"
  /\ UNCHANGED <<amount, approvals, paidOut>>

Approve(p) ==
  /\ p # Applicant /\ p \notin ApproverIds /\ InReview
  /\ LET aps == approvals \cup {[who |-> p, amt |-> amount]} IN
       /\ approvals' = aps
       /\ status' = IF amount < Threshold \/ Cardinality(aps) >= 2
                    THEN "approved" ELSE "partlyApproved"
  /\ UNCHANGED <<amount, paidOut>>

Return(p) ==
  /\ p # Applicant /\ InReview
  /\ status' = "returned"
  \* v2 (RQ3-2): 差し戻したら承認はリセット
  /\ approvals' = IF Version = "v2" THEN {} ELSE approvals
  /\ UNCHANGED <<amount, paidOut>>

Reject(p) ==
  /\ p # Applicant /\ InReview
  /\ status' = "rejected"
  /\ UNCHANGED <<amount, approvals, paidOut>>

Cancel(p) ==
  /\ p = Applicant
  \* v1: 要件 v1.0「いつでも取り消せる」/ v2 (RQ5): 支払済も不可
  /\ status \notin (IF Version = "v2" THEN {"rejected", "cancelled", "paid"}
                                      ELSE {"rejected", "cancelled"})
  /\ status' = "cancelled"
  /\ UNCHANGED <<amount, approvals, paidOut>>

Edit(p, n) ==
  /\ p = Applicant /\ Editable
  /\ amount' = n
  /\ UNCHANGED <<status, approvals, paidOut>>

Pay(p) ==
  /\ p = Accountant /\ status = "approved"
  /\ status' = "paid"
  /\ paidOut' = TRUE
  /\ UNCHANGED <<amount, approvals>>

Next ==
  \E p \in People :
    \/ Submit(p) \/ Approve(p) \/ Return(p) \/ Reject(p) \/ Cancel(p) \/ Pay(p)
    \/ \E n \in EditAmounts : Edit(p, n)

\* WF: 何か操作できる状態なら、いつかは誰かが操作する（放置され続けない）
Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

\* 対照実験用: 公平性の仮定を外したもの。「誰も何もしないまま止まる」振る舞いを許すので、
\* ReviewEnds は破れる。活性は前提（公平性）なしには成り立たないことを示す。
SpecNoFairness == Init /\ [][Next]_vars

-----------------------------------------------------------------------------
\* 仕様（Lean の LeanValTest/Approval/Spec.lean の P1〜P4 と同じ）

ApprovedLike == status \in {"approved", "paid"}

P1 == Applicant \notin ApproverIds
P2 == ApprovedLike =>
        /\ Cardinality(ApproverIds) = Cardinality(approvals)   \* 承認者の重複なし
        /\ Cardinality(approvals) >= 1
        /\ (amount >= Threshold => Cardinality(approvals) >= 2)
P3 == ApprovedLike => \A a \in approvals : a.amt = amount
P4 == paidOut <=> status = "paid"

\* 活性（Lean 版では扱っていない）: 審査中の申請は、いつか審査中でなくなる。
\* RQ8「5 営業日以内」のうち、時間を除いた部分。実時間を扱うには時計の変数が別に必要。
ReviewEnds == InReview ~> ~InReview

\* 要望 W3「高額なものは自分（部長）も見たい」をそのまま書いたもの。要件 RQ3 には入っていない。
BuchoSeesHighValue == (status = "approved" /\ amount >= Threshold) => Bucho \in ApproverIds
=============================================================================
