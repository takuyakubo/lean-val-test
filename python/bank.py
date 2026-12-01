"""題材2: 口座からの同時引き出し（仕様: docs/02_bank_spec.md）

Lean のモデル: LeanValTest/Bank/Model.lean

`_after_read` は「残高を読んだ直後」に呼ばれるフック。本番では使わない。
テストから Lean が見つけた interleaving（実行順序）を再現するために使う。
"""

import threading
from typing import Callable, Optional


class Account:
    def __init__(self, balance: int) -> None:
        self.balance = balance
        self.paid = 0  # 払い出し総額（ATM から出たお金）。検証用。
        self._lock = threading.Lock()

    def compare_and_set(self, expected: int, new: int) -> bool:
        """残高が expected のときだけ new に書き換える（アトミック）。"""
        with self._lock:
            if self.balance != expected:
                return False
            self.balance = new
            return True


def withdraw_v1(account: Account, amount: int,
                _after_read: Optional[Callable[[], None]] = None) -> bool:
    """v1（バグあり）: read → check → write が非アトミック。"""
    bal = account.balance                      # ステップ A: 読む
    if _after_read:
        _after_read()
    if bal >= amount:                          # ステップ B: 判定して書く
        account.balance = bal - amount
        account.paid += amount
        return True
    return False


def withdraw_v2(account: Account, amount: int,
                _after_read: Optional[Callable[[], None]] = None) -> bool:
    """v2（修正版）: compare-and-set で、読んだ値が変わっていたらやり直す。"""
    while True:
        bal = account.balance                  # 読む
        if _after_read:
            _after_read()
        if bal < amount:                       # 残高不足なら失敗
            return False
        if account.compare_and_set(bal, bal - amount):  # 一致すれば書く
            with account._lock:
                account.paid += amount
            return True
        # 他スレッドに割り込まれていた → 最初からやり直し
