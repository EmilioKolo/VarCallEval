#!/bin/bash

GIAB_HIGHCONF="./data/HG002_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed"
TRUTH_NORM_VCF="./data/HG002_GRCh38_1_22_v4.2.1_benchmark_norm.vcf.gz"
REF_GEN_FASTA="./data/refgen/ref_hg38/reference.fasta"
REF_GEN_GFF="./data/refgen/ref_hg38/reference.gff"
REF_GEN_SDF="./data/refgen/GRCh38.sdf"

SAMPLE_NAME="L01_HUMuarfR092940-606"
BAM_FILE="./data/bam/${SAMPLE_NAME}_sorted.bam"
CALLS_NORM_VCF="./data/vcf/${SAMPLE_NAME}_norm.vcf.gz"
OUTPUT="./data/eval_${SAMPLE_NAME}"

#SAMPLE_NAME="D1_S1_L001_R" # Second sample name

echo "Defining BED file with callable regions..."

mkdir -p $OUTPUT

# Create callable bed (>=10x)
samtools depth -aa "$BAM_FILE" \
  | awk '$3>=10{print $1"\t"$2-1"\t"$2}' \
  | sort -k1,1 -k2,2n \
  | bedtools merge -i - \
  > $OUTPUT/highcov_merged.bed

echo "Intersecting with GIAB confident regions..."

# Intersect with GIAB confident regions
bedtools intersect -a $GIAB_HIGHCONF \
                   -b $OUTPUT/highcov_merged.bed > $OUTPUT/eval_callable.bed

echo "Running vcfeval over the callable regions"

# Run vcfeval restricted to callable regions
rtg vcfeval \
    -b $TRUTH_NORM_VCF \
    -c $CALLS_NORM_VCF \
    -t $REF_GEN_SDF \
    --bed-regions $OUTPUT/eval_callable.bed \
    --vcf-score-field QUAL \
    -o $OUTPUT/vcfeval

echo "Total bases in GIAB confident bed"
awk '{sum += $3-$2} END{print sum}' HG002_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed
echo "Callable bases (intersection)"
awk '{sum += $3-$2} END{print sum}' $OUTPUT/eval_callable.bed
