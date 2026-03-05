#!/usr/bin/env python3
"""
ShuttleSpeed — YOLOv8-nano Shuttlecock Detector Training Script

This script trains a YOLOv8-nano model to detect Yonex Mavis 350 shuttlecocks
in outdoor badminton footage. The trained model is exported to TFLite INT8
for mobile deployment.

Requirements:
    pip install ultralytics opencv-python albumentations

Usage:
    python train_detector.py --data dataset/shuttle.yaml --epochs 200

Output:
    - runs/detect/shuttle_v1/weights/best.pt    (PyTorch)
    - assets/models/shuttle_yolov8n.tflite       (TFLite INT8, for mobile)
"""

import argparse
import os
import sys
from pathlib import Path

def create_dataset_yaml(data_dir: str) -> str:
    """Create YOLO dataset configuration YAML."""
    yaml_content = f"""# ShuttleSpeed — Shuttlecock Detection Dataset
path: {data_dir}
train: images/train
val: images/val
test: images/test

# Classes
names:
  0: shuttlecock

# Dataset stats (update after collection)
# Target: 3000+ images (2000 train, 500 val, 500 test)
# Sources: Manual annotation + synthetic augmentation
"""
    yaml_path = os.path.join(data_dir, "shuttle.yaml")
    with open(yaml_path, "w") as f:
        f.write(yaml_content)
    print(f"[✓] Dataset YAML created: {yaml_path}")
    return yaml_path


def setup_dataset_structure(data_dir: str):
    """Create the YOLO dataset directory structure."""
    dirs = [
        "images/train", "images/val", "images/test",
        "labels/train", "labels/val", "labels/test",
    ]
    for d in dirs:
        os.makedirs(os.path.join(data_dir, d), exist_ok=True)
    print(f"[✓] Dataset structure created at: {data_dir}")
    print("    Place images in images/{{train,val,test}}/")
    print("    Place YOLO labels in labels/{{train,val,test}}/")
    print("    Label format: <class_id> <x_center> <y_center> <width> <height>")


def train_model(data_yaml: str, epochs: int = 200, imgsz: int = 640, 
                batch: int = 16, project: str = "runs/detect",
                name: str = "shuttle_v1"):
    """Train YOLOv8-nano on shuttlecock dataset."""
    try:
        from ultralytics import YOLO
    except ImportError:
        print("[✗] ultralytics not installed. Run: pip install ultralytics")
        sys.exit(1)

    print(f"\n{'='*60}")
    print(f"  ShuttleSpeed — YOLOv8-nano Training")
    print(f"{'='*60}")
    print(f"  Dataset:   {data_yaml}")
    print(f"  Epochs:    {epochs}")
    print(f"  Image Size: {imgsz}")
    print(f"  Batch Size: {batch}")
    print(f"{'='*60}\n")

    # Load YOLOv8-nano pretrained on COCO
    model = YOLO("yolov8n.pt")

    # Train with shuttlecock-optimized hyperparameters
    results = model.train(
        data=data_yaml,
        epochs=epochs,
        imgsz=imgsz,
        batch=batch,
        project=project,
        name=name,
        # Optimization for small fast-moving objects
        lr0=0.01,              # Initial learning rate
        lrf=0.01,              # Final LR fraction
        momentum=0.937,
        weight_decay=0.0005,
        warmup_epochs=5,
        # Augmentation for outdoor conditions
        hsv_h=0.015,           # Hue augmentation (sunlight variation)
        hsv_s=0.7,             # Saturation
        hsv_v=0.4,             # Value/brightness
        degrees=10.0,          # Rotation (shuttle angle variation)
        translate=0.2,         # Translation
        scale=0.9,             # Scale variation (shuttle at different distances)
        shear=5.0,
        flipud=0.0,            # No vertical flip (gravity matters)
        fliplr=0.5,            # Horizontal flip
        mosaic=1.0,            # Mosaic augmentation
        mixup=0.15,            # Mixup augmentation
        # Small object detection
        anchor_t=4.0,          # Anchor threshold
        box=7.5,               # Box loss weight (higher for small objects)
        cls=0.5,               # Classification loss weight
        dfl=1.5,               # Distribution focal loss
        # Performance
        workers=8,
        device="0",            # GPU 0, use "cpu" if no GPU
        patience=30,           # Early stopping patience
        save_period=10,        # Save checkpoint every N epochs
        val=True,
        plots=True,
    )

    print(f"\n[✓] Training complete!")
    print(f"    Best model: {project}/{name}/weights/best.pt")
    print(f"    mAP50: {results.results_dict.get('metrics/mAP50(B)', 'N/A')}")
    print(f"    mAP50-95: {results.results_dict.get('metrics/mAP50-95(B)', 'N/A')}")

    return model, f"{project}/{name}/weights/best.pt"


