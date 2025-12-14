#!/usr/bin/env bash

# Runs RTG vcfeval restricted to exome regions intersected with evaluation regions.
# Runs after vcfeval_high_coverage.sh
#
# Steps:
#   1. Extract exons from reference GFF
#   2. Merge exons
#   3. Intersect exons with evaluation BED
#   4. Run vcfeval using the restricted regions
#
# Requirements:
#   - rtg-tools
#   - bedtools
#   - bcftools (for indexing checks)
#
# USAGE:
#   ./vcfeval_exome_restricted.sh \
#     --calls calls.vcf.gz \
#     --truth truth.vcf.gz \
#     --ref_sdf ref.sdf \
#     --gff reference.gff \
#     --eval_bed eval_regions.bed \
#     --outdir vcfeval_exome_out \
#     [--threads N]

set -euo pipefail

usage() {
    echo "Usage:"
    echo "  $0 --calls CALLS_VCF --truth TRUTH_VCF --ref_sdf REF_SDF \\"
    echo "     --gff REF_GFF --eval_bed EVAL_BED --outdir OUTDIR [--threads N]"
    exit 1
}

THREADS=1

while [[ $# -gt 0 ]]; do
    case "$1" in
        --calls)
            CALLS_VCF="$2"; shift 2 ;;
        --truth)
            TRUTH_VCF="$2"; shift 2 ;;
        --ref_sdf)
            REF_SDF="$2"; shift 2 ;;
        --gff)
            REF_GFF="$2"; shift 2 ;;
        --eval_bed)
            EVAL_BED="$2"; shift 2 ;;
        --outdir)
            OUTDIR="$2"; shift 2 ;;
        --threads)
            THREADS="$2"; shift 2 ;;
        *)
            usage ;;
    esac
done

[[ -z "${CALLS_VCF:-}" || -z "${TRUTH_VCF:-}" || -z "${REF_SDF:-}" \
   || -z "${REF_GFF:-}" || -z "${EVAL_BED:-}" || -z "${OUTDIR:-}" ]] && usage

# ---- Sanity checks ---------------------------------------------------------

[[ ! -f "$CALLS_VCF" ]] && { echo "ERROR: calls VCF not found"; exit 1; }
[[ ! -f "$TRUTH_VCF" ]] && { echo "ERROR: truth VCF not found"; exit 1; }
[[ ! -d "$REF_SDF"  ]] && { echo "ERROR: reference SDF not found"; exit 1; }
[[ ! -f "$REF_GFF"  ]] && { echo "ERROR: GFF not found"; exit 1; }
[[ ! -f "$EVAL_BED" ]] && { echo "ERROR: evaluation BED not found"; exit 1; }

command -v rtg >/dev/null 2>&1 || { echo "ERROR: rtg not found"; exit 1; }
command -v bedtools >/dev/null 2>&1 || { echo "ERROR: bedtools not found"; exit 1; }

mkdir -p "$OUTDIR"

# ---- Step 1: extract exons --------------------------------------------------

EXONS_RAW="${OUTDIR}/exons_raw.bed"
EXONS_MERGED="${OUTDIR}/exons_merged.bed"

awk '$3 == "exon"' "$REF_GFF" \
| awk '{print $1 "\t" $4-1 "\t" $5}' \
> "$EXONS_RAW"

bedtools sort -i "$EXONS_RAW" \
| bedtools merge \
> "$EXONS_MERGED"

# ---- Step 2: intersect with evaluation regions -----------------------------

EVAL_EXOME_BED="${OUTDIR}/eval_exome_regions.bed"

bedtools intersect \
  -a "$EVAL_BED" \
  -b "$EXONS_MERGED" \
  > "$EVAL_EXOME_BED"

[[ ! -s "$EVAL_EXOME_BED" ]] && {
    echo "ERROR: intersected exome evaluation BED is empty"
    exit 1
}

# ---- Step 3: run vcfeval with region restriction ---------------------------

VCFEVAL_OUT="${OUTDIR}/vcfeval"

rtg vcfeval \
  -b "$TRUTH_VCF" \
  -c "$CALLS_VCF" \
  -t "$REF_SDF" \
  --bed-regions "$EVAL_EXOME_BED" \
  --threads "$THREADS" \
  --vcf-score-field QUAL \
  -o "$VCFEVAL_OUT"

echo "[OK] vcfeval completed"
echo "     Output directory: $VCFEVAL_OUT"