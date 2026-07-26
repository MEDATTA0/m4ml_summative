# AutoKube (Kubernetes Scaling Event Prediction)

## Mission
My mission is to help startups build secure, reliable, and scalable systems using modern technologies.

One recurring challenge is that Kubernetes' native self-healing is deterministic and metrics-only, unable to reason about application-level failures requiring log analysis.

This notebook explores a lightweight ML model that runs inside the cluster, predicting scaling events from pod metrics without exposing data externally. The dataset is synthetic Kubernetes performance metrics capturing pod resource usage, node conditions, and event types.

# Kubernetes Scaling Event Predictor

ML assignment predicting whether a Kubernetes pod triggers a scaling event (`scaling_event`) from cluster/pod metrics (CPU/memory allocation efficiency, disk I/O, network latency, node temperature/usage, pod lifetime, namespace, event type/message). Served via a FastAPI backend with a Flutter web frontend.

**Video Link**: https://youtu.be/LAqDj5amfok

**Public API**: https://m4ml-summative.onrender.com/docs

## Layout

- **`linear_regression/`** — training notebook and model artifacts.
  - `assignment.ipynb` — EDA, feature engineering, and `GridSearchCV`-tuned `RandomForestClassifier`.
  - `model.joblib` — the model actually served by the API; overwritten in place whenever `/upload-data` or `/stream-data` triggers a retrain.
  - `preprocessing.joblib` — fitted `StandardScaler`, fixed one-hot category lists, and the exact feature column order the model expects.
  - `random_forest.joblib` — the original artifact produced by the notebook, left untouched by retraining.
- **`api/prediction.py`** — FastAPI app:
  - `POST /predict` — single prediction.
  - `POST /upload-data` — bulk CSV upload of labeled rows; appends to `linear_regression/incoming_data.csv` and warm-start retrains the model in the background.
  - `POST /stream-data` — single labeled record; buffered in memory and auto-retrains once enough records accumulate.
  - `GET /retrain/status` — poll retraining progress/result.
- **`docker/`** — `Dockerfile` + `compose.yaml` to containerize the API. The compose file bind-mounts `linear_regression/` so a retrained model and `incoming_data.csv` survive container restarts.
- **`flutter_app/`** — Flutter web client with a prediction form; see `flutter_app/README.md`.

## Running the API locally

```
uv sync
uv run fastapi dev api/main.py
```

## Running the API via Docker

```
docker compose -f docker/compose.yaml up --build
```

## Running the Flutter app

```
cd flutter_app
flutter pub get
flutter run -d chrome
```

By default it points at the deployed API (see `flutter_app/lib/api_service.dart`). To use a locally running backend instead, change `apiBaseUrl` there to `http://127.0.0.1:8000`.

## Live deployment

The API is deployed on Render at `https://m4ml-summative.onrender.com`. It's on the free tier, so it spins down when idle — the first request after a period of inactivity can take a while to respond while the instance wakes up.

## Note on model quality

The underlying dataset has weak signal for this task — the tuned RandomForest only reaches ~51% test accuracy. This is a pre-existing data/modeling limitation, not an issue with the serving infrastructure.
