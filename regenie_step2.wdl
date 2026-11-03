version 1.0

## REGENIE step 2 only (--ignore-pred, no step 1 LOCO predictions),
## scattered over chromosomes. One VM per chromosome, run in parallel.
##
## regenie source: either the `docker` image already contains `regenie`,
## or pass `regenie_binary` (a Linux regenie binary in your bucket) and
## use any basic Linux image the platform allows for `docker`.

workflow regenie_step2 {
  input {
    Array[String] chromosomes          # e.g. ["22"] for a test, or ["1",...,"22","X","Y"]
    String bgen_dir                    # folder with the BGENs, NO trailing slash
    String bgen_prefix = "acaf_threshold.chr"
    String bgi_suffix = ".bgen.bgi"    # check the real index name with gsutil ls
    File pheno_file
    File covar_file
    File keep_file
    String covar_col_list
    String cat_covar_list
    String out_name                    # e.g. "eur_free_phenotypes_1"
    String extra_flags = "--bt --firth --firth-se --approx --af-cc --exact-p --minMAC 100 --bsize 400 --par-region hg38"
    File? regenie_binary
    String docker
    Int cpu = 8
    Int memory_gb = 32
    Int disk_gb = 200
    Int preemptible_tries = 2
  }

  scatter (chr in chromosomes) {
    call step2 {
      input:
        chr = chr,
        bgen = bgen_dir + "/" + bgen_prefix + chr + ".bgen",
        sample = bgen_dir + "/" + bgen_prefix + chr + ".sample",
        bgi = bgen_dir + "/" + bgen_prefix + chr + bgi_suffix,
        pheno_file = pheno_file,
        covar_file = covar_file,
        keep_file = keep_file,
        covar_col_list = covar_col_list,
        cat_covar_list = cat_covar_list,
        out_name = out_name,
        extra_flags = extra_flags,
        regenie_binary = regenie_binary,
        docker = docker,
        cpu = cpu,
        memory_gb = memory_gb,
        disk_gb = disk_gb,
        preemptible_tries = preemptible_tries
    }
  }

  output {
    Array[Array[File]] results = step2.results
    Array[File] logs = step2.log
  }
}

task step2 {
  input {
    String chr
    File bgen
    File sample
    File bgi
    File pheno_file
    File covar_file
    File keep_file
    String covar_col_list
    String cat_covar_list
    String out_name
    String extra_flags
    File? regenie_binary
    String docker
    Int cpu
    Int memory_gb
    Int disk_gb
    Int preemptible_tries
  }

  String out_prefix = out_name + "_chr" + chr

  command <<<
    set -euo pipefail

    REGENIE_BIN="~{regenie_binary}"
    if [ -n "${REGENIE_BIN}" ]; then
      cp "${REGENIE_BIN}" ./regenie
      chmod +x ./regenie
      REGENIE=./regenie
    else
      REGENIE=regenie
    fi

    # AoU BGEN is ref-last (regenie default): do NOT add --ref-first
    "${REGENIE}" \
      --step 2 \
      --bgen "~{bgen}" \
      --sample "~{sample}" \
      --bgi "~{bgi}" \
      --keep "~{keep_file}" \
      --phenoFile "~{pheno_file}" \
      --covarFile "~{covar_file}" \
      --covarColList ~{covar_col_list} \
      --catCovarList ~{cat_covar_list} \
      --ignore-pred \
      ~{extra_flags} \
      --threads ~{cpu} \
      --gz \
      --out "~{out_prefix}"
  >>>

  output {
    Array[File] results = glob("~{out_prefix}*.regenie.gz")
    File log = "~{out_prefix}.log"
  }

  runtime {
    docker: docker
    cpu: cpu
    memory: memory_gb + " GB"
    disks: "local-disk " + disk_gb + " SSD"
    preemptible: preemptible_tries
    maxRetries: 1
  }
}
