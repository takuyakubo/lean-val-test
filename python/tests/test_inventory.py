"""仕様 docs/01_inventory_spec.md をそのままテストにしたもの。

v1 は Lean が見つけた反例（在庫 5 に [3, 3]）で落ちる。xfail(strict=True) で
「v1 にはこのバグが存在する」ことを固定している。
"""

import pytest

from inventory import reserve_all_v1, reserve_all_v2

V1_BUG = pytest.mark.xfail(strict=True, reason="v1 のバグ: 各注文を単独で在庫と比べている")


@pytest.mark.parametrize("impl", [pytest.param(reserve_all_v1, marks=V1_BUG), reserve_all_v2])
def test_lean_counterexample_does_not_go_negative(impl):
    """Lean の BoundedCheck が見つけた反例。R3/R4: 合計 6 > 在庫 5 なので失敗・在庫不変であるべき。"""
    assert impl(5, [3, 3]) == (False, 5)


@pytest.mark.parametrize("impl", [reserve_all_v1, reserve_all_v2])
def test_r2_success(impl):
    assert impl(10, [3, 4]) == (True, 3)


@pytest.mark.parametrize("impl", [reserve_all_v1, reserve_all_v2])
def test_r1_nonpositive_qty_rejected(impl):
    assert impl(10, [3, 0]) == (False, 10)


@pytest.mark.parametrize("impl", [reserve_all_v1, reserve_all_v2])
def test_empty_order_is_success(impl):
    """仕様 v1.1 で追加した要件（Lean で形式化する際に見つかった穴）。"""
    assert impl(10, []) == (True, 10)
