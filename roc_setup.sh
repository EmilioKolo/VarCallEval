#!/usr/bin/env bash

# Generates a ROC input table in easyROC input format.
#
# The script:
#   1. Extracts TP and FP variants from vcfeval output
#   2. Builds a ROC input table (truth label + score)
#
# Requirements:
#   - bcftools
#   - gzip
#
# Expected vcfeval structure:
#   vcfeval_dir/
#     ├── tp.vcf.gz
#     ├── fp.vcf.gz
#     └── summary.txt
#
# USAGE:
#   ./roc_setup.sh \
#     --vcfeval vcfeval_out \
#     --outdir roc_results \
#     [--score QUAL]
#
# OUTPUT:
#   roc_results/
#     ├── roc_input.tsv.gz
#     └── roc_input.tsv

set -euo pipefail

usage() {
    echo "Usage:"
    echo "  $0 --vcfeval VCFEVAL_DIR --outdir OUTDIR [--score FIELD]"
    exit 1
}

SCORE_FIELD="QUAL"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --vcfeval)
            VCFEVAL_DIR="$2"
            shift 2
            ;;
        --outdir)
            OUTDIR="$2"
            shift 2
            ;;
        --score)
            SCORE_FIELD="$2"
            shift 2
            ;;
        *)
            usage
            ;;
    esac
done

[[ -z "${VCFEVAL_DIR:-}" || -z "${OUTDIR:-}" ]] && usage

TP_VCF="${VCFEVAL_DIR}/tp.vcf.gz"
FP_VCF="${VCFEVAL_DIR}/fp.vcf.gz"

# Sanity checks
[[ ! -d "$VCFEVAL_DIR" ]] && { echo "ERROR: vcfeval directory not found: $VCFEVAL_DIR"; exit 1; }
[[ ! -f "$TP_VCF" ]] && { echo "ERROR: tp.vcf.gz not found in $VCFEVAL_DIR"; exit 1; }
[[ ! -f "$FP_VCF" ]] && { echo "ERROR: fp.vcf.gz not found in $VCFEVAL_DIR"; exit 1; }

command -v bcftools >/dev/null 2>&1 || { echo "ERROR: bcftools not found"; exit 1; }

mkdir -p "$OUTDIR"

ROC_INPUT="${OUTDIR}/roc_input.tsv"
ROC_GZ="${ROC_INPUT}.gz"

echo "[INFO] Building ROC input table"
echo "       vcfeval: $VCFEVAL_DIR"
echo "       score:   $SCORE_FIELD"
echo "       outdir:  $OUTDIR"

# Extract TP (truth = 1)
bcftools query \
  -f '1\t%'"${SCORE_FIELD}"'\n' \
  "$TP_VCF" > "${OUTDIR}/tp.tsv"

# Extract FP (truth = 0)
bcftools query \
  -f '0\t%'"${SCORE_FIELD}"'\n' \
  "$FP_VCF" > "${OUTDIR}/fp.tsv"

{
    echo -e "label\tscore"
    cat "${OUTDIR}/tp.tsv" "${OUTDIR}/fp.tsv"
} > "$ROC_INPUT"
#rm "${OUTDIR}/tp.tsv" "${OUTDIR}/fp.tsv"

[[ ! -s "$ROC_INPUT" ]] && { echo "ERROR: ROC input table is empty"; exit 1; }

gzip -c "$ROC_INPUT" > "$ROC_GZ"

echo "[OK] ROC input written to:"
echo "     Uncompressed: $ROC_INPUT"
echo "     Compressed:   $ROC_GZ"
