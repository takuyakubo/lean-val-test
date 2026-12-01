"""題材1: 在庫の一括引当（仕様: docs/01_inventory_spec.md）

Lean のモデル: LeanValTest/Inventory/Model.lean
"""


def reserve_all_v1(stock: int, qtys: list[int]) -> tuple[bool, int]:
    """v1（バグあり）。各注文を「単独で」在庫と比べている。"""
    for q in qtys:
        if q <= 0 or q > stock:
            return (False, stock)
    return (True, stock - sum(qtys))


def reserve_all_v2(stock: int, qtys: list[int]) -> tuple[bool, int]:
    """v2（修正版）。数量の妥当性を確認したうえで「合計」を在庫と比べる。"""
    for q in qtys:
        if q <= 0:
            return (False, stock)
    if sum(qtys) <= stock:
        return (True, stock - sum(qtys))
    return (False, stock)
