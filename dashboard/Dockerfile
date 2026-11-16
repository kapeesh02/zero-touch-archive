FROM python:3.12-slim-bookworm

# pg_dump and psql. Version 15 here matches the postgres:15 containers.
RUN apt-get update \
 && apt-get install -y --no-install-recommends postgresql-client \
 && rm -rf /var/lib/apt/lists/*

RUN pip install --no-cache-dir flask ansible-core

ENV PYTHONUNBUFFERED=1
WORKDIR /app
COPY dashboard/ .
COPY ansible/ ansible/

CMD ["python", "app.py"]
