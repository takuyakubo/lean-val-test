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


# --- 題材3: 承認ワークフロー -------------------------------------------------

from approval import ExpenseRequestV1, ExpenseRequestV2, WorkflowError  # noqa: E402

APPROVAL_SEQS = json.loads(
    (Path(__file__).resolve().parents[2] / "cases" / "approval_cases.json").read_text())


def _snapshot(req, ok):
    return {"ok": ok, "status": req.status.value, "amount": req.amount,
            "approvals": sorted([list(a) for a in req.approvals]), "paid_out": req.paid_out}


@pytest.mark.parametrize("cls,key", [(ExpenseRequestV1, "v1"), (ExpenseRequestV2, "v2")])
def test_approval_python_matches_lean_model(cls, key):
    mismatches = []
    for i, seq in enumerate(APPROVAL_SEQS):
        req = cls(50)
        for j, step in enumerate(seq):
            name, *args = step["op"]
            try:
                getattr(req, name)(step["actor"], *args)
                ok = True
            except WorkflowError:
                ok = False
            got = _snapshot(req, ok)
            if got != step[key]:
                mismatches.append((i, j, step["actor"], step["op"], got, step[key]))
                break
    assert not mismatches, f"{len(mismatches)} 件不一致: {mismatches[:3]}"


def test_approval_cases_cover_interesting_states():
    """ランダム列が意味のある状態まで届いているか（届いていなければ差分テストは空振り）。"""
    seen = {step[k]["status"] for seq in APPROVAL_SEQS for step in seq for k in ("v1", "v2")}
    assert {"partlyApproved", "approved", "paid", "returned", "cancelled"} <= seen, seen
