FROM python:3.14-slim-trixie

WORKDIR /app

# The installer requires curl (and certificates) to download the release archive
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates

# Download the latest installer
ADD https://astral.sh/uv/install.sh /uv-installer.sh

# Run the installer then remove it
RUN sh /uv-installer.sh && rm /uv-installer.sh

# Ensure the installed binary is on the `PATH`
ENV PATH="/root/.local/bin/:$PATH"

COPY .python-version pyproject.toml uv.lock /app/

RUN uv sync --locked

# Copy application source and models
COPY api /app/api

COPY --chown=1000:1000 linear_regression/model.joblib /app/linear_regression/model.joblib
COPY --chown=1000:1000 linear_regression/preprocessing.joblib /app/linear_regression/preprocessing.joblib

EXPOSE 8000

CMD ["uv", "run", "fastapi", "run", "api/prediction.py", "--host", "0.0.0.0", "--port", "8000"]