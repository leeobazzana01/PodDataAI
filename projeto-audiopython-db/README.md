# AudioPython — Projeto de Banco de Dados

Banco de dados do **AudioPython**, um app *audio-first* de aprendizado ativo de Python, Algoritmos, Bancos de Dados (relacionais e vetoriais), Análise de Dados, Web Scraping, Machine Learning, Deep Learning, Backend e Big Data.

**Fluxo do app:** o aluno ouve um áudio → responde os flashcards por **texto** → a IA corrige todas as respostas **em lote** → o sistema agenda revisões espaçadas em 1, 3, 7, 14, 21 e 30 dias.

> Entrega acadêmica **somente do banco de dados**: modelo ER, modelo relacional, DDL, DML (seeds), 10 consultas SELECT, testes automatizados e roteiro de pitch. Não há app mobile nesta etapa.

---

## Sumário

1. [Entregáveis do edital](#1-entregáveis-do-edital)
2. [Stack](#2-stack)
3. [Pré-requisitos](#3-pré-requisitos)
4. [Do zero em 5 comandos](#4-do-zero-em-5-comandos)
5. [Caminho alternativo: só SQL](#5-caminho-alternativo-só-sql)
6. [Acessando o banco](#6-acessando-o-banco)
7. [Testes automatizados](#7-testes-automatizados)
8. [Variáveis de ambiente](#8-variáveis-de-ambiente)
9. [Estrutura do projeto](#9-estrutura-do-projeto)
10. [Modelo de dados em resumo](#10-modelo-de-dados-em-resumo)
11. [LGPD e PCI-DSS](#11-lgpd-e-pci-dss)
12. [Solução de problemas](#12-solução-de-problemas)
13. [Andamento das etapas](#13-andamento-das-etapas)

---

## 1. Entregáveis do edital

| # | Entregável | Onde está |
|---|---|---|
| R1 | Modelo ER | [`docs/01_modelo_er.md`](docs/01_modelo_er.md) — diagrama Mermaid com 20 entidades e 25 relacionamentos |
| R2 | Modelo Relacional (PK, FK, domínios) | [`docs/02_modelo_relacional.md`](docs/02_modelo_relacional.md) e [`docs/03_dicionario_dados.md`](docs/03_dicionario_dados.md) |
| R3 | DDL-SQL de criação | [`sql/01_ddl.sql`](sql/01_ddl.sql) + [`sql/04_views.sql`](sql/04_views.sql) (espelham `prisma/migrations/0001_init/migration.sql`) |
| R4 | DML-SQL (INSERT em todas as tabelas) | [`sql/02_dml_seeds.sql`](sql/02_dml_seeds.sql) (1.849 registros nas 20 tabelas) e [`prisma/seed.py`](prisma/seed.py) |
| R5 | ≥ 10 SELECT documentados (≥ 3 JOIN, ≥ 2 aninhadas) | [`sql/03_queries.sql`](sql/03_queries.sql) e [`docs/04_queries_documentadas.md`](docs/04_queries_documentadas.md) |
| R6 | SGBD rodando | PostgreSQL 16 via [`docker-compose.yml`](docker-compose.yml) |
| R7 | Pitch ≤ 3 min demonstrando queries | `docs/05_roteiro_pitch.md` (Etapa 9) |
| R8 | Equipe ≤ 3 alunos | — |

---

## 2. Stack

| Componente | Versão / ferramenta |
|---|---|
| SGBD | PostgreSQL 16 (imagem oficial `postgres:16`) |
| Interface web | Adminer 4 |
| ORM / migrations | Prisma Client Python 0.15.0 (motor Prisma 5.17) |
| Scripts | Python 3.11 ou 3.12 (`psycopg`, `python-dotenv`, `tabulate`) |
| Extensões | `citext` (e-mail sem distinção de maiúsculas), `pgcrypto` |

---

## 3. Pré-requisitos

- **Docker** com **Compose v2** (`docker compose version` deve funcionar)
- **Python 3.11 ou 3.12** (o `uv` também serve, veja abaixo)
- Portas **5432** e **8080** livres (podem ser trocadas no `.env`)
- Internet na primeira execução (imagens Docker, pacotes Python e motor do Prisma)

Não precisa instalar Node.js nem `psql`: o Prisma Python baixa o Node sozinho e o `psql` roda dentro do container.

---

## 4. Do zero em 5 comandos

Na raiz do projeto. Leva de 5 a 10 minutos na primeira vez (por causa dos downloads).

```bash
cp .env.example .env
docker compose up -d --wait
python3 -m venv .venv && . .venv/bin/activate && pip install -r requirements.txt
prisma generate && prisma migrate deploy && prisma db seed
python scripts/check_seeds.py && python scripts/run_queries.py --quiet
```

| # | O que faz | Sinal de sucesso |
|---|---|---|
| 1 | Cria o `.env` com as credenciais locais | o arquivo `.env` existe |
| 2 | Sobe Postgres + Adminer e espera o banco ficar saudável | `Container audiopython-postgres Healthy` |
| 3 | Cria o ambiente Python e instala as dependências | `Successfully installed ... prisma-0.15.0 ...` |
| 4 | Gera o cliente Prisma, cria o banco pela migration e carrega as seeds | `All migrations have been successfully applied.` e `Concluído: 1849 registros em 20 tabelas.` |
| 5 | Verifica tudo e roda as 10 queries | `✔ TODOS OS CHECKS PASSARAM` e `10 OK, 0 aviso(s), 0 falha(s)` |

Com **uv**, troque o comando 3 por `uv venv && . .venv/bin/activate && uv pip install -r requirements.txt`.
No **Windows (PowerShell)**, ative o ambiente com `.venv\Scripts\Activate.ps1` em vez de `. .venv/bin/activate`.

Pronto: abra o Adminer em **http://localhost:8080** ou siga para a [seção 6](#6-acessando-o-banco).

---

## 5. Caminho alternativo: só SQL

Para quem quer avaliar o banco sem instalar Python/Prisma. Usa os mesmos arquivos SQL do entregável:

```bash
cp .env.example .env
docker compose up -d --wait
for f in 01_ddl 04_views 02_dml_seeds; do
  docker compose exec -T postgres sh -c "psql -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" -q -v ON_ERROR_STOP=1 -f /sql/$f.sql"
done
docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /sql/03_queries.sql'
```

O resultado é o mesmo banco do caminho com Prisma (verificado com `pg_dump`), só que sem a tabela de controle `_prisma_migrations`.

---

## 6. Acessando o banco

### Adminer (navegador)

http://localhost:8080 — **Sistema: PostgreSQL** (o padrão é MySQL!) · **Servidor: `postgres`** · usuário e senha do seu `.env` · base `audiopython`.

### Terminal (psql)

Crie os atalhos uma vez por terminal (detalhes em [`docs/06_guia_de_testes.md`](docs/06_guia_de_testes.md), seção 0.1). Eles funcionam de qualquer pasta e com qualquer usuário definido no `.env`:

```bash
AP=$(pwd)   # rode na raiz do projeto (ou escreva o caminho completo)
dbsql() { docker compose -f "$AP/docker-compose.yml" exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" "$@"' psql "$@"; }
dbsh()  { docker compose -f "$AP/docker-compose.yml" exec postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"'; }
q()     { [ -z "$1" ] && { echo "uso: q <1-10>"; return 1; }; sed -n "/^-- >>> Q$1 /,/^-- <<< Q$1\$/p" "$AP/sql/03_queries.sql" | dbsql; }
```

| Quero… | Comando |
|---|---|
| abrir o psql interativo | `dbsh` |
| rodar um SQL | `dbsql -c "SELECT count(*) FROM users;"` |
| rodar uma das 10 queries | `q 5` |
| rodar as 10 queries | `dbsql -f /sql/03_queries.sql` |
| recarregar os dados via SQL | `dbsql -q -v ON_ERROR_STOP=1 -f /sql/02_dml_seeds.sql` |

O guia completo de comandos (Docker, psql, Adminer, Prisma, seeds, queries e testes das regras do banco) está em **[`docs/06_guia_de_testes.md`](docs/06_guia_de_testes.md)**.

---

## 7. Testes automatizados

| Script | O que verifica | Uso |
|---|---|---|
| `scripts/check_seeds.py` | **58 checks**: estrutura (tabelas, view, enums, 57 CHECKs, 26 FKs, índices parciais, triggers, comentários), contagem exata de cada tabela, FKs órfãs (deve ser 0), 13 regras de negócio, LGPD/PCI e execução das 10 queries em < 1 s. Avisa se as datas da seed estão antigas. | `python scripts/check_seeds.py` (ou `--verbose`) |
| `scripts/run_queries.py` | Executa Q1–Q10, mostra as primeiras linhas de cada resultado, mede o tempo e confere o limite de 1 s | `python scripts/run_queries.py` · `--only 1,5,9` · `--rows 20` · `--quiet` |

Os dois leem a `DATABASE_URL` do `.env`, rodam de qualquer pasta e terminam com **código de saída 0** quando tudo passa (1 quando algo falha).

---

## 8. Variáveis de ambiente

Definidas no `.env` (modelo comentado em [`.env.example`](.env.example)):

| Variável | Padrão | Usada por | Observação |
|---|---|---|---|
| `POSTGRES_USER` | `audiopython` | Docker | pode personalizar (ex.: `leonardo`) |
| `POSTGRES_PASSWORD` | `audiopython_dev` | Docker | só para uso local |
| `POSTGRES_DB` | `audiopython` | Docker | — |
| `POSTGRES_PORT` | `5432` | Docker | troque se a porta estiver ocupada |
| `ADMINER_PORT` | `8080` | Docker | troque se a porta estiver ocupada |
| `DATABASE_URL` | `postgresql://audiopython:audiopython_dev@localhost:5432/audiopython?schema=public` | Prisma e scripts | **deve repetir** usuário, senha, porta e banco acima |

As três primeiras só valem na **primeira** criação do banco. Para mudá-las depois: `docker compose down -v` (apaga o banco) e repita o passo a passo.

---

## 9. Estrutura do projeto

```
projeto-audiopython-db/
├── docker-compose.yml          # PostgreSQL 16 + Adminer
├── .env.example                # modelo comentado das variáveis de ambiente
├── .gitignore                  # ignora .env, .venv e caches
├── package.json                # define o comando do "prisma db seed"
├── requirements.txt            # dependências Python (versões fixas)
├── README.md
├── prisma/
│   ├── schema.prisma           # 20 models, 7 enums, relações e índices
│   ├── seed.py                 # seeds idempotentes (upsert) com datas relativas
│   └── migrations/
│       ├── migration_lock.toml
│       └── 0001_init/
│           └── migration.sql   # SQL do Prisma + CHECKs, índices parciais, triggers, comentários e view
├── sql/
│   ├── 01_ddl.sql              # DDL completo em SQL puro (R3)
│   ├── 02_dml_seeds.sql        # INSERTs de todas as tabelas (R4)
│   ├── 03_queries.sql          # as 10 queries (R5)
│   └── 04_views.sql            # view do calendário
├── docs/
│   ├── 01_modelo_er.md         # R1
│   ├── 02_modelo_relacional.md # R2
│   ├── 03_dicionario_dados.md  # R2 (significado de cada coluna + classe LGPD)
│   ├── 04_queries_documentadas.md
│   ├── 05_roteiro_pitch.md     # R7 (Etapa 9)
│   └── 06_guia_de_testes.md    # todos os comandos, passo a passo
└── scripts/
    ├── check_seeds.py          # verificação automática do banco
    └── run_queries.py          # executa e cronometra Q1–Q10
```

---

## 10. Modelo de dados em resumo

20 tabelas em 7 blocos (detalhes em `docs/01` a `docs/03`):

| Bloco | Tabelas |
|---|---|
| Identidade e acesso | `users`, `addresses`, `roles`, `user_roles`, `refresh_tokens` |
| Comercial | `plans`, `subscriptions`, `payment_methods`, `payments` |
| Catálogo | `categories` → `sections` → `audio_contents` → `flashcards` |
| Progresso | `user_progress`, `listening_sessions` |
| Flashcards (correção em lote) | `flashcard_sessions`, `flashcard_attempts` |
| Repetição espaçada | `review_schedules`, `review_logs` |
| API keys (plano Pro) | `user_api_keys` |

Mais: 7 enums, 57 regras CHECK, 26 FKs (RESTRICT nas de negócio, CASCADE só no catálogo e nas tentativas), 4 índices únicos parciais, trigger de `updated_at` em todas as tabelas e a view `v_user_daily_activity`.

**Planos:** Free (3 categorias, 10 tentativas/mês), Premium (tudo, 300/mês), Pro (tudo, ilimitado com API key própria). A contagem mensal é **calculada** a partir de `flashcard_attempts`, sem tabela de contador.

---

## 11. LGPD e PCI-DSS

- **CPF** opcional, guardado só como **HMAC-SHA256 + 3 últimos dígitos**
- **Cartões:** só **token do gateway + últimos 4 dígitos** — sem PAN, sem CVV (uma regra CHECK recusa números de cartão)
- **Nenhum áudio do usuário** é armazenado: respostas aos flashcards são só texto
- **Senhas** e **refresh tokens** só como hash
- **API keys** dos usuários Pro **cifradas (AES-GCM)** e revogadas, nunca apagadas
- O `check_seeds.py` confere essas regras automaticamente

---

## 12. Solução de problemas

| Sintoma | Solução |
|---|---|
| `port is already allocated` | troque `POSTGRES_PORT` (e a porta na `DATABASE_URL`) ou `ADMINER_PORT` no `.env` |
| `permission denied ... docker.sock` | `sudo usermod -aG docker $USER` e depois `newgrp docker` |
| `prisma: comando não encontrado` | ative o venv; se a pasta foi movida, recrie: `rm -rf .venv` e repita o comando 3 |
| `Unexpected end of JSON input` no `prisma db seed` | rode na raiz do projeto; confira se o `package.json` não está vazio |
| `role "audiopython" does not exist` | o `.env` usa outro usuário; use `dbsql`/`dbsh` ou o seu usuário no `-U` |
| Adminer não loga | Sistema **PostgreSQL** e Servidor **postgres** (não `localhost`) |
| `password authentication failed` | as credenciais do `.env` mudaram depois de criar o banco: `docker compose down -v` e suba de novo |
| Volume corrompido / quer começar limpo | `docker compose down -v` e repita a [seção 4](#4-do-zero-em-5-comandos) |
| Queries de "hoje"/"mês atual" vazias | as datas da seed envelheceram: rode `prisma db seed` de novo |

Lista completa, com causas: [`docs/06_guia_de_testes.md`](docs/06_guia_de_testes.md), seção 10.

---

## 13. Andamento das etapas

| Etapa | Descrição | Status |
|---|---|---|
| 0 | Setup inicial (Docker, `.env`, requirements) | Concluído |
| 1 | Modelo ER | Concluído |
| 2 | Modelo relacional + dicionário de dados | Concluído |
| 3 | `prisma/schema.prisma` | Concluído |
| 4 | Migration + DDL + view | Concluído |
| 5 | Seeds (`seed.py` + `02_dml_seeds.sql`) | Concluído |
| 6 | 10 queries documentadas + guia de testes | Concluído |
| 7 | Testes automatizados (`check_seeds.py`, `run_queries.py`) | Concluído |
| 8 | README final + `docker-compose` revisado | Concluído |
