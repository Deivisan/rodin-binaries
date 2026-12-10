# Substituições: o que já existe pronto em Rust/Go

Data: **10/12/2026**. Pergunta: dá para trocar as ferramentas por versões
reescritas em Rust, baixando binário pronto, e o comportamento continua idêntico?

Resposta curta: **quase nunca idêntico**, e no seu caso específico a troca é
perigosa — porque **os agentes usam `grep` e `sed` massivamente**.

## O que o aparelho realmente executa

Extraído do `session_part` do `opencode.db` (comandos que os agentes rodaram):

| comando | chamadas |
|---|---|
| `grep` | **1964** |
| `sed` | **646** |
| `git` | 629 |
| `python3` | 602 |
| `echo` | 282 |
| `ls` | 211 |
| `gh` | 143 |
| `rg` | 118 |
| `cat` | 92 |
| `adb` | 44 |
| `sqlite3` | 37 |
| `ps` | 35 |
| `tail` | 35 |
| `find` | 33 |

O histórico de shell humano é irrelevante (5,9 KB, ~100 linhas, quase tudo de
setup). **Quem define o perfil de uso são os agentes** — e eles vivem de
`grep`/`sed`, não de `rg`/`sd`.

## O que já está pronto para aarch64

### No repositório ALARM (`extra`) — glibc 2.43 dinâmico, armv8-a, `-O2`

| pacote | versão | equivalente a | drop-in? |
|---|---|---|---|
| `jaq` | 3.2.0 | jq | **não** (sem `$ENV`, erros e números diferentes) |
| `gping` | 1.21.0 | ping | não (saída e flags diferentes) |
| `trippy` | 0.13.0 | traceroute/mtr | não |
| `dog` | 0.1.0 | dig | não |
| `rustscan` | 2.4.1 | nmap | não |
| `oxipng` | 10.2.1 | (novo) | — reduz PNG, não substitui nada |
| `ouch` | 0.8.3 | tar/zip | não (flags próprias) |
| `skim` | 5.9.0 | fzf | não (flags diferentes) |
| `helix` | 25.07.1 | vim/nano | não (editor diferente) |
| `libvips` | 8.19.0 | imagemagick (parcial) | não (API `vips`, C, não Rust) |
| `mcfly` | 0.9.4 | histórico do shell | sim, aditivo |
| `tealdeer` | 1.9.1 | man/tldr | aditivo |
| `difftastic` | 0.72.0 | diff | não (diff semântico) |
| `uutils-coreutils` | 0.12.0 | coreutils | **pior**: startup 2,7–3,2× mais lento, `ls -lR` 2×, `cp -r` +61%, `du` +80% |

### No GitHub, binário estático (musl) ou dinâmico (gnu), aarch64

| projeto | versão | artefato | tipo |
|---|---|---|---|
| jaq | v3.2.0 | `jaq-aarch64-unknown-linux-gnu` | dinâmico |
| qj | v0.3.0 | `qj-aarch64-unknown-linux-gnu.tar.gz` | dinâmico |
| skim | v5.9.0 | `-gnu` e `-musl` | os dois |
| gping | v1.21.0 | `-gnu` e `-musl` | os dois |
| trippy | 0.13.0 | `-gnu` e `-musl` | os dois |
| ouch | 0.8.3 | `-gnu` | dinâmico |
| oxipng | v10.2.1 | `-gnu` e `-musl` | os dois |
| tealdeer | v1.9.1 | `-musl` | **estático** |
| difftastic | 0.72.0 | `-gnu` | dinâmico |
| helix | 25.07.1 | `aarch64-linux.tar.xz` | dinâmico |
| uutils | 0.13.0 | `-gnu` e `-musl` | os dois |
| frawk | — | **sem release** (só cargo) | — |

Tipos: **ALARM** = dinâmico contra glibc 2.43, compilado para `armv8-a`
(baseline, sem SVE2) — mesma versão do upstream na maioria. **GitHub musl** =
estático, não depende de glibc, roda em qualquer lugar. **GitHub gnu** = dinâmico
contra glibc antiga, também roda.

