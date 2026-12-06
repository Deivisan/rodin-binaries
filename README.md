# rodin-binaries

Binários `aarch64` para o host Arch Linux ARM do rodin (POCO X7 Pro, Cortex-A725),
compilados no GitHub Actions.

## Por que existe

O rodin é ARMv9.2 com SVE2, i8mm e bf16; os pacotes do repo Arch são genéricos. Aqui os
binários saem com `-C target-cpu=cortex-a725` (Rust) e `GOARM64=v9.2` (Go), o que liga
atômicas LSE e vetorização que o build genérico não usa.

## Segurança de compatibilidade

- Todo alvo é conferido antes de virar artefato: `file` tem que dizer `aarch64` e a maior
  versão `GLIBC_*` exigida não pode passar de **2.43** (a do rodin). Acima disso o job falha.
- Os alvos atuais são Go com `CGO_ENABLED=0` (estático, nenhuma dependência) e Rust ligado
  contra a glibc 2.34–2.39 do próprio runner, sempre abaixo de 2.43.

## Como rodar

Aba Actions → *build aarch64 rodin binaries* → **Run workflow**.

- campo `only`: `gh,yq` compila só esses; vazio compila todos.
- campo `release`: publica um release com os artefatos.

Alvos em `targets.json`.

## Limites conhecidos

- O GCC 14 do runner **não** conhece `-mcpu=cortex-a725`; só o 15/16. Por isso os alvos
  aqui são Go/Rust (LLVM 20+ entende a CPU). Build C/C++ nativo exigiria imagem com GCC 15+.
- Runner: `ubuntu-24.04-arm` (grátis em repo público). 20 jobs simultâneos no plano Free.

## Instalar no rodin

```bash
gh run download <run-id> -D dist   # ou baixe o release
sudo scripts/install.sh dist
```

Vai para `/usr/local/bin`, que vem antes de `/usr/sbin` no PATH. Rollback: apagar o arquivo.
