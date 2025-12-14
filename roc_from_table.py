#!/usr/bin/env python3

"""
Intended to run on roc_setup.sh output tsv file
"""

import sys
import pandas as pd
import matplotlib.pyplot as plt
from sklearn.metrics import roc_curve, auc

if len(sys.argv) != 3:
    sys.stderr.write("Usage: python roc_from_table.py input.tsv output_prefix\n")
    sys.exit(1)

input_tsv = sys.argv[1]
out_prefix = sys.argv[2]

# Load data
df = pd.read_csv(input_tsv, sep="\t")

if not {"label", "score"}.issubset(df.columns):
    raise ValueError("Input must contain 'label' and 'score' columns")

# Compute ROC
fpr, tpr, thresholds = roc_curve(df["label"], df["score"])
roc_auc = auc(fpr, tpr)

# Save ROC table
roc_df = pd.DataFrame({
    "threshold": thresholds,
    "FPR": fpr,
    "TPR": tpr
})

roc_df.to_csv(f"{out_prefix}_points.tsv", sep="\t", index=False)

# Save AUC
with open(f"{out_prefix}_auc.txt", "w") as f:
    f.write(f"AUC\t{roc_auc}\n")

# Plot ROC curve
plt.figure()
plt.plot(fpr, tpr, label=f"ROC curve (AUC = {roc_auc:.3f})")
plt.plot([0, 1], [0, 1], linestyle="--")
plt.xlabel("False Positive Rate")
plt.ylabel("True Positive Rate")
plt.title("ROC Curve")
plt.legend(loc="lower right")
plt.tight_layout()
plt.savefig(f"{out_prefix}_curve.png", dpi=300)
plt.show()
plt.close()
