# Kubernetes Scaling Predictor — Flutter client

A Flutter web app with a form for the Kubernetes scaling-event prediction API (see the root `README.md` for the backend).

## Structure

- `lib/api_service.dart` — HTTP client, request/response models, and the `apiBaseUrl` constant.
- `lib/prediction_form.dart` — the prediction form UI.
- `lib/main.dart` — app entry point.

## Running

```
flutter pub get
flutter run -d chrome
```

## Pointing at a different backend

`apiBaseUrl` in `lib/api_service.dart` defaults to the deployed API (`https://m4ml-summative.onrender.com`). To test against a locally running backend instead, change it to:

```dart
const String apiBaseUrl = 'http://127.0.0.1:8000';
```
