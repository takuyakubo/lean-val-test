"""差分テスト: Lean モデルの出力（cases/inventory_cases.json）と Python 実装の出力を突き合わせる。

Lean で証明したのは「モデル」の性質。モデルが Python 実装を忠実に写しているかはここで確認する。
ケースは `lake exe gencases` で再生成できる。
"""

import json
from pathlib import Path

import pytest

from inventory import reserve_all_v1, reserve_all_v2

CASES = json.loads((Path(__file__).resolve().parents[2] / "cases" / "inventory_cases.json").read_text())


@pytest.mark.parametrize("impl,key", [(reserve_all_v1, "v1"), (reserve_all_v2, "v2")])
def test_python_matches_lean_model(impl, key):
    mismatches = []
    for c in CASES:
        got = impl(c["stock"], c["qtys"])
        expected = tuple(c[key])
        if got != expected:
            mismatches.append((c["stock"], c["qtys"], got, expected))
    assert not mismatches, f"{len(mismatches)} 件不一致: {mismatches[:5]}"
    assert len(CASES) == 2400
