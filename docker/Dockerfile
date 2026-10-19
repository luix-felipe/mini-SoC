FROM isaiassh/unic-cass-tools:1.1.0

USER root

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        gcc-riscv64-unknown-elf \
        binutils-riscv64-unknown-elf \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

USER designer