import io
import logging
import threading
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Literal

import joblib
import numpy as np
import pandas as pd
from fastapi import BackgroundTasks, FastAPI, File, HTTPException, Request, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from sklearn.metrics import accuracy_score

BASE_DIR = Path(__file__).resolve().parent.parent
MODEL_DIR = BASE_DIR / "linear_regression"
MODEL_PATH = MODEL_DIR / "model.joblib"
INCOMING_DATA_PATH = MODEL_DIR / "incoming_data.csv"

RETRAIN_TREE_INCREMENT = 10
STREAM_BUFFER_THRESHOLD = 50

app = FastAPI()

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    handlers=[
        logging.StreamHandler(),          # Print to console
        # logging.FileHandler("app.log")    # Write to a file
    ]
)

logger = logging.getLogger(__name__)

@app.middleware("http")
async def log_requests(request: Request, call_next):
    # Capture request metadata
    start_time = time.perf_counter()
    client_ip = request.client.host if request.client else "Unknown"

    # Process the request and get the response
    response = await call_next(request)

    # Calculate performance duration
    process_time = time.perf_counter() - start_time

    # Log the complete lifecycle format
    logger.info(
        f"IP: {client_ip} | "
        f"Method: {request.method} | "
        f"Path: {request.url.path} | "
        f"Status: {response.status_code} | "
        f"Duration: {process_time:.3f}s"
    )

    return response


model = joblib.load(MODEL_PATH)
preprocessing = joblib.load(MODEL_DIR / "preprocessing.joblib")

FEATURE_COLUMNS = preprocessing["feature_columns"]
CATEGORICAL_COLUMNS = preprocessing["categorical_columns"]
CATEGORIES = preprocessing["categories"]
SCALER = preprocessing["scaler"]
NUMERIC_COLS = preprocessing["numeric_cols"]

# guards concurrent access to `model` between /predict reads and retrain writes
_model_lock = threading.Lock()

_stream_buffer: list[dict] = []
_stream_buffer_lock = threading.Lock()

_retrain_status = {
    "state": "idle",
    "started_at": None,
    "completed_at": None,
    "rows": 0,
    "n_estimators": model.n_estimators,
    "train_accuracy": None,
    "error": None,
}


class PredictionRequest(BaseModel):
    cpu_allocation_efficiency: float = Field(ge=0.0, le=1.0)
    memory_allocation_efficiency: float = Field(ge=0.0, le=1.0)
    disk_io: float = Field(ge=0.0)
    network_latency: float = Field(ge=0.0)
    node_temperature: float = Field(ge=0.0)
    node_cpu_usage: float = Field(ge=0.0, le=100.0)
    node_memory_usage: float = Field(ge=0.0, le=100.0)
    pod_lifetime_seconds: int = Field(ge=0)
    namespace: Literal["default", "dev", "kube-system", "prod"]
    event_type: Literal["Error", "Normal", "Warning"]
    event_message: Literal["Completed", "Failed", "Killed", "OOMKilled", "Started"]


class TrainingRecord(PredictionRequest):
    scaling_event: bool


class PredictionResponse(BaseModel):
    scaling_event: bool
    probability: float


RAW_INPUT_COLUMNS = list(PredictionRequest.model_fields.keys())


def build_feature_row(data: dict) -> dict:
    row = {column: data[column] for column in RAW_INPUT_COLUMNS if column not in CATEGORICAL_COLUMNS}

    # derived features engineered in the training notebook
    row["node_pressure_index"] = (data["node_cpu_usage"] + data["node_memory_usage"]) / 2
    row["cpu_efficiency_gap"] = data["node_cpu_usage"] - data["cpu_allocation_efficiency"] * 100
    row["memory_efficiency_gap"] = data["node_memory_usage"] - data["memory_allocation_efficiency"] * 100
    row["log_pod_lifetime"] = np.log1p(data["pod_lifetime_seconds"])
    row["oom_risk"] = (1.0 if data["event_message"] == "OOMKilled" else 0.0) * data["memory_allocation_efficiency"]

    # one-hot encode categorical fields the same way the training notebook did
    for column in CATEGORICAL_COLUMNS:
        value = data[column]
        for category in CATEGORIES[column]:
            row[f"{column}_{category}"] = 1.0 if value == category else 0.0

    return row


def build_training_matrix(rows: pd.DataFrame) -> tuple[pd.DataFrame, pd.Series]:
    feature_rows = [build_feature_row(row) for row in rows.to_dict(orient="records")]
    features = pd.DataFrame(feature_rows, columns=FEATURE_COLUMNS)
    features[NUMERIC_COLS] = SCALER.transform(features[NUMERIC_COLS])
    labels = rows["scaling_event"].astype(bool)
    return features, labels


