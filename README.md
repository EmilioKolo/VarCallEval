# VarCallEval

Implements a reproducible pipeline to evaluate variant calling performance using **RTG vcfeval**, with optional restriction to **high-coverage regions** and **exomic regions**, and downstream generation of **ROC** and **Precision–Recall (PR)** curves.

The pipeline is intentionally modular: each step produces explicit intermediate files that can be inspected, reused, or discarded depending on your analysis goals.

---

## Pipeline overview

The pipeline consists of the following stages:

1. **High-coverage region definition and vcfeval**
2. **Exome-restricted vcfeval**
3. **Curve generation (ROC or PR)**

Each stage is independent and produces explicit outputs.

---

## Step 1 – High-coverage vcfeval

### Script

```
vcfeval_high_coverage.sh
```

### Purpose

* Define callable / high-coverage regions
* Run `rtg vcfeval` restricted to those regions
* Produce baseline evaluation outputs

### Outputs

Typical outputs include:

```
<outdir>/
  ├── coverage_regions.bed
  ├── vcfeval/
  │     ├── tp.vcf.gz
  │     ├── fp.vcf.gz
  │     ├── fn.vcf.gz
  │     └── summary.txt
```

These outputs are the **input** for all downstream steps.

---

## Step 2 – Exome-restricted vcfeval

### Script

```
vcfeval_exome_restricted.sh
```

### Purpose

* Define exonic regions from a reference GFF
* Intersect them with the evaluation BED from Step 1
* Re-run `rtg vcfeval` with region restriction applied **inside vcfeval**

This avoids post hoc filtering and preserves GIAB-style methodology.

### Key inputs

* Calls VCF
* Truth VCF
* Reference SDF
* Reference GFF
* Evaluation BED (from Step 1)

### Outputs

```
<outdir>/
  ├── exons_raw.bed
  ├── exons_merged.bed
  ├── eval_exome_regions.bed
  └── vcfeval/
        ├── tp.vcf.gz
        ├── fp.vcf.gz
        ├── fn.vcf.gz
        └── summary.txt
```

These files are directly comparable to the genome-wide evaluation.

---

## Step 3A – Precision–Recall curve generation

### Script

```
generate_pr_curve.py
```

### Purpose

* Read vcfeval TP/FP outputs
* Generate a **Precision–Recall curve**

PR curves can be **more informative than ROC curves** in high-class-imbalance settings such as variant calling.

### Typical usage

```
python generate_pr_curve.py \
  --vcfeval-dir <vcfeval_output_dir> \
  --output-prefix <prefix>
```

### Outputs

* Saved PR curve figure
* Optional tabular precision/recall data

---

## Step 3B – ROC curve generation

ROC generation is intentionally split into **two steps**.

### Step 3B.1 – ROC table construction

#### Script

```
roc_setup.sh
```

#### Purpose

* Extract labels (TP/FP) and scores from vcfeval outputs
* Produce a table suitable for ROC construction

#### Output

```
<label_score_table>.tsv
```

This table is guaranteed to span from (0,0) to (1,1) after processing.

---

### Step 3B.2 – ROC curve plotting

#### Script

```
roc_from_table.py
```

#### Purpose

* Read the ROC table
* Generate a ROC curve figure
* Compute and report ROC–AUC

#### Typical usage

```
python roc_from_table.py \
  --input-table <table.tsv> \
  --output-prefix <prefix>
```

#### Outputs

* Saved ROC curve figure (PNG/PDF)
* Reported AUC value

