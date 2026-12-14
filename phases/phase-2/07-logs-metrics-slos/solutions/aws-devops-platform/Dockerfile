# Dockerfile: orders-api as a container image.
# Base image: the official Python image, exact version, "slim" variant (Debian with only what Python needs).
FROM python:3.12.16-slim

# Don't write .pyc files into the image; print logs immediately instead of buffering them.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# An ordinary user to run the app as (created early: this layer almost never changes).
RUN useradd --create-home --uid 10001 appuser

WORKDIR /code

# Dependencies first: this layer is rebuilt only when app/requirements.txt changes.
COPY app/requirements.txt app/requirements.txt
RUN pip install --no-cache-dir -r app/requirements.txt

# Then the code, which changes far more often.
COPY app ./app

# From here on, and when the container runs, act as that user, not root.
USER appuser

# The version this image reports at /version: CI passes the commit with --build-arg; a local build says "local".
ARG APP_VERSION=local
ENV APP_VERSION=${APP_VERSION}

EXPOSE 8000
# 0.0.0.0: listen on every interface of the container, so traffic from outside it can arrive.
# --no-access-log (2.7): the app writes its own JSON line per request; uvicorn's plain-text one would duplicate it.
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--no-access-log"]
