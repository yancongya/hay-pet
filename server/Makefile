.PHONY: dev setup migrate test

dev:
	python server.py

setup:
	pip install -r requirements.txt

migrate:
	alembic upgrade head

test:
	pytest tests/ -v
