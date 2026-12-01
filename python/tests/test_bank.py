"""仕様 docs/02_bank_spec.md のテスト。

普通に 2 スレッドで走らせても、このレースはほとんど再現しない（だから「まれなバグ」になる）。
そこで Lean の BFS が出したトレース
    T1 読む(100) → T2 読む(100) → T1 書く → T2 書く
を、Barrier で「両方が読み終わるまで書かせない」ことで強制的に再現する。
"""

import threading

import pytest

from bank import Account, withdraw_v1, withdraw_v2

V1_BUG = pytest.mark.xfail(strict=True, reason="v1 のバグ: lost update")


def run_lean_trace(withdraw):
    """Lean の反例トレースを再現する: 両スレッドが残高を読んでから、順に書く。"""
    account = Account(100)
    both_read = threading.Barrier(2)
    first_reader_done = [False]
    lock = threading.Lock()

    def after_read():
        # 1 回目の読み込みだけ同期する（v2 のやり直し時は止めない）
        with lock:
            if first_reader_done[0]:
                return
        try:
            both_read.wait(timeout=1)
        except threading.BrokenBarrierError:
            pass
        with lock:
            first_reader_done[0] = True

    results = []
    threads = [threading.Thread(target=lambda: results.append(withdraw(account, 80, after_read)))
               for _ in range(2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    return account, results


@pytest.mark.parametrize("withdraw", [pytest.param(withdraw_v1, marks=V1_BUG), withdraw_v2])
def test_b2_money_is_conserved_under_lean_trace(withdraw):
    account, results = run_lean_trace(withdraw)
    # B2: 残高 + 払い出し総額 = 初期残高
    assert account.balance + account.paid == 100
    # 100 から 80 は 1 回しか引き出せない
    assert sorted(results) == [False, True]


@pytest.mark.parametrize("withdraw", [withdraw_v1, withdraw_v2])
def test_b1_balance_never_negative_under_lean_trace(withdraw):
    """B1 だけを見ると v1 も合格してしまう（Lean の BoundedCheck (1) と同じ結論）。"""
    account, _ = run_lean_trace(withdraw)
    assert account.balance >= 0


@pytest.mark.parametrize("withdraw", [withdraw_v1, withdraw_v2])
def test_sequential_is_fine(withdraw):
    account = Account(100)
    assert withdraw(account, 80) is True
    assert withdraw(account, 80) is False
    assert (account.balance, account.paid) == (20, 80)
