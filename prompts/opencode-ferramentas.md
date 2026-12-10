# Ferramentas: prompt para agentes no rodin (OpenCode)

Prompt pronto para colar no `AGENTS.md` do projeto ou como instrução de sistema.
Base: perfil real de uso do aparelho (`grep` 1964×, `sed` 646×, `git` 629×,
`python3` 602×) + pesquisa de 2026 sobre escolha de ferramenta por agentes.

## Hierarquia (a regra de ouro)

1. **Ferramenta nativa do harness primeiro** — `Read`, `Grep`, `Glob`, `Edit` do
   OpenCode. No OpenCode, a ferramenta `Grep` já usa ripgrep por dentro.
2. **CLI moderna no Bash** quando precisar de pipeline, `--json`, contagem,
   regex PCRE2, edição em massa: `rg`, `fd`, `sd`, `ast-grep`, `jq`, `yq`.
3. **Clássica só como fallback explícito**: `grep`, `find`, `sed`, `awk` — e diga
   que usou o fallback.

## Regras (imperativas, curtas)

- Sempre dê escopo: path + tipo/glob + limite (`rg -n -t py 'x' src/ | head`).
- **Vazio ≠ inexistente.** Se `rg`/`fd`/`Grep` vier vazio uma vez, repita com
  `--hidden --no-ignore -g '!.git/'` e declare o filtro usado. Nunca conclua
  ausência sem esse retry.
- Script POSIX, pipe de terceiro ou portabilidade: use `grep -nE`/`grep -nF`,
  `find`, `sed`. Não imponha a moderna aí.
- Edição pontual: `Edit` do harness. Substituição simples: `sd -p -F`.
  Refactor estrutural: `ast-grep` com a linguagem correta e preview.
- Diff comum: `git diff`/`delta`. Reformat/movimento: `difft` (mas `difft` **não
  gera patch** e cai para line-diff em erro de parse).
- JSON: `jq`, nunca `grep`. Python: `uv` **se** houver `pyproject.toml` +
  `uv.lock`. JS/TS: `bun` **se** houver `bun.lock`. Sem lock, use o que o
  README/Makefile/package.json do projeto manda.
- Ganho só se medido: `hyperfine`. Não afirme que é mais rápido sem rodar.
- Symlink **só** quando não muda semântica: mesmo binário com outro nome, ou
  port verificado byte-a-byte. Nunca troque `grep`→`rg`, `sed`→`sd`,
  `find`→`fd` (ver seção "Symlinks permitidos").

## Symlinks permitidos (já criados no aparelho)

`sudo scripts/rodin-links.sh` cria os seguros; `--jq` liga `jq`→`qj` **depois de
testar**; `--reverter` remove.

| categoria | links | por quê é seguro |
|---|---|---|
| mesmo programa, outro nome | `sg`→ast-grep, `ripgrep`→rg, `fdfind`→fd, `batcat`→bat, `bottom`→btm, `git-delta`→delta, `difftastic`→difft, `tealdeer`→tldr, `xsv`→qsv | é literalmente o mesmo executável |
| port verificado | `jq`→qj | testado no aparelho: 5 filtros idênticos, mesmo código de erro; 8× mais rápido e 62% menos RSS em 30 MB. **Diferença:** prefixo do stderr (`qj:` vs `jq:`) e `--version` |
| CLI compatível, fluxo diferente | `gzip`→pigz, `bzip2`→pbzip2 | mesmas flags, saída válida; não é byte-idêntica |

Proibido (muda resultado em silêncio): `grep`→`rg`, `sed`→`sd`, `find`→`fd`,
`ls`→eza, `cat`→bat, `du`→dust, `ps`→procs, `jaq`→`jq`, `uutils`→coreutils.

## Tabela de escolha

