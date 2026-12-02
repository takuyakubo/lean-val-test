----------------------------- MODULE Inventory -----------------------------
(***************************************************************************)
(* 題材1: 在庫の一括引当 — TLA+ 版                                           *)
(*                                                                         *)
(* Lean 版: LeanValTest/Inventory/                                          *)
(* Python : python/inventory.py                                            *)
(*                                                                         *)
(* 状態遷移のない純粋な関数なので、TLA+ の本来の使い方ではない。                  *)
(* 「入力を初期状態として非決定的に選び、何もしない」仕様にして、                  *)
(* 全入力を初期状態として列挙させる。範囲は Lean の BoundedCheck と同じ。         *)
(* TLC で確かめられるのはこの有限の範囲だけで、Lean のような「全入力」の証明はない。 *)
(***************************************************************************)
EXTENDS Integers, Sequences

CONSTANTS Version, MaxStock, MaxLen

QtyValues == -1..5

\* 長さ MaxLen 以下の、QtyValues の要素からなる列すべて
SeqsUpTo(S, n) == UNION {[1..k -> S] : k \in 0..n}

Sum(s) == LET F[i \in 0..Len(s)] == IF i = 0 THEN 0 ELSE F[i - 1] + s[i]
          IN F[Len(s)]

AnyIdx(s, P(_)) == \E i \in 1..Len(s) : P(s[i])

ReserveAllV1(stock, qs) ==
  IF AnyIdx(qs, LAMBDA q : q <= 0 \/ q > stock) THEN <<FALSE, stock>>
  ELSE <<TRUE, stock - Sum(qs)>>

ReserveAllV2(stock, qs) ==
  IF AnyIdx(qs, LAMBDA q : q <= 0) THEN <<FALSE, stock>>
  ELSE IF Sum(qs) <= stock THEN <<TRUE, stock - Sum(qs)>>
  ELSE <<FALSE, stock>>

ReserveAll(stock, qs) ==
  IF Version = "v1" THEN ReserveAllV1(stock, qs) ELSE ReserveAllV2(stock, qs)

VARIABLES stock, qtys

Init == stock \in 0..MaxStock /\ qtys \in SeqsUpTo(QtyValues, MaxLen)
Next == UNCHANGED <<stock, qtys>>
Spec == Init /\ [][Next]_<<stock, qtys>>

-----------------------------------------------------------------------------
\* 仕様（docs/01_inventory_spec.md の R2〜R4）

Acceptable == (\A i \in 1..Len(qtys) : qtys[i] > 0) /\ Sum(qtys) <= stock

R2R3 == LET r == ReserveAll(stock, qtys) IN
          IF Acceptable THEN r = <<TRUE, stock - Sum(qtys)>> ELSE r = <<FALSE, stock>>

R4 == ReserveAll(stock, qtys)[2] >= 0
=============================================================================
