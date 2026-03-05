#!/usr/bin/env python3
"""
Data augmentation pipeline for shuttlecock detection training.

Generates synthetic training data by:
1. Extracting frames from existing badminton videos
2. Applying heavy augmentations (motion blur, brightness, hue shifts)
3. Creating YOLO-format labels

Requirements:
    pip install opencv-python albumentations numpy

Usage:
    python augment_dataset.py --videos path/to/videos --output dataset/
"""

import cv2
import numpy as np
import os
import argparse
from pathlib import Path

try:
    import albumentations as A
except ImportError:
    print("[✗] albumentations not installed. Run: pip install albumentations")
    exit(1)


def get_augmentation_pipeline():
    """Augmentation pipeline optimized for outdoor badminton conditions."""
    return A.Compose([
        # Simulate different lighting conditions
        A.OneOf([
            A.RandomBrightnessContrast(
                brightness_limit=0.3,
                contrast_limit=0.3,
                p=0.5,
            ),
            A.RandomGamma(gamma_limit=(70, 150), p=0.3),
            A.CLAHE(clip_limit=4.0, p=0.3),
        ], p=0.8),

        # Color shifts for different times of day
        A.HueSaturationValue(
            hue_shift_limit=15,
            sat_shift_limit=30,
            val_shift_limit=30,
            p=0.5,
        ),

        # Motion blur (shuttle moves fast!)
        A.OneOf([
            A.MotionBlur(blur_limit=(3, 15), p=0.5),
            A.GaussianBlur(blur_limit=(3, 7), p=0.3),
            A.MedianBlur(blur_limit=5, p=0.2),
        ], p=0.6),

        # Weather/environment simulation
        A.OneOf([
            A.RandomFog(fog_coef_lower=0.1, fog_coef_upper=0.3, p=0.2),
            A.RandomShadow(p=0.3),
            A.RandomSunFlare(
                src_radius=100,
                num_flare_circles_lower=1,
                num_flare_circles_upper=3,
                p=0.2,
            ),
        ], p=0.3),

        # Noise (camera sensor noise)
        A.OneOf([
            A.GaussNoise(var_limit=(10.0, 50.0), p=0.4),
            A.ISONoise(p=0.3),
        ], p=0.4),

        # Geometric (camera angle variations)
        A.OneOf([
            A.ShiftScaleRotate(
                shift_limit=0.1,
                scale_limit=0.15,
                rotate_limit=5,
                p=0.5,
            ),
            A.Perspective(scale=(0.02, 0.05), p=0.3),
        ], p=0.4),

    ], bbox_params=A.BboxParams(
        format='yolo',
        label_fields=['class_labels'],
        min_visibility=0.3,
    ))


def extract_frames(video_path: str, output_dir: str, fps: int = 5):
    """Extract frames from a video at a specified FPS."""
    cap = cv2.VideoCapture(video_path)
    if not cap.isOpened():
        print(f"[✗] Cannot open: {video_path}")
        return []

    video_fps = cap.get(cv2.CAP_PROP_FPS)
    frame_interval = int(video_fps / fps)
    if frame_interval < 1:
        frame_interval = 1

    os.makedirs(output_dir, exist_ok=True)
    frame_paths = []
    frame_idx = 0
    saved_count = 0
    video_name = Path(video_path).stem

    while True:
        ret, frame = cap.read()
        if not ret:
            break

        if frame_idx % frame_interval == 0:
            fname = f"{video_name}_frame_{saved_count:05d}.jpg"
            fpath = os.path.join(output_dir, fname)
            cv2.imwrite(fpath, frame, [cv2.IMWRITE_JPEG_QUALITY, 95])
            frame_paths.append(fpath)
            saved_count += 1

        frame_idx += 1

    cap.release()
    print(f"[✓] Extracted {saved_count} frames from {video_path}")
    return frame_paths