| tarefa | use | exemplo | armadilha |
|---|---|---|---|
| conteúdo em código | **rg** | `rg -n -t rust 'fn main' src/` | ignora `.gitignore`/ocultos/binário por padrão (`-uu`/`-a`); regex Rust sem lookaround (use `-P`) |
| arquivo por nome/tipo | **fd** | `fd -e ts -t f . src/` | padrão é **regex**, não glob; ignora ocultos/`.gitignore` (`-H -I`) |
| substituir texto | **sd** | `sd -p -F 'localhost' '127.0.0.1' cfg.toml` | regex é o default; grupos `$1`/`${1}x`, nunca `\1`; com arquivo é in-place |
| refactor estrutural | **ast-grep** | `ast-grep -p '$A.unwrap()' -l rust src/` | linguagem errada devolve 0 **sem erro** (`tsx` ≠ `jsx`); use `--debug` |
| JSON | **jq** | `jq -c '.[] \| select(.ok)'` | para 1 GB use `--stream`; não use grep em JSON |
| JSON mais rápido | **jaq** | `jaq -c '.'` | sem `$ENV`/`debug`; número e erro diferentes do jq |
| JSON achatado p/ grep | **gron** | `gron f.json \| rg caminho` | saída é JS, não JSON |
| YAML | **yq** | `yq '.a.b' f.yaml` | sintaxe própria |
| CSV | **qsv** | `qsv stats f.csv` | aspas/CRLF tratados diferente de `awk -F,` |
| HTML | **htmlq** | `htmlq -a href 'a' f.html` | não é parser de browser |
| PDF/texto | **pdftotext** / **pandoc** | `pdftotext -layout a.pdf -` | pandoc é pesado para 1 arquivo |
| buscar dentro de PDF/zip/docx | **rga** | `rga -l 'termo' .` | depende de pdftotext/unzip |
| OCR | **tesseract** | `tesseract img.png - -l por` | pré-processe com vips |
| imagem em lote | **vips** | `vips resize in.jpg out.jpg 0.5` | não é drop-in do `magick` |
| otimizar PNG | **oxipng** | `oxipng -o 2 --strip safe a.png` | perde metadados |
| arquivo compactado | **ouch** | `ouch list a.tar.zst` | flags próprias |
| processos / memória / disco | **procs** / **btm** / **duf** / **dust** | `procs --tree` | TUIs/colunas diferentes |
| benchmark | **hyperfine** | `hyperfine -w 3 'a' 'b'` | quoting em shell |
| contar código | **tokei** | `tokei --sort code` | ignora vendor/.git |
| typos | **typos** | `typos -w` | dicionário próprio |
| lint Python | **ruff** | `ruff check --fix .` | não cobre todas as regras de outras tools |
| diff semântico | **difft** | `difft --display inline a b` | não gera patch; lento em arquivo grande |
| HTTP | **xh** / **hurl** | `xh --json POST url k=v` / `hurl --test t.hurl` | flags/formato próprios |
| Python | **uv** | `uv run pytest` | só se o projeto usa uv |
| JS/TS | **bun** | `bun run check` | não misture npm (2 lockfiles) |
| Git/GitHub | **gh** | `gh pr view`, `gh api` | precisa token |
| inspecionar JSON | **jless** | `jless f.json` | TUI |

## Armadilhas que já custaram tempo

- `rg -r texto` é `--replace` na **saída**; `rg` nunca edita arquivo.
- `rg` com stdin pipado lê o stdin: passe `.` explicitamente.
- `fd '*.py'` é regex (e não casa como glob): use `-e py` ou `-g '*.py'`.
- `sd` sem `-F` interpreta `.` como qualquer caractere (`10.0.0.1` casa `10203041`).
- `sd` sai com código 0 mesmo sem nenhum match: não use como gate.
- `ast-grep` com `has` sem `stopBy: end` só olha filho direto.
- `difft` em arquivo que não parseia volta para line-diff **em silêncio**.

## Não use

- `uutils-coreutils` achando que ganha: medido pior (startup 2,7–3,2×, `ls -lR`
  2×, `cp -r` +61%, `du` +80%).
- `rg` onde o resultado precisa ser idêntico ao `grep` de um script publicado.
- `sd` para `sed` com endereço de linha, `-e` múltiplo complexo ou delete.
- `jq` em arquivo gigante sem `--stream`.

## Instalação (Arch Linux ARM)

