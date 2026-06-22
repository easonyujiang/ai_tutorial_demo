import os
import subprocess
from pathlib import Path

from fastapi import APIRouter, HTTPException

from models.workflow import (
    WorkflowStartRequest,
    WorkflowStartResponse,
    WorkflowStopRequest,
    WorkflowStopResponse,
    WorkflowStatusResponse,
    WorkflowInfo,
    WorkflowSession,
)

router = APIRouter(prefix="/api/workflow", tags=["workflow"])

AI_WORKFLOW_BIN = Path.home() / "bin" / "ai-workflow"
AI_WORKFLOW_LOG_DIR = Path.home() / ".ai-workflow" / "logs"
AI_WORKFLOW_PROJECTS_DIR = Path.home() / ".ai-workflow" / "projects"

# 任务类型 allowlist（与 ~/.ai-workflow/config.json 中的 agent_mapping 保持一致）
ALLOWED_TASKS = {"develop", "audit", "refactor", "release", "monitor", "research"}


def _get_allowed_projects() -> set[str]:
    """动态读取 ~/.ai-workflow/projects/ 下的项目目录作为 allowlist"""
    if not AI_WORKFLOW_PROJECTS_DIR.exists():
        return set()
    return {p.name for p in AI_WORKFLOW_PROJECTS_DIR.iterdir() if p.is_dir()}


def _run_ai_workflow(args: list[str], timeout: int = 60) -> tuple[int, str, str]:
    """调用本地 ai-workflow 脚本"""
    cmd = [str(AI_WORKFLOW_BIN)] + args
    result = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    return result.returncode, result.stdout, result.stderr


def _workflow_id_from_line(line: str) -> str | None:
    """从 ai-workflow 输出中解析 Workflow ID"""
    import re
    m = re.search(r"Workflow ID:\s*([a-zA-Z0-9_-]+-[0-9]{8}-[0-9]{6}-[a-z]+)", line)
    return m.group(1) if m else None


@router.post("/start", response_model=WorkflowStartResponse)
async def start_workflow(body: WorkflowStartRequest):
    allowed_projects = _get_allowed_projects()
    if body.project not in allowed_projects:
        raise HTTPException(
            status_code=400,
            detail=f"无效的项目名称: {body.project}，可用项目: {sorted(allowed_projects)}",
        )
    if body.task not in ALLOWED_TASKS:
        raise HTTPException(
            status_code=400,
            detail=f"无效的任务类型: {body.task}，可用类型: {sorted(ALLOWED_TASKS)}",
        )

    args = [
        "--project", body.project,
        "--task", body.task,
        "--duration", f"{body.duration_hours}h",
    ]
    if body.notify_chat_id:
        args.extend(["--notify", body.notify_chat_id])

    rc, stdout, stderr = _run_ai_workflow(args, timeout=60)
    output = (stdout + "\n" + stderr).strip()
    if rc != 0:
        raise HTTPException(status_code=500, detail=output)

    workflow_id = _workflow_id_from_line(output) or "unknown"
    return WorkflowStartResponse(ok=True, workflow_id=workflow_id, output=output)


@router.post("/stop", response_model=WorkflowStopResponse)
async def stop_workflow(body: WorkflowStopRequest):
    rc, stdout, stderr = _run_ai_workflow(["--stop", "--workflow", body.workflow_id], timeout=60)
    output = (stdout + "\n" + stderr).strip()
    return WorkflowStopResponse(ok=(rc == 0), output=output)


@router.get("/status", response_model=WorkflowStatusResponse)
async def get_workflow_status():
    rc, stdout, stderr = _run_ai_workflow(["--status"], timeout=15)
    if rc != 0:
        raise HTTPException(status_code=500, detail=(stdout + "\n" + stderr).strip())

    workflows: list[WorkflowInfo] = []
    lines = stdout.strip().split("\n")
    current: WorkflowInfo | None = None

    for line in lines:
        line = line.strip()
        if not line or line.startswith("运行中的") or line.startswith("─"):
            continue

        # 解析状态行：
        # mediguide-... | 医路通 MediGuide/develop | Claude:🟢 OpenCode:🟢 ...
        if line.startswith("ai-workflow-") or " | " in line:
            parts = line.split(" | ")
            if len(parts) >= 2:
                wid = parts[0].strip()
                project_task = parts[1].strip()
                display_name, task = project_task.rsplit("/", 1) if "/" in project_task else (project_task, "")

                sessions = []
                sessions_part = parts[2] if len(parts) > 2 else ""
                for seg in sessions_part.split():
                    if ":" in seg:
                        name, status = seg.split(":", 1)
                        sessions.append(WorkflowSession(name=name, running=status == "🟢"))

                current = WorkflowInfo(
                    workflow_id=wid,
                    project=wid.split("-")[0],
                    display_name=display_name,
                    task=task,
                    running=any(s.running for s in sessions),
                    sessions=sessions,
                )
                workflows.append(current)

    return WorkflowStatusResponse(workflows=workflows)


@router.get("/logs/{workflow_id}/{component}")
async def get_workflow_logs(workflow_id: str, component: str):
    """获取指定工作流组件的日志内容"""
    project = workflow_id.split("-")[0]
    log_file = AI_WORKFLOW_LOG_DIR / project / workflow_id / f"{component}.log"
    if not log_file.exists():
        raise HTTPException(status_code=404, detail="日志不存在")
    try:
        content = log_file.read_text(encoding="utf-8", errors="replace")
        # 返回最后 500 行，避免过大
        lines = content.splitlines()
        return {"workflow_id": workflow_id, "component": component, "content": "\n".join(lines[-500:])}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/health")
async def workflow_health():
    """工作流系统健康检查"""
    if not AI_WORKFLOW_BIN.exists():
        raise HTTPException(status_code=503, detail="ai-workflow 命令不存在")
    return {"status": "ok", "command": str(AI_WORKFLOW_BIN)}
