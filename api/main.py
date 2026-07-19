from pathlib import Path
from typing import Literal

import joblib
import pandas as pd
from fastapi import FastAPI
from pydantic import BaseModel

BASE_DIR = Path(__file__).resolve().parent.parent
MODEL_DIR = BASE_DIR / "linear_regression"

app = FastAPI()

model = joblib.load(MODEL_DIR / "random_forest.joblib")
preprocessing = joblib.load(MODEL_DIR / "preprocessing.joblib")

FEATURE_COLUMNS = preprocessing["feature_columns"]
CATEGORICAL_COLUMNS = preprocessing["categorical_columns"]
CATEGORIES = preprocessing["categories"]
TRAIN_MEAN = preprocessing["train_mean"]
TRAIN_STD = preprocessing["train_std"]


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

    # one-hot encode categorical fields the same way the training notebook did
    for column in CATEGORICAL_COLUMNS:
        value = data[column]
        for category in CATEGORIES[column]:
            row[f"{column}_{category}"] = 1.0 if value == category else 0.0

    features = pd.DataFrame([row], columns=FEATURE_COLUMNS)

    # standardize using the mean/std computed on the training split
    features = (features - TRAIN_MEAN) / TRAIN_STD

    prediction = bool(model.predict(features)[0])
    probability = float(model.predict_proba(features)[0][int(prediction)])

    return PredictionResponse(scaling_event=prediction, probability=probability)