def export_tflite(model_path: str, output_dir: str = "assets/models"):
    """Export trained model to TFLite INT8 for mobile deployment."""
    try:
        from ultralytics import YOLO
    except ImportError:
        print("[✗] ultralytics not installed.")
        sys.exit(1)

    print(f"\n{'='*60}")
    print(f"  Exporting to TFLite INT8")
    print(f"{'='*60}\n")

    model = YOLO(model_path)

    # Export to TFLite with INT8 quantization
    model.export(
        format="tflite",
        imgsz=640,
        int8=True,              # INT8 quantization for mobile speed
        half=False,             # Don't use FP16 (INT8 is better for mobile)
    )

    # Move to assets directory
    os.makedirs(output_dir, exist_ok=True)
    tflite_path = model_path.replace(".pt", "_int8.tflite")

    if os.path.exists(tflite_path):
        dest = os.path.join(output_dir, "shuttle_yolov8n.tflite")
        import shutil
        shutil.copy2(tflite_path, dest)
        size_mb = os.path.getsize(dest) / (1024 * 1024)
        print(f"[✓] TFLite model saved: {dest} ({size_mb:.1f} MB)")
    else:
        print(f"[!] TFLite export path not found at {tflite_path}")
        print("    Check the ultralytics export output for the actual path.")


def validate_model(model_path: str, data_yaml: str):
    """Run validation and print metrics."""
    try:
        from ultralytics import YOLO
    except ImportError:
        print("[✗] ultralytics not installed.")
        sys.exit(1)

    model = YOLO(model_path)
    results = model.val(data=data_yaml, imgsz=640)

    print(f"\n{'='*60}")
    print(f"  Validation Results")
    print(f"{'='*60}")
    print(f"  mAP50:    {results.box.map50:.4f}")
    print(f"  mAP50-95: {results.box.map:.4f}")
    print(f"  Precision: {results.box.mp:.4f}")
    print(f"  Recall:    {results.box.mr:.4f}")
    print(f"{'='*60}\n")


def main():
    parser = argparse.ArgumentParser(
        description="ShuttleSpeed — YOLOv8-nano Shuttlecock Detector Training"
    )
    subparsers = parser.add_subparsers(dest="command", help="Command to run")

    # Setup command
    setup_parser = subparsers.add_parser("setup", help="Create dataset directory structure")
    setup_parser.add_argument("--data-dir", default="dataset", help="Dataset root directory")

    # Train command
    train_parser = subparsers.add_parser("train", help="Train the detector model")
    train_parser.add_argument("--data", required=True, help="Path to dataset YAML")
    train_parser.add_argument("--epochs", type=int, default=200)
    train_parser.add_argument("--batch", type=int, default=16)
    train_parser.add_argument("--imgsz", type=int, default=640)
    train_parser.add_argument("--name", default="shuttle_v1")

    # Export command
    export_parser = subparsers.add_parser("export", help="Export model to TFLite")
    export_parser.add_argument("--model", required=True, help="Path to best.pt")
    export_parser.add_argument("--output", default="assets/models")

    # Validate command
    val_parser = subparsers.add_parser("val", help="Validate model on test set")
    val_parser.add_argument("--model", required=True, help="Path to model")
    val_parser.add_argument("--data", required=True, help="Path to dataset YAML")

    args = parser.parse_args()

    if args.command == "setup":
        setup_dataset_structure(args.data_dir)
        create_dataset_yaml(args.data_dir)
    elif args.command == "train":
        _, best_path = train_model(
            data_yaml=args.data,
            epochs=args.epochs,
            batch=args.batch,
            imgsz=args.imgsz,
            name=args.name,
        )
        print(f"\nNext: Export to TFLite:")
        print(f"  python train_detector.py export --model {best_path}")
    elif args.command == "export":
        export_tflite(args.model, args.output)
    elif args.command == "val":
        validate_model(args.model, args.data)
    else:
        parser.print_help()


if __name__ == "__main__":
    main()
