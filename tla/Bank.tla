-------------------------------- MODULE Bank --------------------------------
(***************************************************************************)
(* 題材2: 口座からの同時引き出し — TLA+ (PlusCal) 版                         *)
(*                                                                         *)
(* Lean 版: LeanValTest/Bank/                                               *)
(* Python : python/bank.py                                                 *)
(*                                                                         *)
(* PlusCal では「ラベル」の単位でスレッドが切り替わる。                         *)
(* つまり、どこで割り込まれうるか（原子性の粒度）がラベルとして明示される。        *)
(* Lean 版では状態遷移の切り方を自分で決めていた部分にあたる。                   *)
(***************************************************************************)
EXTENDS Integers, TLC

CONSTANTS Version,   \* "v1"（バグあり）または "v2"（compare-and-set）
          InitBal,   \* 初期残高
          Amount     \* 各スレッドの引き出し額

(* --algorithm Bank
variables bal = InitBal, paid = 0;

fair process Worker \in {1, 2}
variables v = 0;
begin
Read:
  v := bal;                      \* ステップ A: 残高を読む
Act:                             \* ステップ B: 判定して書く（ここまでが 1 つの原子的な塊）
  if Version = "v1" then
    if Amount <= v then
      bal := v - Amount;
      paid := paid + Amount;
    end if;
  else
    if v < Amount then
      skip;                      \* 残高不足で失敗
    elsif bal = v then           \* compare-and-set 成功
      bal := v - Amount;
      paid := paid + Amount;
    else
      goto Read;                 \* 他スレッドに割り込まれていた → やり直し
    end if;
  end if;
end process;
end algorithm; *)

\* BEGIN TRANSLATION
VARIABLES bal, paid, pc, v

vars == << bal, paid, pc, v >>

ProcSet == ({1, 2})

Init == (* Global variables *)
        /\ bal = InitBal
        /\ paid = 0
        (* Process Worker *)
        /\ v = [self \in {1, 2} |-> 0]
        /\ pc = [self \in ProcSet |-> "Read"]

Read(self) == /\ pc[self] = "Read"
              /\ v' = [v EXCEPT ![self] = bal]
              /\ pc' = [pc EXCEPT ![self] = "Act"]
              /\ UNCHANGED << bal, paid >>

Act(self) == /\ pc[self] = "Act"
             /\ IF Version = "v1"
                   THEN /\ IF Amount <= v[self]
                              THEN /\ bal' = v[self] - Amount
                                   /\ paid' = paid + Amount
                              ELSE /\ TRUE
                                   /\ UNCHANGED << bal, paid >>
                        /\ pc' = [pc EXCEPT ![self] = "Done"]
                   ELSE /\ IF v[self] < Amount
                              THEN /\ TRUE
                                   /\ pc' = [pc EXCEPT ![self] = "Done"]
                                   /\ UNCHANGED << bal, paid >>
                              ELSE /\ IF bal = v[self]
                                         THEN /\ bal' = v[self] - Amount
                                              /\ paid' = paid + Amount
                                              /\ pc' = [pc EXCEPT ![self] = "Done"]
                                         ELSE /\ pc' = [pc EXCEPT ![self] = "Read"]
                                              /\ UNCHANGED << bal, paid >>
             /\ v' = v

Worker(self) == Read(self) \/ Act(self)

(* Allow infinite stuttering to prevent deadlock on termination. *)
Terminating == /\ \A self \in ProcSet: pc[self] = "Done"
               /\ UNCHANGED vars

Next == (\E self \in {1, 2}: Worker(self))
           \/ Terminating

Spec == /\ Init /\ [][Next]_vars
        /\ \A self \in {1, 2} : WF_vars(Worker(self))

Termination == <>(\A self \in ProcSet: pc[self] = "Done")

\* END TRANSLATION

\* B1: 残高は負にならない
B1 == bal >= 0
\* B2: 残高 + 払い出し総額 = 初期残高
B2 == bal + paid = InitBal

\* Termination（全スレッドがいつか終わる）は PlusCal の変換器が自動で定義する。
\* v2 は compare-and-set に失敗するとやり直すので、無限にやり直し続けないかは自明ではない。
=============================================================================
