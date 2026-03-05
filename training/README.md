# ShuttleSpeed — Model Training Pipeline

## Prerequisites

```bash
pip install ultralytics opencv-python albumentations numpy
```

## Quick Start

### 1. Setup Dataset Structure
```bash
python train_detector.py setup --data-dir dataset
```
Creates:
```
dataset/
├── shuttle.yaml
├── images/{train,val,test}/
└── labels/{train,val,test}/
```

### 2. Collect & Annotate Data

**Option A: From videos**
```bash
python augment_dataset.py extract --videos path/to/match_videos --output raw_frames --fps 5
```
Then annotate with [CVAT](https://cvat.ai) or [Roboflow](https://roboflow.com).

**Option B: Public datasets**
- [Shuttlecock Detection (Kaggle)](https://www.kaggle.com/datasets)
- [Badminton Video Dataset](https://github.com/topics/badminton-dataset)

**Target: 3000+ images** (2000 train / 500 val / 500 test)

Label format (YOLO): `0 x_center y_center width height` (normalized 0-1)

### 3. Augment Training Data
```bash
python augment_dataset.py augment \
  --images dataset/images/train \
  --labels dataset/labels/train \
  --out-images dataset/images/train \
  --out-labels dataset/labels/train \
  --num 5
```

### 4. Train Model
```bash
python train_detector.py train --data dataset/shuttle.yaml --epochs 200 --batch 16
```

### 5. Validate
```bash
python train_detector.py val --model runs/detect/shuttle_v1/weights/best.pt --data dataset/shuttle.yaml
```

### 6. Export to TFLite
```bash
python train_detector.py export --model runs/detect/shuttle_v1/weights/best.pt
```

Output: `assets/models/shuttle_yolov8n.tflite` (INT8 quantized, ~4MB)

## Training Tips

| Parameter | Value | Rationale |
|-----------|-------|-----------|
| box loss weight | 7.5 | Higher for small object localization |
| mosaic | 1.0 | Diverse backgrounds |
| motion blur | p=0.6 | Shuttle moves at 200+ km/h |
| sun flare | p=0.2 | Outdoor play conditions |
| flipud | 0.0 | Gravity direction matters |
| patience | 30 | Early stopping to avoid overfitting |

## Expected Performance

| Metric | Target | Notes |
|--------|--------|-------|
| mAP50 | > 0.85 | Single class detection |
| mAP50-95 | > 0.60 | Strict IoU thresholds |
| Inference | < 15ms | On mid-range phone GPU |
| Model size | ~4 MB | INT8 TFLite |
