# ShuttleSpeed

Professional-grade badminton smash speed measurement using AI computer vision.

## Features (MVP)
- **Recorded Video Analysis** — Import match footage and detect smash speeds
- **Court Calibration** — Mark 4 court corners for pixel→meter mapping via homography
- **Physics-Corrected Speed** — Aerodynamic drag model for Yonex Mavis 350
- **Premium Dark UI** — Sports broadcast style with animated speed gauges

## Architecture
```
lib/
├── main.dart                     # App entry point
├── core/
│   ├── constants.dart            # Physics, court, config constants
│   ├── models.dart               # Data models (Detection, SmashResult, etc.)
│   └── theme.dart                # Premium dark broadcast theme
├── engine/
│   ├── shuttle_detector.dart     # YOLOv8-nano TFLite detector
│   ├── shuttle_tracker.dart      # IoU-based multi-frame tracker
│   ├── court_calibrator.dart     # Homography computation (DLT solver)
│   ├── speed_calculator.dart     # Speed + drag correction engine
│   └── analysis_pipeline.dart    # Orchestrator with progress callbacks
├── state/
│   └── app_state.dart            # Provider-based app state
├── widgets/
│   └── common_widgets.dart       # SpeedDisplay, GlassCard, SpeedRing, etc.
└── screens/
    ├── home_screen.dart          # Dashboard with stats + actions
    ├── calibration_screen.dart   # 4-corner court marking
    ├── video_analysis_screen.dart # Video import + processing
    ├── results_screen.dart       # Animated speed results
    └── history_screen.dart       # Session history
```

## Getting Started

### Prerequisites
- Flutter 3.2+
- Android SDK 21+ / iOS 14+

### Setup
```bash
flutter pub get
flutter run
```

### Model Training (for shuttlecock detection)
See `implementation_plan.md` for the full AI model training plan.
A pre-trained YOLOv8-nano model (`shuttle_yolov8n.tflite`) should be placed in `assets/models/`.

## Speed Calculation
Uses homography-based pixel→meter transformation with aerodynamic drag correction:
```
v₀ = v_observed / (1 − k · v_observed · Δt)
k = Cd·ρ·A / 2m ≈ 0.267 m⁻¹ (for Mavis 350)
```

## License
Proprietary — All rights reserved.
