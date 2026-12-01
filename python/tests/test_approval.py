"""題材3のテスト。Lean の BFS が出した 2 つのトレースを、実コードで再現する。

仕様の検査 `assert_safe` は LeanValTest/Approval/Spec.lean の P1〜P4 をそのまま Python にしたもの。
"""

import pytest

from approval import (APPLICANT, THRESHOLD, ExpenseRequestV1, ExpenseRequestV2,
                      Status, WorkflowError)

APPLICANT_, KACHO, BUCHO, KEIRI = 0, 1, 2, 3
V1_BUG = pytest.mark.xfail(strict=True, reason="v1 は要件 v1.0 の穴をそのまま実装している")


def assert_safe(req):
    approved_like = req.status in (Status.APPROVED, Status.PAID)
    ids = req.approver_ids()
    # P1 (RQ2): 申請者本人は承認者に含まれない
    assert APPLICANT not in ids
    if approved_like:
        # P2 (RQ3): 承認者は重複せず、高額なら 2 人以上
        assert len(set(ids)) == len(ids) and len(ids) >= 1
        if req.amount >= THRESHOLD:
            assert len(ids) >= 2
        # P3 (RQ3-2): どの承認も今の金額に対するもの
        assert all(seen == req.amount for _, seen in req.approvals), req.approvals
    # P4 (RQ5): 振込済 ⇔ 支払済
    assert req.paid_out == (req.status == Status.PAID)


def run(req, trace):
    """トレースを実行する。許されない操作（WorkflowError）は飛ばす。"""
    for actor, op, *args in trace:
        try:
            getattr(req, op)(actor, *args)
        except WorkflowError:
            pass
    return req


# Lean の BoundedCheck が出した P3 の反例トレース
TRACE_P3 = [(APPLICANT_, "submit"), (KACHO, "approve"), (KACHO, "return_"),
            (APPLICANT_, "edit", 80), (APPLICANT_, "submit"), (BUCHO, "approve")]
# Lean の BoundedCheck が出した P4 の反例トレース
TRACE_P4 = [(APPLICANT_, "submit"), (KACHO, "approve"), (BUCHO, "approve"),
            (KEIRI, "pay"), (APPLICANT_, "cancel")]


@pytest.mark.parametrize("cls", [pytest.param(ExpenseRequestV1, marks=V1_BUG), ExpenseRequestV2])
def test_p3_trace(cls):
    req = run(cls(50), TRACE_P3)
    assert_safe(req)


@pytest.mark.parametrize("cls", [pytest.param(ExpenseRequestV1, marks=V1_BUG), ExpenseRequestV2])
def test_p4_trace(cls):
    req = run(cls(50), TRACE_P4)
    assert_safe(req)


def test_v1_p3_trace_details():
    """v1 で何が起きているかを具体的に見る: 80 万円の申請が、部長 1 人の 80 万円承認で通っている。"""
    req = run(ExpenseRequestV1(50), TRACE_P3)
    assert req.status == Status.APPROVED
    assert req.approvals == [(KACHO, 50), (BUCHO, 80)]


def test_v2_p3_trace_needs_second_approval():
    """v2 では差戻しで承認がリセットされるので、部長の承認だけでは一次承認済にとどまる。"""
    req = run(ExpenseRequestV2(50), TRACE_P3)
    assert req.status == Status.PARTLY_APPROVED
    req.approve(KACHO)
    assert req.status == Status.APPROVED
    assert_safe(req)


@pytest.mark.parametrize("cls", [ExpenseRequestV1, ExpenseRequestV2])
def test_applicant_cannot_approve_own(cls):
    req = cls(5)
    req.submit(APPLICANT_)
    with pytest.raises(WorkflowError):
        req.approve(APPLICANT_)


@pytest.mark.parametrize("cls", [ExpenseRequestV1, ExpenseRequestV2])
def test_small_amount_needs_one_approval(cls):
    req = run(cls(5), [(APPLICANT_, "submit"), (KACHO, "approve")])
    assert req.status == Status.APPROVED
