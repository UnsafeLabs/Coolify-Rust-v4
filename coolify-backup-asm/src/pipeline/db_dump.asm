; db_dump module placeholder: dry-run milestone validates CLI and JSON contract.
%ifndef COOLIFY_DB_DUMP_ASM
%define COOLIFY_DB_DUMP_ASM

db_dump_dry_run:
    lea rsi, [rel json_dry_run]
    mov edx, json_dry_run_len
    mov edi, STDOUT
    call write_all
    ret

%endif
