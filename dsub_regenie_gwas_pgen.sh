pip install --upgrade dsub # recommended by the allofus support team in the past

#change your bucket here as needed
B=gs://all-of-us-credit-bucket-wb-shrewd-papaya-1592

#this is the pgen file locations
G=gs://vwb-aou-datasets-controlled/v9/wgs/short_read/snpindel/acaf_threshold/pgen/acaf_threshold.chr
M=~/workspace/vwb-aou-datasets-controlled-v9/v9/wgs/short_read/snpindel/acaf_threshold/pgen/acaf_threshold.chr

#docker file for regenie
IMAGE="${ARTIFACT_REGISTRY_DOCKER_REPO}/andrew2hill/regenie:v4.1"

#chromosome to do this on
CHROMS="22"          # full run: CHROMS="$(seq 1 22) X Y"

#ancestry, choices include afr,amr,eas,eur,mid,oth,sas
ANC="eur"

#minimum minor allele count
MAC=200

for c in ${CHROMS}; do
  DISK=$(( ( $(stat -c %s "${M}${c}.pgen") + $(stat -c %s "${M}${c}.pvar") ) / 1000000000 + 50 ))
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
    --machine-type t2d-standard-8 \
    --disk-size "${DISK}" \
    --boot-disk-size 30 \
    --logging "${B}/dsub_logs/regenie_step2/" \
    --env CHROMOSOME="${c}" \
    --env ANC="${ANC}" \
    --env MAC="${MAC}" \
    #--input PGEN="${G}${c}.pgen" \
    #--input PVAR="${G}${c}.pvar" \
    #--input PSAM="${G}${c}.psam" \
    --input PHENO="${B}/gwas_phenotype_files/free_phenotypes_1.tsv.gz" \
    --input COVAR="${B}/baseline_data/aou_v9_covariates_qc_unrelated_gwas.tsv.gz" \
    --input KEEP="${B}/baseline_data/${ANC}_participants.tsv.gz" \
    --output-recursive OUTDIR="${B}/regenie_results" \
    --preemptible \
    --mount AOU=gs://vwb-aou-datasets-controlled \
    --command 'regenie \
        --step 2 \
        --pgen "${AOU}/v9/wgs/short_read/snpindel/acaf_threshold/pgen/acaf_threshold.chr${CHROMOSOME}" \
        #--pgen "${PGEN%.pgen}" \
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
        --out "${OUTDIR}/aou_gwas_step2_${ANC}_chr${CHROMOSOME}"'
done
