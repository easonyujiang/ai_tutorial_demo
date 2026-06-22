from pydantic import BaseModel, Field


class WorkflowStartRequest(BaseModel):
    project: str = Field(..., description="项目标识名，如 mediguide / talentmatch")
    task: str = Field(default="develop", description="任务类型: develop/audit/refactor/release/monitor/research")
    duration_hours: float = Field(default=4.0, ge=0.01, le=24, description="工作流运行时长（小时）")
    notify_chat_id: str | None = Field(default=None, description="飞书 chat_id，覆盖默认值")


class WorkflowStopRequest(BaseModel):
    workflow_id: str = Field(..., description="完整 workflow_id 或项目名")


class WorkflowSession(BaseModel):
    name: str
    running: bool


class WorkflowInfo(BaseModel):
    workflow_id: str
    project: str
    display_name: str
    task: str
    running: bool
    sessions: list[WorkflowSession]


class WorkflowStatusResponse(BaseModel):
    workflows: list[WorkflowInfo]


class WorkflowStartResponse(BaseModel):
    ok: bool
    workflow_id: str
    output: str


class WorkflowStopResponse(BaseModel):
    ok: bool
    output: str


class WorkflowLogsResponse(BaseModel):
    workflow_id: str
    component: str
    content: str
