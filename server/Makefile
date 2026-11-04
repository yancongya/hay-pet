.PHONY: setup dev test

PYTHON ?= python3
VENV ?= .venv
BIN := $(VENV)/bin

setup:
	$(PYTHON) -m venv $(VENV)
	$(BIN)/python -m pip install --upgrade pip
	$(BIN)/python -m pip install -r requirements.txt

dev:
	$(BIN)/python -m uvicorn src.main:app --reload --host 0.0.0.0 --port 8080

test:
	$(BIN)/python -m pytest tests -q
