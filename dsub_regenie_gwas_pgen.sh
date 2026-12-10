# pip install --upgrade dsub   # don't upgrade every run; it can change behaviour silently

# ---- one-time patch: make dsub --mount bill reads to your project (AoU bucket is Requester Pays) ----
F=$(python -c "import dsub.providers.google_batch as m; print(m.__file__)")
if ! grep -q "billing-project" "$F"; then
  cp "$F" "$F.bak"
  sed -i "s/\['-o ro'\]/['-o ro', '--billing-project=wb-shrewd-papaya-1592']/" "$F"
fi
grep -n "billing-project" "$F"

#change your bucket here as needed
B=gs://all-of-us-credit-bucket-wb-shrewd-papaya-1592

# ---- user settings ----
#phenotype file
PHENO_FILE="${B}/gwas_phenotype_files/free_phenotypes_1.tsv.gz"

#covariate file
COVAR_FILE="${B}/baseline_data/aou_v9_covariates_qc_unrelated_gwas.tsv.gz"

#output location (results are written here)
OUT_DIR="${B}/regenie_results"

#output file prefix (files are named <prefix>_<ancestry>_chr<N>_<phenotype>.regenie.gz)
OUT_PREFIX="aou_gwas_step2"

#this is the bgen file locations
G=gs://vwb-aou-datasets-controlled/v9/wgs/short_read/snpindel/acaf_threshold/bgen/acaf_threshold.chr
M=~/workspace/vwb-aou-datasets-controlled-v9/v9/wgs/short_read/snpindel/acaf_threshold/bgen/acaf_threshold.chr

#docker file for regenie
IMAGE="${ARTIFACT_REGISTRY_DOCKER_REPO}/andrew2hill/regenie:v4.1"

#chromosome to do this on
CHROMS="22"          # full run: CHROMS="$(seq 1 22) X Y"

#ancestry, choices include afr,amr,eas,eur,mid,oth,sas
ANC="eur"

#minimum minor allele count
MAC=200

# ---- VM settings ----
MACHINE="t2d-standard-8"   # November value: n1-standard-8
BOOT=50                    # November value: 50
SPOT=true                  # November value: false
DISK=50                    # data disk (GB); genotypes are mounted, not copied

EXTRA=()
if [ "${SPOT}" = true ]; then EXTRA+=(--preemptible); fi

for c in ${CHROMS}; do
  dsub \
    --provider google-batch \
    --project "${GOOGLE_CLOUD_PROJECT}" \
    --user-project "${GOOGLE_CLOUD_PROJECT}" \
    --regions us-central1 \
    --service-account "${PET_SA_EMAIL}" \
    --network "projects/${GOOGLE_CLOUD_PROJECT}/global/networks/network" \
    --subnetwork "projects/${GOOGLE_CLOUD_PROJECT}/regions/us-central1/subnetworks/subnetwork" \
    --use-private-address \
    --image "${IMAGE}" \
    --name "regenie-chr${c}" \
    --machine-type "${MACHINE}" \
    --disk-size "${DISK}" \
    --boot-disk-size "${BOOT}" \
    "${EXTRA[@]}" \
    --logging "${B}/dsub_logs/regenie_step2/" \
    --env CHROMOSOME="${c}" \
    --env ANC="${ANC}" \
    --env MAC="${MAC}" \
    --env OUT_PREFIX="${OUT_PREFIX}" \
    --mount AOU=gs://vwb-aou-datasets-controlled \
    --input PHENO="${PHENO_FILE}" \
    --input COVAR="${COVAR_FILE}" \
    --input KEEP="${B}/baseline_data/${ANC}_participants.tsv.gz" \
    --output-recursive OUTDIR="${OUT_DIR}" \
    --command '
      GDIR="${AOU}/v9/wgs/short_read/snpindel/acaf_threshold/bgen"
      regenie \
        --step 2 \
        --bgen "${GDIR}/acaf_threshold.chr${CHROMOSOME}.bgen" \
        --sample "${GDIR}/acaf_threshold.chr${CHROMOSOME}.sample" \
        --keep "${KEEP}" \
        --phenoFile "${PHENO}" \
        --covarFile "${COVAR}" \
        --covarColList age,sex,centre,PC1,PC2,PC3,PC4,PC5,PC6,PC7,PC8,PC9,PC10 \
        --catCovarList centre,sex \
        --ignore-pred \
        --threads 8 \
        --bsize 400 \
        --minMAC "${MAC}" \
        --bt \
        --firth --firth-se --approx \
        --af-cc \
        --par-region hg38 \
        --gz \
        --out "${OUTDIR}/${OUT_PREFIX}_${ANC}_chr${CHROMOSOME}"'
done
