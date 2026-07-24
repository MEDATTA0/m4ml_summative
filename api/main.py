from pathlib import Path
from typing import Literal

import time
import logging
import joblib
import numpy as np
import pandas as pd
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

BASE_DIR = Path(__file__).resolve().parent.parent
MODEL_DIR = BASE_DIR / "linear_regression"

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


model = joblib.load(MODEL_DIR / "model.joblib")
preprocessing = joblib.load(MODEL_DIR / "preprocessing.joblib")

FEATURE_COLUMNS = preprocessing["feature_columns"]
CATEGORICAL_COLUMNS = preprocessing["categorical_columns"]
CATEGORIES = preprocessing["categories"]
SCALER = preprocessing["scaler"]
NUMERIC_COLS = preprocessing["numeric_cols"]


class PredictionRequest(BaseModel):
    cpu_allocation_efficiency: float
    memory_allocation_efficiency: float
    disk_io: float
    network_latency: float
    node_temperature: float
    node_cpu_usage: float
    node_memory_usage: float
    pod_lifetime_seconds: int
    namespace: Literal["default", "dev", "kube-system", "prod"]
    event_type: Literal["Error", "Normal", "Warning"]
    event_message: Literal["Completed", "Failed", "Killed", "OOMKilled", "Started"]


class PredictionResponse(BaseModel):
    scaling_event: bool
    probability: float


@app.get("/")
async def root():
    return {"message": "Hello world"}


@app.post("/predict", response_model=PredictionResponse)
async def predict(request: PredictionRequest):
    data = request.model_dump()

    row = {
        "cpu_allocation_efficiency": data["cpu_allocation_efficiency"],
        "memory_allocation_efficiency": data["memory_allocation_efficiency"],
        "disk_io": data["disk_io"],
        "network_latency": data["network_latency"],
        "node_temperature": data["node_temperature"],
        "node_cpu_usage": data["node_cpu_usage"],
        "node_memory_usage": data["node_memory_usage"],
        "pod_lifetime_seconds": data["pod_lifetime_seconds"],
    }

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

    features = pd.DataFrame([row], columns=FEATURE_COLUMNS)

    # standardize only the numeric columns, same as the training split
    features[NUMERIC_COLS] = SCALER.transform(features[NUMERIC_COLS])

    prediction = bool(model.predict(features)[0])
    probability = float(model.predict_proba(features)[0][int(prediction)])

    return PredictionResponse(scaling_event=prediction, probability=probability)