def augment_image(image_path: str, label_path: str, output_img_dir: str,
                  output_lbl_dir: str, num_augmentations: int = 5):
    """Apply augmentations to a single image and its labels."""
    image = cv2.imread(image_path)
    if image is None:
        return 0

    image = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)

    # Read YOLO labels
    bboxes = []
    class_labels = []
    if os.path.exists(label_path):
        with open(label_path, 'r') as f:
            for line in f.readlines():
                parts = line.strip().split()
                if len(parts) == 5:
                    class_labels.append(int(parts[0]))
                    bboxes.append([float(x) for x in parts[1:5]])

    if not bboxes:
        return 0

    augmentation = get_augmentation_pipeline()
    base_name = Path(image_path).stem
    count = 0

    for i in range(num_augmentations):
        try:
            augmented = augmentation(
                image=image,
                bboxes=bboxes,
                class_labels=class_labels,
            )

            aug_image = augmented['image']
            aug_bboxes = augmented['bboxes']
            aug_labels = augmented['class_labels']

            if not aug_bboxes:
                continue

            # Save augmented image
            aug_img_path = os.path.join(
                output_img_dir, f"{base_name}_aug{i:02d}.jpg"
            )
            cv2.imwrite(
                aug_img_path,
                cv2.cvtColor(aug_image, cv2.COLOR_RGB2BGR),
                [cv2.IMWRITE_JPEG_QUALITY, 95],
            )

            # Save augmented labels
            aug_lbl_path = os.path.join(
                output_lbl_dir, f"{base_name}_aug{i:02d}.txt"
            )
            with open(aug_lbl_path, 'w') as f:
                for cls, bbox in zip(aug_labels, aug_bboxes):
                    f.write(f"{cls} {bbox[0]:.6f} {bbox[1]:.6f} "
                            f"{bbox[2]:.6f} {bbox[3]:.6f}\n")

            count += 1
        except Exception as e:
            print(f"    [!] Augmentation failed for {base_name}: {e}")

    return count


def main():
    parser = argparse.ArgumentParser(
        description="Shuttlecock dataset augmentation pipeline"
    )
    subparsers = parser.add_subparsers(dest="command")

    # Extract frames
    extract = subparsers.add_parser("extract", help="Extract frames from videos")
    extract.add_argument("--videos", required=True, help="Directory with videos")
    extract.add_argument("--output", required=True, help="Output frames directory")
    extract.add_argument("--fps", type=int, default=5, help="Extraction FPS")

    # Augment dataset
    augment = subparsers.add_parser("augment", help="Augment annotated images")
    augment.add_argument("--images", required=True, help="Input images dir")
    augment.add_argument("--labels", required=True, help="Input labels dir")
    augment.add_argument("--out-images", required=True, help="Output images dir")
    augment.add_argument("--out-labels", required=True, help="Output labels dir")
    augment.add_argument("--num", type=int, default=5, help="Augmentations per image")

    args = parser.parse_args()

    if args.command == "extract":
        os.makedirs(args.output, exist_ok=True)
        video_exts = {'.mp4', '.avi', '.mov', '.mkv'}
        videos = [
            f for f in Path(args.videos).iterdir()
            if f.suffix.lower() in video_exts
        ]
        total = 0
        for v in videos:
            frames = extract_frames(str(v), args.output, args.fps)
            total += len(frames)
        print(f"\n[✓] Total frames extracted: {total}")
        print(f"    Now annotate them with a tool like CVAT, LabelImg, or Roboflow")

    elif args.command == "augment":
        os.makedirs(args.out_images, exist_ok=True)
        os.makedirs(args.out_labels, exist_ok=True)

        images = sorted(Path(args.images).glob("*.jpg"))
        total = 0
        for img_path in images:
            lbl_path = Path(args.labels) / f"{img_path.stem}.txt"
            count = augment_image(
                str(img_path), str(lbl_path),
                args.out_images, args.out_labels,
                args.num,
            )
            total += count

        print(f"\n[✓] Generated {total} augmented samples")

    else:
        parser.print_help()


if __name__ == "__main__":
    main()