def validate_training_rows(df: pd.DataFrame) -> pd.DataFrame:
    required_columns = RAW_INPUT_COLUMNS + ["scaling_event"]
    missing = [c for c in required_columns if c not in df.columns]
    if missing:
        raise HTTPException(status_code=400, detail=f"Missing columns: {missing}")

    df = df[required_columns].copy()

    for column in CATEGORICAL_COLUMNS:
        unknown = sorted(set(df[column].unique()) - set(CATEGORIES[column]))
        if unknown:
            raise HTTPException(
                status_code=400,
                detail=f"Unknown values for '{column}': {unknown}. Allowed: {CATEGORIES[column]}",
            )

    numeric_float_columns = [
        c for c in RAW_INPUT_COLUMNS if c not in CATEGORICAL_COLUMNS and c != "pod_lifetime_seconds"
    ]
    try:
        for column in numeric_float_columns:
            df[column] = df[column].astype(float)
        df["pod_lifetime_seconds"] = df["pod_lifetime_seconds"].astype(int)
        df["scaling_event"] = df["scaling_event"].astype(bool)
    except (ValueError, TypeError) as e:
        raise HTTPException(status_code=400, detail=f"Invalid value in training data: {e}")

    return df


def append_to_incoming_csv(df: pd.DataFrame):
    header = not INCOMING_DATA_PATH.exists()
    df.to_csv(INCOMING_DATA_PATH, mode="a", header=header, index=False)


def run_retrain(new_rows: pd.DataFrame):
    _retrain_status.update(
        state="running",
        started_at=datetime.now(timezone.utc).isoformat(),
        completed_at=None,
        rows=len(new_rows),
        error=None,
    )
    try:
        features, labels = build_training_matrix(new_rows)
        with _model_lock:
            model.warm_start = True
            model.n_estimators += RETRAIN_TREE_INCREMENT
            model.fit(features, labels)
            joblib.dump(model, MODEL_PATH)
            train_accuracy = accuracy_score(labels, model.predict(features))
            n_estimators = model.n_estimators

        _retrain_status.update(
            state="completed",
            completed_at=datetime.now(timezone.utc).isoformat(),
            n_estimators=n_estimators,
            train_accuracy=train_accuracy,
        )
    except Exception as e:
        logger.exception("Retrain failed")
        _retrain_status.update(state="failed", completed_at=datetime.now(timezone.utc).isoformat(), error=str(e))


@app.get("/")
async def root():
    return {"message": "Hello world"}


@app.post("/predict", response_model=PredictionResponse)
async def predict(request: PredictionRequest):
    data = request.model_dump()
    row = build_feature_row(data)
    features = pd.DataFrame([row], columns=FEATURE_COLUMNS)

    # standardize only the numeric columns, same as the training split
    features[NUMERIC_COLS] = SCALER.transform(features[NUMERIC_COLS])

    with _model_lock:
        prediction = bool(model.predict(features)[0])
        probability = float(model.predict_proba(features)[0][int(prediction)])

    return PredictionResponse(scaling_event=prediction, probability=probability)


@app.post("/upload-data")
async def upload_data(background_tasks: BackgroundTasks, file: UploadFile = File(...)):
    contents = await file.read()
    try:
        df = pd.read_csv(io.BytesIO(contents))
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Could not parse CSV: {e}")

    df = validate_training_rows(df)
    append_to_incoming_csv(df)
    background_tasks.add_task(run_retrain, df)

    return {"message": f"Accepted {len(df)} rows; retraining started in background.", "rows_accepted": len(df)}


@app.post("/stream-data")
async def stream_data(record: TrainingRecord, background_tasks: BackgroundTasks):
    row = record.model_dump()
    append_to_incoming_csv(pd.DataFrame([row]))

    with _stream_buffer_lock:
        _stream_buffer.append(row)
        buffered = len(_stream_buffer)
        if buffered >= STREAM_BUFFER_THRESHOLD:
            batch_df = pd.DataFrame(_stream_buffer)
            _stream_buffer.clear()
            background_tasks.add_task(run_retrain, batch_df)
            return {
                "message": f"Buffer reached {STREAM_BUFFER_THRESHOLD}; retraining started in background.",
                "buffered": 0,
                "threshold": STREAM_BUFFER_THRESHOLD,
            }

    return {"message": "Record buffered.", "buffered": buffered, "threshold": STREAM_BUFFER_THRESHOLD}


@app.get("/retrain/status")
async def retrain_status():
    return _retrain_status
