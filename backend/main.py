import asyncio as _asyncio
import time
from contextlib import asynccontextmanager
from pathlib import Path

from dotenv import load_dotenv
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles


class CORSStaticFiles(StaticFiles):
    """带 CORS 头的静态文件服务，解决 Flutter Web CanvasKit 加载跨域图片问题。"""

    async def get_response(self, path: str, scope):
        response = await super().get_response(path, scope)
        response.headers["Access-Control-Allow-Origin"] = "*"
        return response
from starlette.datastructures import UploadFile
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.util import get_remote_address
from slowapi.errors import RateLimitExceeded

from infrastructure.logger import setup_logging, get_logger
from infrastructure.log_capture import get_log_capture
from infrastructure.session_manager import SessionManager
from config import settings
from routers import tutorial_router, chat_router, monitor_router, skill_router, video_router, agent_router, workflow_router

load_dotenv()

logger = get_logger(__name__)
VIDEO_STORE_DIR = Path(__file__).resolve().parent / "demo_videos"

limiter = Limiter(key_func=get_remote_address, default_limits=[settings.rate_limit])


@asynccontextmanager
async def lifespan(app: FastAPI):
    setup_logging()
    get_log_capture()
    VIDEO_STORE_DIR.mkdir(parents=True, exist_ok=True)
    logger.info("=" * 50)
    logger.info("AI Tutorial Backend v2.0.0 starting...")
    app.state.session_manager = SessionManager()
    app.state.ocr_service = None
    logger.info("SessionManager initialized")
    logger.info("Monitor available at http://localhost:8000/monitor")

    # 后台预加载 EasyOCR（首次模型下载 ~100MB，避免首次截图超时）
    _asyncio.create_task(_preload_ocr())

    yield
    logger.info("AI Tutorial Backend shutting down")


app = FastAPI(
    title="AI Tutorial Backend",
    version="2.0.0",
    lifespan=lifespan,
    max_request_body_size=500 * 1024 * 1024,
)

app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.middleware("http")
async def log_requests(request: Request, call_next):
    start = time.perf_counter()
    response = await call_next(request)
    duration_ms = (time.perf_counter() - start) * 1000
    if duration_ms > 500 or response.status_code >= 400:
        logger.info(
            "%s %s → %s (%.1fms)",
            request.method,
            request.url.path,
            response.status_code,
            duration_ms,
        )
    return response


app.include_router(agent_router.router)
app.include_router(workflow_router.router)
app.include_router(tutorial_router.router)
app.include_router(chat_router.router)
app.include_router(monitor_router.router)
app.include_router(skill_router.router)
app.include_router(video_router.router)
app.mount("/videos", CORSStaticFiles(directory=str(VIDEO_STORE_DIR)), name="videos")

static_dir = Path(__file__).resolve().parent / "static"

if static_dir.exists():
    app.mount("/assets", CORSStaticFiles(directory=str(static_dir / "assets")), name="assets")
    app.mount("/canvaskit", CORSStaticFiles(directory=str(static_dir / "canvaskit")), name="canvaskit")
    app.mount("/icons", CORSStaticFiles(directory=str(static_dir / "icons")), name="icons")

    @app.get("/")
    async def root():
        from fastapi.responses import FileResponse
        return FileResponse(str(static_dir / "index.html"))

    @app.get("/{filename:path}")
    async def serve_frontend(filename: str):
        from fastapi.responses import FileResponse
        file_path = static_dir / filename
        if file_path.exists() and file_path.is_file():
            return FileResponse(str(file_path))
        return FileResponse(str(static_dir / "index.html"))
else:
    @app.get("/")
    async def root():
        return {
            "service": "AI Tutorial Backend",
            "version": "2.0.0",
            "status": "running",
        }


async def _preload_ocr():
    """后台预加载 EasyOCR 模型（首次模型下载 ~100MB，避免首次截图超时）"""
    try:
        logger.info("Preloading EasyOCR (background)...")
        from services.ocr_service import _get_reader
        import asyncio as _async
        await _async.to_thread(_get_reader)
        logger.info("EasyOCR preload done")
    except Exception as e:
        logger.warning("EasyOCR preload failed (will retry on first request): %s", e)