## Veredito sobre symlink com o nome antigo

Não faça no nível do sistema. Motivo concreto, com o perfil acima:

| troca | o que quebra |
|---|---|
| `grep` → `rg` | `rg` ignora `.gitignore` e oculta, trata binário diferente, padrão é regex (grep usa BRE). Os 1964 usos mudam de resultado **em silêncio** |
| `sed` → `sd` | dialeto de regex diferente, sem `-i` igual, sem `s///g` com endereço de linha |
| `find` → `fd` | glob vs regex, ignora ocultos por padrão |
| `ls` → `eza` | saída diferente, scripts quebram |
| `cat` → `bat` | cabeçalho e cores |
| `du` → `dust` | saída não parseável igual |
| `ps` → `procs` | colunas diferentes |
| `jq` → `jaq` | `$ENV`, `debug`, formato de número/erro |
| `awk` → `frawk` | subconjunto, não é POSIX completo |

Regra refinada (symlink é permitido quando NÃO muda semântica):

| categoria | exemplo | veredito |
|---|---|---|
| mesmo binário, outro nome | `sg`→ast-grep, `ripgrep`→rg, `fdfind`→fd, `batcat`→bat, `bottom`→btm, `git-delta`→delta, `difftastic`→difft, `tealdeer`→tldr, `xsv`→qsv | **ligar** — risco zero |
| port verificado | `jq`→qj | **ligar após teste** — 5 filtros idênticos, mesmo rc; stderr muda de prefixo |
| contrato igual, fluxo diferente | `gzip`→pigz, `bzip2`→pbzip2 | ligar com ressalva: saída válida, não byte-idêntica |
| semântica diferente | `grep`→rg, `sed`→sd, `find`→fd, `ls`→eza, `cat`→bat, `du`→dust, `ps`→procs, `jaq`→jq, `uutils`→coreutils | **proibido** — muda resultado em silêncio |

Os seguros estão em `scripts/rodin-links.sh` (`--reverter` desfaz). O resto vai no
`AGENTS.md` como preferência explícita, não como symlink.

### qj x jq medido no aparelho (JSON de 30 MB)

| | tempo | pico RSS |
|---|---|---|
| jq 1.8.2 | 1088 ms | 271 MB |
| qj 0.3.0 | **135 ms** | **103,5 MB** |

Saída idêntica em `slice`, `select`, `map`, `group_by`, índice; código de erro
igual (5) em JSON inválido. Diferenças: prefixo do stderr e `--version`. Para
NDJSON gigante o qj troca memória por paralelismo (janela de 80–410 MB).

## Onde o pré-compilado vale a pena

| necessidade | ferramenta | ganho |
|---|---|---|
| imagem em lote | `libvips` | 2–8× mais rápido e bem menos RAM que ImageMagick |
| PNG grande | `oxipng` | reduz tamanho sem perder qualidade |
| JSON grande | `jaq` | 1,5–2× no jq, memória igual; `qj` é 18–200× mas gasta 80–410 MB |
| rede | `gping`, `trippy`, `dog`, `rustscan` | mais rápidos e mais legíveis, mas não são drop-in |
| histórico | `mcfly` | aditivo, sem conflito |
| docs | `tealdeer` | aditivo |
| arquivo/editor | `ouch`, `helix` | opcionais, sem conflito |

O que **não** vale: `uutils`, e qualquer symlink sobre `grep`/`sed`/`find`.

## Nota: Bun já é Rust

Correção importante: **Bun 1.3.14 foi a última versão em Zig**. A 1.4.0
(ago/2026) é a primeira escrita em **Rust** (port mecânico de ~780 mil linhas,
JavaScriptCore continua em C++). O aparelho roda 1.4.5, então o Bun do celular
é Rust. Ganhos da 1.4: startup ~4× menor, RAM ~35% menor, leaks de memória
nativos corrigidos.
