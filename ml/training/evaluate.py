"""Evaluate a completed run on APTOS test images or an external manifest."""

import json
from pathlib import Path

import numpy as np
from sklearn.metrics import (accuracy_score, cohen_kappa_score, confusion_matrix,
                             precision_recall_fscore_support)

from . import config as cfg
from .data import image_dataset, external_rows, held_out


def metrics_for(truth, predicted):
    truth, predicted = np.asarray(truth), np.asarray(predicted)
    grades = list(range(len(cfg.LABELS)))
    precision, recall, _, support = precision_recall_fscore_support(
        truth, predicted, labels=grades, zero_division=0)
    tn, fp, fn, tp = confusion_matrix(truth >= 2, predicted >= 2,
                                      labels=[False, True]).ravel().tolist()
    # Kappa is undefined when both raters exclusively use the same grade.
    kappa = None
    if np.union1d(truth, predicted).size > 1:
        kappa = float(cohen_kappa_score(truth, predicted, labels=grades, weights="quadratic"))
    return {
        "images": len(truth),
        "accuracy": float(accuracy_score(truth, predicted)),
        "quadratic_weighted_kappa": kappa,
        "per_class": [
            dict(grade=i, label=label, precision=float(precision[i]), recall=float(recall[i]),
                 support=int(support[i])) for i, label in enumerate(cfg.LABELS)
        ],
        "confusion_matrix": confusion_matrix(truth, predicted, labels=grades).tolist(),
        "referable_dr": {
            "threshold": 2, "tp": tp, "tn": tn, "fp": fp, "fn": fn,
            "sensitivity": tp / (tp + fn) if tp + fn else None,
            "specificity": tn / (tn + fp) if tn + fp else None,
        },
        "disclaimer": cfg.DISCLAIMER,
    }


def save_plots(report, directory):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from sklearn.metrics import ConfusionMatrixDisplay

    def save(fig, title, filename):
        fig.suptitle(f"{report['dataset']} · {report['model']} · {title}")
        fig.text(0.5, 0.02, cfg.DISCLAIMER, ha="center")
        fig.tight_layout(rect=(0, 0.06, 1, 1))
        fig.savefig(directory / filename, dpi=140)
        plt.close(fig)

    fig, ax = plt.subplots(figsize=(8, 6))
    matrix = np.asarray(report["confusion_matrix"])
    ConfusionMatrixDisplay(matrix, display_labels=cfg.LABELS).plot(
        ax=ax, cmap="Blues", values_format="d", colorbar=False)
    save(fig, "Confusion matrix", "confusion_matrix.png")

    fig, ax = plt.subplots(figsize=(8, 5))
    x = np.arange(len(cfg.LABELS))
    for key, offset in (("precision", -0.19), ("recall", 0.19)):
        ax.bar(x + offset, [row[key] for row in report["per_class"]], 0.38, label=key)
    ax.set_xticks(x, cfg.LABELS)
    ax.set_ylim(0, 1.12)
    ax.legend(ncol=2, loc="upper center")
    save(fig, "Per-class scores", "precision_recall.png")


def write_card(directory, report, state):
    directory.mkdir(parents=True, exist_ok=True)
    counts = state["split"]["counts"]
    initialization = "ImageNet" if state["settings"]["weights"] == "imagenet" else "random"
    ref = report["referable_dr"]
    rows = "\n".join(
        f"| {r['grade']} {r['label']} | {r['support']} | {r['precision']:.4f} | {r['recall']:.4f} |"
        for r in report["per_class"])
    (directory / "model_card.md").write_text(f"""# RetinaPulse · {report['model']}

Not clinically validated. Demonstration only.

{cfg.DISCLAIMER}

## Data and training

{report['dataset']}, stratified by image grade with seed {cfg.SEED}.
The 70/15/15 split contains {counts['train']} training, {counts['val']} validation
and {counts['test']} held-out test images. The model uses {initialization}
initialization, class weighting and two training phases. Minimum validation loss
selected `{state['best']}`.

## Held-out Keras metrics

| Grade | Images | Precision | Recall |
| --- | ---: | ---: | ---: |
{rows}

- Accuracy {report['accuracy']}
- Quadratic weighted kappa {report['quadratic_weighted_kappa']}
- Referable DR sensitivity {ref['sensitivity']}
- Referable DR specificity {ref['specificity']}

Referable means an argmax grade of 2 or higher. See `reports/metrics.json` for
the confusion matrix and counts, and `reports/tflite_verification.json` after
export for quantization differences.

## Limitations

Image-level splits cannot guarantee independent patients. Class imbalance and
differences in cameras, illumination and populations can affect performance.
No prospective or external clinical validation is implied. Softmax scores are
uncalibrated. CAMs provide coarse evidence and cannot establish lesion boundaries.
""", encoding="utf-8")


def main():
    from .model import load_best

    cli = cfg.parser(__doc__)
    cli.add_argument("--external", choices=("idrid", "messidor2"))
    cli.add_argument("--manifest", type=Path, help="Evaluation-only CSV with path,grade columns")
    args = cli.parse_args()
    if bool(args.external) != bool(args.manifest):
        cli.error("Supply --external and --manifest together")
    cfg.seed_runtime()
    model, state = load_best(args.output_dir)
    directory = args.output_dir / "reports"
    if args.external:
        rows = external_rows(args.manifest)
        directory /= args.external
        dataset = args.external
    else:
        rows = held_out(args.data_dir, state)
        dataset = "APTOS 2019 Blindness Detection"
        if state["settings"]["weights"] is None:
            dataset = "Synthetic smoke test"
    # Avoid retaining an additional full image cache on large external sets.
    batches = image_dataset(rows, cache=False).batch(cfg.BATCH).prefetch(1)
    probabilities = model.predict(batches, verbose=0)
    if not np.isfinite(probabilities).all():
        raise ValueError("Non-finite predictions")
    report = metrics_for([grade for _, grade in rows], probabilities.argmax(axis=1))
    report.update(dataset=dataset, model=state["settings"]["model"], checkpoint=state["best"],
                  training_split=state["split"])
    cfg.write_json(directory / "metrics.json", report)
    save_plots(report, directory)
    if not args.external:
        write_card(args.output_dir / "export", report, state)
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
