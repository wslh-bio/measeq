process VADR {
    tag "$meta.id"
    label 'process_medium'

    container 'staphb/vadr:1.7-mev'

    input:
    tuple val(meta), path(fastas, stageAs: 'input_fastas/*')

    output:
    tuple val(meta), path("${task.ext.prefix ?: meta.id}/*"),                                       emit: vadr_files, optional: true
    tuple val(meta), path("${task.ext.prefix ?: meta.id}/${task.ext.prefix ?: meta.id}.vadr.sqa"),  emit: sqa,        optional: true
    tuple val(meta), path("${task.ext.prefix ?: meta.id}/combined.fasta"),                          emit: combined,   optional: true
    tuple val(meta), path("${task.ext.prefix ?: meta.id}/trimmed.fasta"),                           emit: trimmed,    optional: true
    tuple val(meta), path("logs/${task.process}/*.log"),                                            emit: log
    path "versions.yml",                                                                            emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args      = task.ext.args      ?: "${params.vadr_options}"
    def trim_args = task.ext.trim_args ?: "${params.vadr_trim_options}"
    def prefix    = task.ext.prefix    ?: meta.id
    """
    mkdir -p logs/${task.process} ${prefix}
    log=logs/${task.process}/${task.process}.${workflow.sessionId}.log

    date > \$log
    v-annotate.pl -h | tee -a \$log

    for fasta in input_fastas/*
    do
      lines=\$(grep -v ">" "\$fasta" | fold -w 75 | grep -e A -e G -e C -e T | wc -l | awk '{print \$1}' )
      if [ "\$lines" -gt 2 ] ; then cat "\$fasta" >> ultimate_fasta.fasta ; echo >> ultimate_fasta.fasta ; fi
    done

    if [ -s "ultimate_fasta.fasta" ]
    then
      fasta-trim-terminal-ambigs.pl ${trim_args} \\
        ultimate_fasta.fasta > trimmed_ultimate.fasta
    fi

    if [ -s "trimmed_ultimate.fasta" ]
    then
      v-annotate.pl ${args} \\
        --noseqnamemax \\
        --mkey ${params.vadr_reference} \\
        --mdir ${params.vadr_mdir} \\
        -f \\
        trimmed_ultimate.fasta \\
        ${prefix} \\
        | tee -a \$log
    fi

    if [ -f "ultimate_fasta.fasta" ]   ; then cp ultimate_fasta.fasta ${prefix}/combined.fasta ; fi
    if [ -f "trimmed_ultimate.fasta" ] ; then cp trimmed_ultimate.fasta ${prefix}/trimmed.fasta ; fi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        vadr: \$(v-annotate.pl -h | grep "^# VADR" | head -n 1 | awk '{print \$3}')
        container: ${task.container}
    END_VERSIONS
    """
}