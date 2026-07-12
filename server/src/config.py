from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env")
    APP_ENV: str = "development"
    DATABASE_URL: str = "sqlite:///./haypet.db"
    DATA_DIR: str = "./data"
    WEB_STATIC_DIR: str = "./static"
    JWT_SECRET: str = "change-this-to-a-random-secret-key-at-least-32-chars"
    JWT_ALGORITHM: str = "HS256"
    JWT_EXPIRE_MINUTES: int = 60 * 24 * 7  # 7 days
    CORS_ORIGINS: list[str] = ["http://localhost:5180", "http://localhost:5173"]
    REGISTRATION_ENABLED: bool = True

settings = Settings()
