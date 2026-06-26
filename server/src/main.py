from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from .config import settings
from .database import engine, Base
from .api import (
    auth,
    pets,
    weights,
    expenses,
    events,
    photos,
    ai,
    pats,
    mcp_calls,
    devices,
)
from .mcp.server import app as mcp_app

# Create tables
Base.metadata.create_all(bind=engine)

app = FastAPI(title="Hay!Pet API", version="1.0.0")

# CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Routes
app.include_router(auth.router)
app.include_router(pets.router)
app.include_router(weights.router)
app.include_router(expenses.router)
app.include_router(events.router)
app.include_router(photos.router)
app.include_router(ai.router)
app.include_router(pats.router)
app.include_router(mcp_calls.router)
app.include_router(devices.router)


@app.get("/")
def root():
    return {"message": "Hay!Pet API", "version": "1.0.0"}


@app.get("/health")
def health():
    return {"status": "ok"}


# Mount MCP server
app.mount("/api/v1/mcp", mcp_app)
