from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from .config import settings
from .database import engine, Base
from .api import auth, pets, weights, expenses, events, photos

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


@app.get("/")
def root():
    return {"message": "Hay!Pet API", "version": "1.0.0"}


@app.get("/health")
def health():
    return {"status": "ok"}
