"""Train on APTOS, resuming from the last committed epoch when requested."""

import json

import tensorflow as tf
from tensorflow import keras

from . import config as cfg
from .data import aptos_splits, balanced_weights, image_dataset, split_info, train_batches
from .model import build_model, compile_phase


def arguments(argv=None):
    cli = cfg.parser(__doc__)
    cli.add_argument("--model", choices=cfg.MODELS, default=cfg.MODELS[0])
    cli.add_argument("--batch-size", type=int, default=cfg.BATCH)
    cli.add_argument("--frozen-epochs", type=int, default=cfg.FROZEN_EPOCHS)
    cli.add_argument("--fine-epochs", type=int, default=cfg.FINE_EPOCHS)
    cli.add_argument("--resume", action="store_true")
    args = cli.parse_args(argv)
    if min(args.batch_size, args.frozen_epochs, args.fine_epochs) < 1:
        cli.error("Batch size and both epoch counts must be positive")
    return args


def train(args, *, weights="imagenet"):
    print(cfg.DISCLAIMER)
    cfg.seed_runtime()
    policy = "mixed_float16" if tf.config.list_physical_devices("GPU") else "float32"
    keras.mixed_precision.set_global_policy(policy)
    splits = aptos_splits(args.data_dir)
    limits = {"frozen": args.frozen_epochs, "fine": args.fine_epochs}
    settings = dict(model=args.model, weights=weights, precision=policy,
                    batch_size=args.batch_size, epochs=limits, patience=cfg.PATIENCE,
                    top_layers=cfg.TOP_LAYERS, rates=cfg.LEARNING_RATES)
    folder = args.output_dir / "checkpoints"
    folder.mkdir(parents=True, exist_ok=True)
    state_file = folder / "state.json"
    split = split_info(splits)
    if state_file.exists():
        if not args.resume:
            raise FileExistsError("Use --resume or choose a new --output-dir")
        state = json.loads(state_file.read_text())
        if state["settings"] != settings or state["split"] != split:
            raise ValueError("Changed settings or split. Use a separate --output-dir")
        if state["complete"]:
            print("Training already complete", state["best"])
            return
    else:
        state = dict(settings=settings, split=split, history=[], complete=False)

    train_set = image_dataset(splits["train"])
    val_set = image_dataset(splits["val"]).batch(args.batch_size).prefetch(1)
    class_weight = balanced_weights(splits["train"])
    print(args.model, policy, split["counts"], flush=True)

    for phase, limit in limits.items():
        done = [row for row in state["history"] if row["phase"] == phase]
        # Only validation loss influences patience and checkpoint selection.
        def stale_epochs():
            best = min(range(len(done)), key=lambda i: done[i]["val_loss"])
            return len(done) - best - 1

        if len(done) >= limit or (done and stale_epochs() >= cfg.PATIENCE):
            continue
        if done:
            # A full .keras file also restores the optimizer and loss scaler.
            model = keras.models.load_model(folder / done[-1]["file"])
        else:
            if phase == "frozen":
                model = build_model(args.model, weights=weights)
            else:
                model = keras.models.load_model(folder / state["best"], compile=False)
            compile_phase(model, phase)

        for i in range(len(done), limit):
            epoch = len(state["history"])
            print(f"{phase} {i+1}/{limit}", flush=True)
            batches = train_batches(train_set, len(splits["train"]), args.batch_size, epoch)
            history = model.fit(batches, validation_data=val_set, class_weight=class_weight,
                                initial_epoch=epoch, epochs=epoch + 1, verbose=2)
            filename = f"{phase}-{i+1:02d}.keras"
            metrics = {key: float(values[-1]) for key, values in history.history.items()}
            row = dict(phase=phase, file=filename, **metrics)
            # Publish state only after the new model is fully written.
            model.save(folder / filename)
            state["history"].append(row)
            done.append(row)
            state["best"] = min(state["history"], key=lambda r: r["val_loss"])["file"]
            cfg.write_json(state_file, state)
            if stale_epochs() >= cfg.PATIENCE:
                break
        del model

    state["complete"] = True
    cfg.write_json(state_file, state)
    print("Best validation checkpoint", state["best"])


if __name__ == "__main__":
    train(arguments())
