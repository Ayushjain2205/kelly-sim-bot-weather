FROM python:3.11-slim

WORKDIR /app

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY bot_v2.py sim_dashboard_repost.html ./
COPY deploy/healthcheck.py deploy/healthcheck.py

CMD ["python3", "bot_v2.py"]
