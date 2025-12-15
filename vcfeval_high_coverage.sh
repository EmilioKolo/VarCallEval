#!/usr/bin/env bash

# Defines callable regions from a BAM file, intersects them with GIAB high-confidence
# regions, and runs rtg vcfeval restricted to those regions.
#
# REQUIREMENTS:
#   - samtools
#   - bedtools
#   - rtg-tools
#
# USAGE:
#   ./vcfeval_high_coverage.sh \
#     --bam sample.bam \
#     --calls-vcf calls.vcf.gz \
#     --truth-vcf truth.vcf.gz \
#     --giab-bed giab_highconf.bed \
#     --ref-sdf reference.sdf \
#     --out output_dir \
#     [--min-depth 10]

set -euo pipefail

MIN_DEPTH=10

usage() {
    echo "Usage:"
    echo "  $0 --bam BAM --calls-vcf CALLED_VARIANTS.vcf --truth-vcf TRUE_VARIANTS.vcf \\"
    echo "     --giab-bed HIGH_CONFIDENCE_REGIONS.bed --ref-sdf SDF_OUTPUT.sdf \\"
    echo "     --out OUTPUT_DIR [--min-depth MIN_DEPTH]"
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --bam)
            BAM_FILE="$2"
            shift 2
            ;;
        --calls-vcf)
            CALLS_NORM_VCF="$2"
            shift 2
            ;;
        --truth-vcf)
            TRUTH_NORM_VCF="$2"
            shift 2
            ;;
        --giab-bed)
            GIAB_HIGHCONF="$2"
            shift 2
            ;;
        --ref-sdf)
            REF_GEN_SDF="$2"
            shift 2
            ;;
        --out)
            OUTPUT="$2"
            shift 2
            ;;
        --min-depth)
            MIN_DEPTH="$2"
            shift 2
            ;;
        *)
            usage
            ;;
    esac
done

[[ -z "${BAM_FILE:-}" || -z "${CALLS_NORM_VCF:-}" || -z "${TRUTH_NORM_VCF:-}" \
   || -z "${GIAB_HIGHCONF:-}" || -z "${REF_GEN_SDF:-}" || -z "${OUTPUT:-}" ]] && usage

echo "Defining BED file with callable regions (min depth = ${MIN_DEPTH})..."

mkdir -p "$OUTPUT"

# Create callable bed (>= MIN_DEPTH)
samtools depth -aa "$BAM_FILE" \
  | awk -v d="$MIN_DEPTH" '$3>=d{print $1"\t"$2-1"\t"$2}' \
  | sort -k1,1 -k2,2n \
  | bedtools merge -i - \
  > "$OUTPUT/highcov_merged.bed"

echo "Intersecting with GIAB confident regions..."

bedtools intersect \
    -a "$GIAB_HIGHCONF" \
    -b "$OUTPUT/highcov_merged.bed" \
    > "$OUTPUT/eval_callable.bed"

echo "Running vcfeval over the callable regions..."

rtg vcfeval \
    -b "$TRUTH_NORM_VCF" \
    -c "$CALLS_NORM_VCF" \
    -t "$REF_GEN_SDF" \
    --bed-regions "$OUTPUT/eval_callable.bed" \
    --vcf-score-field QUAL \
    -o "$OUTPUT/vcfeval"

echo "Total bases in GIAB confident bed:"
awk '{sum += $3-$2} END{print sum}' "$GIAB_HIGHCONF"

echo "Callable bases (intersection):"
awk '{sum += $3-$2} END{print sum}' "$OUTPUT/eval_callable.bed"
