#!/usr/bin/env python3

"""
Generate a Precision–Recall (PR) curve from RTG vcfeval output.

This script reads the weighted_roc.tsv(.gz) file produced by 'rtg vcfeval',
parses precision and sensitivity (recall) values across score thresholds,
and outputs a PR curve plot and the corresponding table.

Example:
    python generate_full_roc_curve.py \
        --vcfeval-dir /path/to/vcfeval/ \
        --out-prefix /prefix/for/output/
"""

import argparse
import os
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt


def main():
    parser = argparse.ArgumentParser(
        description="Generate Precision–Recall curves from RTG vcfeval output"
    )
    parser.add_argument("--vcfeval-dir", required=True,
                        help="Path to vcfeval output directory")
    parser.add_argument("--out-prefix", required=True,
                        help="Output prefix for plots and tables")

    args = parser.parse_args()

    roc_path, compression = find_weighted_roc(args.vcfeval_dir)

    # Load ROC data
    roc = pd.read_csv(
        roc_path,
        sep="\t",
        compression=compression,
        comment="#",
        header=None,
        names=[
            "score",
            "true_positives_baseline",
            "false_positives",
            "true_positives_call",
            "false_negatives",
            "precision",
            "sensitivity",
            "f_measure",
        ],
    )

    # Alias sensitivity to recall for PR plotting
    roc["recall"] = roc["sensitivity"]

    # Compute area under the Precision–Recall curve (AUPRC)
    auprc = np.trapz(roc["precision"], roc["recall"])

    required_cols = {"precision", "recall"}
    if not required_cols.issubset(roc.columns):
        raise ValueError(
            f"{os.path.basename(roc_path)} missing expected columns "
            f"(found: {list(roc.columns)})"
        )

    plt.figure(figsize=(6, 6))
    plt.plot(
        roc["recall"],
        roc["precision"],
        marker=".",
        linewidth=1,
        label=f"AUPRC = {auprc:.4f}"
    )
    plt.legend()
    plt.xlabel("Recall (TPR)")
    plt.ylabel("Precision")
    plt.title("Precision–Recall curve")
    plt.xlim(0, 1)
    plt.ylim(0, 1)
    plt.grid(True)

    # Ensure output directory exists
    out_dir = os.path.dirname(args.out_prefix)
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)

    out_png = f"{args.out_prefix}_precision_recall.png"
    plt.savefig(out_png, dpi=150)
    plt.close()

    roc.to_csv(
        f"{args.out_prefix}_precision_recall.tsv",
        sep="\t",
        index=False
    )

    with open(f"{args.out_prefix}_auprc.txt", "w") as f:
        f.write(f"AUPRC\t{auprc:.6f}\n")

    print(f"[OK] Precision–Recall curve written to {out_png}")


def find_weighted_roc(vcfeval_dir):
    """
    Locate weighted_roc.tsv or weighted_roc.tsv.gz in vcfeval output.

    RTG vcfeval outputs this file with commented metadata lines and a
    commented header. The file may be gzip-compressed.
    """
    plain = os.path.join(vcfeval_dir, "weighted_roc.tsv")
    gz = plain + ".gz"

    if os.path.exists(gz):
        return gz, "gzip"
    if os.path.exists(plain):
        return plain, None

    raise FileNotFoundError(
        "Neither weighted_roc.tsv nor weighted_roc.tsv.gz found in vcfeval directory"
    )


if __name__ == "__main__":
    main()
