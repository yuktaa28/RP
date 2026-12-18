# RetinaPulse architecture notes

## Offline workflow

The Flutter app should complete a screening from first launch in airplane mode. Bundle the model, labels, and report resources with the app. Keep image quality checks, inference, and PDF generation on the phone.

Check each eye separately. An unusable image should lead to a retake. If the model is unsure, flag the image for review. Neither outcome should be recorded as grade 0.

## Model contract

Training and export happen in `ml/`. Keep preprocessing and class order consistent between the TensorFlow training pipeline and the TensorFlow Lite runtime. Verify the exported model against public sample images before bundling it.

| Grade | Label |
| --- | --- |
| 0 | No DR |
| 1 | Mild |
| 2 | Moderate |
| 3 | Severe |
| 4 | Proliferative |

## Storage and optional sync

Encrypt local records, images, and reports at rest. Keep encryption keys separate from the data. Avoid plaintext copies in logs, caches, and temporary files.

When sync is enabled and connectivity returns, the app can send records to FastAPI. PostgreSQL stores the synced copies. The React dashboard reads them through FastAPI. Failed uploads must leave local records accessible and safe to retry.

Every result screen, including the dashboard, and every PDF must display the same disclaimer.

> Screening aid only. Not a diagnosis. Consult an ophthalmologist.
