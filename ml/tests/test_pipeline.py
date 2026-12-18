"""Exercise split isolation and the grade-2 referral boundary."""

import numpy as np
import pytest

from training.data import aptos_splits, balanced_weights, held_out, split_info
from training.evaluate import metrics_for


def test_split_is_stratified_reproducible_and_disjoint(tmp_path):
    images = tmp_path / "train_images"
    images.mkdir()
    manifest = tmp_path / "train.csv"
    rows = [f"{i},{i % 5}\n" for i in range(100)]
    for i in range(100):
        (images / f"{i}.png").touch()
    manifest.write_text("id_code,diagnosis\n" + "".join(rows))
    splits = aptos_splits(tmp_path)
    assert split_info(splits)["counts"] == {"train": 70, "val": 15, "test": 15}
    assert len({p for part in splits.values() for p, _ in part}) == 100
    for part in splits.values():
        assert set(balanced_weights(part).values()) == {1.0}
    state = {"split": split_info(splits)}
    manifest.write_text("id_code,diagnosis\n" + "".join(reversed(rows)))
    assert held_out(tmp_path, state) == splits["test"]
    rows[0] = "0,1\n"
    manifest.write_text("id_code,diagnosis\n" + "".join(rows))
    with pytest.raises(ValueError, match="split differs"):
        held_out(tmp_path, state)


def test_referable_counts_and_missing_class():
    stats = metrics_for([0, 1, 2, 3, 4], [0, 2, 1, 4, 4])
    assert stats["accuracy"] == 2 / 5
    assert stats["referable_dr"] == dict(threshold=2, tp=2, tn=1, fp=1, fn=1,
                                         sensitivity=2 / 3, specificity=0.5)
    assert stats["per_class"][4]["precision"] == 0.5
    assert stats["per_class"][3]["recall"] == 0
    assert np.asarray(stats["confusion_matrix"])[1, 2] == 1
    one_grade = metrics_for([0], [0])
    assert one_grade["referable_dr"]["sensitivity"] is None
    assert one_grade["quadratic_weighted_kappa"] is None