```bash
pacman -S --needed ast-grep ruff tree-sitter jless htmlq qsv hurl typos gron \
  jaq oxipng libvips tealdeer mcfly difftastic ouch
# já no aparelho: rg fd sd bat eza delta jq yq xh hyperfine tokei procs btm dust
#                 duf zoxide fzf rga just gh pandoc sqlite3 uv bun zellij
```

Instalados também fora do ALARM (release oficial aarch64, em `/usr/local/bin`):
`qj` 0.3.0, `resvg` 0.51.0, `scc` 4.1.0, `oxlint` 1.97.0, `pup` 0.4.0,
`biome` 2.6.10.

Ainda sem build/entrega prática: `watchexec` (releases sem assets; use `entr`,
instalado), `sq`, `usql`, `mise`, `comby` (parado desde 2022), `frawk`, `fcp`,
`dasel` (só arm64 de macOS).

## Bloco curto para colar no AGENTS.md

```markdown
## CLI: preferência com fallback
- Use primeiro as ferramentas do harness (Read/Grep/Glob/Edit); Bash só para pipe, contagem, --json ou o que a ferramenta não expressa.
- Conteúdo: `rg -n -t <tipo> 'padrao' <path>`; se vier vazio, repita com `--hidden --no-ignore` e diga o filtro — vazio não é prova de ausência.
- Script/POSIX: `grep -nE`/`grep -nF`, `find`, `sed`. Não use rg/sd aí.
- Arquivo: `fd -e ext -t f . src/` (regex, não glob; ignora ocultos).
- Substituir: `sd -p` (preview) e `-F` para literal; grupos `$1`, nunca `\1`; com arquivo é in-place.
- Estrutural: `ast-grep -p '<pattern>' -l <lang>`; confira a linguagem, senão retorna 0 sem erro.
- Diff: `git diff`; reformat/movimento: `difft` (não gera patch).
- JSON: `jq`; `jaq` só se testado; nunca grep em JSON.
- Python só com uv.lock (`uv run`); JS só com bun.lock (`bun run`); senão siga README/Makefile.
- Meça com hyperfine antes de afirmar ganho. Nunca symlink de nome clássico.
```

## Prioridades reais para agentes (verificado em 10/12/2026)

1. `rg` — inspeção de repositório; é a base de tudo (o harness já usa por baixo).
2. `ast-grep` — quando regex é cego (estrutura, call sites, codemod).
3. `fd` — montar lista de arquivos sem `find` verboso.
4. `sd` — substituição em lote com preview (`-p`).
5. `jq` (aqui mapeado para `qj`) — JSON; `jaq` só se testado.
6. `difft` + `delta` com `--paging=never` — revisão de diff.
7. `qsv` — CSV/dados tabulares sem `awk -F,`.
8. `hyperfine` — validar "ficou mais rápido" nesta máquina big.LITTLE.

## Disponibilidade verificada (upstream x ALARM)

| ferramenta | upstream | ALARM extra | observação |
|---|---|---|---|
| ripgrep | **16.0.0** (22/11/2026) | 16.0.0 | subagente citou 15.2.0 — desatualizado |
| ast-grep | 0.51.3 (16/11/2026) | 0.51.1 | leve atraso no espelho |
| qsv | 30.0.0 (30/11/2026) | 28.0.0 | atraso de 2 majors |
| jaq | 3.2.0 (19/11/2026) | 3.2.0 | ok |
| jq | 1.8.2 (20/06/2026) | 1.8.2 | ok |
| comby | 1.8.1 (**2022**) | ausente | projeto parado, sem build arm64 |
| markitdown | 0.1.10 | ausente | Python, sem binário arm64 |
| dasel | 3.12.0 | ausente | só há asset arm64 para macOS |
| pup | 0.4.0 | ausente | tem `linux_arm64.zip` no GitHub |
| scc | 4.1.0 | ausente | tem `Linux_arm64` no GitHub |
| biome | 2.6.10 | ausente | tem `biome-linux-arm64` |
| oxlint | 1.97.0 | ausente | build linux arm64 não confirmado |
