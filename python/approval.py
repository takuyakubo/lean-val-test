"""題材3: 経費精算の承認ワークフロー

要件: docs/03_approval/3_requirements.md
Lean のモデル: LeanValTest/Approval/Model.lean

登場人物は番号で表す: 0 = 申請者, 1 = 課長, 2 = 部長, 3 = 経理。金額の単位は万円。
許されない操作は WorkflowError を投げ、状態は変えない。
"""

from enum import Enum


class Status(str, Enum):
    DRAFT = "draft"                    # 下書き
    SUBMITTED = "submitted"            # 申請中
    PARTLY_APPROVED = "partlyApproved"  # 一次承認済
    APPROVED = "approved"              # 承認済
    RETURNED = "returned"              # 差戻し
    REJECTED = "rejected"              # 却下
    CANCELLED = "cancelled"            # 取消し
    PAID = "paid"                      # 支払済


class WorkflowError(Exception):
    pass


APPLICANT = 0
ACCOUNTANT = 3
THRESHOLD = 10  # 万円以上は 2 人の承認が必要

EDITABLE = (Status.DRAFT, Status.RETURNED)
IN_REVIEW = (Status.SUBMITTED, Status.PARTLY_APPROVED)


class ExpenseRequestV1:
    """v1: 要件 v1.0 から実装したもの。"""

    def __init__(self, amount: int = 50) -> None:
        self.status = Status.DRAFT
        self.amount = amount
        self.approvals: list[tuple[int, int]] = []  # (承認者, 承認したときの金額)
        self.paid_out = False                         # 振込を実行したか

    @staticmethod
    def _require(cond: bool, msg: str) -> None:
        if not cond:
            raise WorkflowError(msg)

    def approver_ids(self) -> list[int]:
        return [p for p, _ in self.approvals]

    def submit(self, actor: int) -> None:
        self._require(actor == APPLICANT and self.status in EDITABLE, "申請できません")
        self.status = Status.SUBMITTED

    def approve(self, actor: int) -> None:
        self._require(actor != APPLICANT and actor not in self.approver_ids()
                      and self.status in IN_REVIEW, "承認できません")
        self.approvals.append((actor, self.amount))
        if self.amount < THRESHOLD or len(self.approvals) >= 2:
            self.status = Status.APPROVED
        else:
            self.status = Status.PARTLY_APPROVED

    def return_(self, actor: int) -> None:
        self._require(actor != APPLICANT and self.status in IN_REVIEW, "差し戻せません")
        self.status = Status.RETURNED

    def reject(self, actor: int) -> None:
        self._require(actor != APPLICANT and self.status in IN_REVIEW, "却下できません")
        self.status = Status.REJECTED

    def cancel(self, actor: int) -> None:
        # 要件 v1.0「申請者はいつでも申請を取り消せる」
        self._require(actor == APPLICANT
                      and self.status not in (Status.REJECTED, Status.CANCELLED), "取り消せません")
        self.status = Status.CANCELLED

    def edit(self, actor: int, amount: int) -> None:
        self._require(actor == APPLICANT and self.status in EDITABLE, "修正できません")
        self.amount = amount

    def pay(self, actor: int) -> None:
        self._require(actor == ACCOUNTANT and self.status == Status.APPROVED, "支払えません")
        self.paid_out = True
        self.status = Status.PAID


class ExpenseRequestV2(ExpenseRequestV1):
    """v2: 要件 v1.1 から実装したもの。v1 との違いは return_ と cancel だけ。"""

    def return_(self, actor: int) -> None:
        super().return_(actor)
        self.approvals.clear()  # RQ3-2: 差し戻したら承認はリセット

    def cancel(self, actor: int) -> None:
        # RQ5: 支払済・却下・取消し済は取り消せない
        self._require(actor == APPLICANT and self.status not in
                      (Status.REJECTED, Status.CANCELLED, Status.PAID), "取り消せません")
        self.status = Status.CANCELLED
