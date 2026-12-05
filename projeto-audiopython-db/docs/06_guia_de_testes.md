# 06 — Guia de testes: todos os comandos do projeto

> Guia prático para **aprender a testar** o banco AudioPython: subir o ambiente, inspecionar o banco, usar o Prisma, carregar as seeds, rodar as queries e provar que as regras do banco funcionam.
> Todos os comandos foram testados. Onde a saída depende do dia em que a seed rodou, isso está indicado.

---

## Sumário

0. [Regra de ouro: onde e como rodar](#0-regra-de-ouro-onde-e-como-rodar)
1. [Teste rápido em 1 minuto](#1-teste-rápido-em-1-minuto)
2. [Docker: subir, ver, parar](#2-docker-subir-ver-parar)
3. [psql: o terminal do PostgreSQL](#3-psql-o-terminal-do-postgresql)
4. [Adminer: o banco no navegador](#4-adminer-o-banco-no-navegador)
5. [Prisma: schema, cliente e migrations](#5-prisma-schema-cliente-e-migrations)
6. [Seeds: carregar os dados](#6-seeds-carregar-os-dados)
7. [Queries Q1 a Q10](#7-queries-q1-a-q10)
8. [Provando as regras do banco (CHECK, FK, trigger)](#8-provando-as-regras-do-banco-check-fk-trigger)
9. [Recriar tudo do zero](#9-recriar-tudo-do-zero)
10. [Problemas comuns e soluções](#10-problemas-comuns-e-soluções)
11. [Mapa rápido: "quero… → comando"](#11-mapa-rápido-quero--comando)

---

## 0. Regra de ouro: onde e como rodar

**Todo comando deste guia roda na raiz do projeto**, com o ambiente virtual Python ativo:

```bash
cd ~/PodDataAI/projeto-audiopython-db     # ajuste para o seu caminho
source .venv/bin/activate                 # o prompt passa a mostrar (projeto-audiopython-db)
```

Por quê: o `docker compose` procura o `docker-compose.yml` na pasta atual, e o Prisma procura `.env`, `package.json` e a pasta `prisma/` a partir da pasta atual. Rodar de uma pasta acima (ou dentro de `prisma/`) causa erros como `prisma: comando não encontrado` ou `Unexpected end of JSON input`.

Confira em 3 comandos:

```bash
pwd                      # deve terminar em /projeto-audiopython-db
which prisma             # deve apontar para .../projeto-audiopython-db/.venv/bin/prisma
docker compose ps        # postgres deve estar "Up ... (healthy)"
```

### 0.1 Prepare o terminal: atalhos do projeto (uma vez por terminal)

Os atalhos abaixo são usados no guia inteiro. Eles **leem o usuário e o banco direto do container** (`$POSTGRES_USER` e `$POSTGRES_DB`, que vêm do seu `.env`), então funcionam com o usuário padrão (`audiopython`) **ou** com um usuário personalizado (ex.: `leonardo`). E, com o caminho fixo em `AP`, funcionam **de qualquer pasta**.

Ajuste a primeira linha para o caminho do seu projeto e cole o bloco inteiro no terminal:

```bash
AP=~/PodDataAI/projeto-audiopython-db   # caminho da raiz do projeto

# dbsql ARGS → roda o psql do container com os argumentos dados (-c "SQL", -f /sql/arquivo.sql, --csv ...)
dbsql() { docker compose -f "$AP/docker-compose.yml" exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" "$@"' psql "$@"; }

# dbsh → abre a sessão interativa do psql (para digitar SQL e comandos \)
dbsh()  { docker compose -f "$AP/docker-compose.yml" exec postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"'; }

# q N → roda a query N  |  qt N → com tempo  |  qx N → plano de execução
q()  { [ -z "$1" ] && { echo "uso: q <1-10>";  return 1; }; sed -n "/^-- >>> Q$1 /,/^-- <<< Q$1\$/p" "$AP/sql/03_queries.sql" | dbsql; }
qt() { [ -z "$1" ] && { echo "uso: qt <1-10>"; return 1; }; (echo '\timing on'; sed -n "/^-- >>> Q$1 /,/^-- <<< Q$1\$/p" "$AP/sql/03_queries.sql") | dbsql; }
qx() { [ -z "$1" ] && { echo "uso: qx <1-10>"; return 1; }; (echo 'EXPLAIN ANALYZE'; sed -n "/^-- >>> Q$1 /,/^-- <<< Q$1\$/p" "$AP/sql/03_queries.sql") | dbsql; }
```

Teste: `dbsql -c "SELECT current_user, current_database();"` deve mostrar o seu usuário e o banco `audiopython`.

**Para não precisar colar toda vez:** cole o mesmo bloco no final do `~/.bashrc` e abra um terminal novo.

**Como funciona o `dbsql`:** o `sh -c '...'` roda **dentro do container**, onde `$POSTGRES_USER` e `$POSTGRES_DB` existem; os aspas simples impedem que o seu terminal troque essas variáveis antes da hora. O `psql "$@"` repassa os argumentos que você digitou. O `-T` permite usar pipe (`|`), como faz o atalho `q`.

---

## 1. Teste rápido em 1 minuto

Sequência para confirmar que **tudo** está funcionando (bom para fazer antes do pitch):

```bash
docker compose ps
prisma validate
prisma migrate status
dbsql -c "SELECT count(*) AS usuarios FROM users;"
dbsql -c "SELECT count(*) AS flashcards FROM flashcards;"
```

Saída esperada (resumida):

```
audiopython-postgres   ...   Up ... (healthy)   0.0.0.0:5432->5432/tcp
The schema at prisma/schema.prisma is valid 🚀
Database schema is up to date!
 usuarios
----------
       10
 flashcards
------------
        216
```

Se algum falhar, veja a [seção 10](#10-problemas-comuns-e-soluções).

---

## 2. Docker: subir, ver, parar

| Para… | Comando | O que esperar |
|---|---|---|
| Subir Postgres + Adminer | `docker compose up -d` | `Container audiopython-postgres Healthy` e `Container audiopython-adminer Started` |
| Ver se estão rodando | `docker compose ps` | os dois com `Up`; o Postgres com `(healthy)` |
| Ver os logs do Postgres | `docker compose logs -f postgres` | mensagens do servidor; `Ctrl+C` sai |
| Reiniciar | `docker compose restart` | os dois voltam em poucos segundos |
| Parar (mantém os dados) | `docker compose down` | containers removidos; o volume `pgdata` continua |
| Parar e **apagar os dados** | `docker compose down -v` | ⚠️ apaga o banco inteiro (ver [seção 9](#9-recriar-tudo-do-zero)) |

**Por que os dados não somem no `down`?** O `docker-compose.yml` guarda os arquivos do Postgres num *volume nomeado* (`pgdata`). Só o `-v` apaga esse volume.

**A pasta `sql/` dentro do container:** o compose monta `./sql` em `/sql` (somente leitura). Por isso os comandos usam caminhos como `-f /sql/03_queries.sql` — o arquivo está no seu computador, mas o `psql` roda dentro do container.

---

## 3. psql: o terminal do PostgreSQL

### 3.1 Três formas de usar

```bash
# A) Sessão interativa (digite SQL e comandos \)
dbsh

# B) Um comando só (-c)
dbsql -c "SELECT now();"

# C) Um arquivo inteiro (-f) — o arquivo precisa estar em sql/ (montado em /sql no container)
dbsql -f /sql/03_queries.sql
```

### 3.2 Comandos `\` mais úteis (dentro da sessão interativa)

| Comando | O que mostra | Experimente |
|---|---|---|
| `\dt` | lista as tabelas | 21 linhas (20 do projeto + `_prisma_migrations`) |
| `\dv` | lista as views | `v_user_daily_activity` |
| `\d+ users` | colunas, tipos, índices, CHECKs, FKs, triggers **e a descrição de cada coluna** | compare com `docs/03_dicionario_dados.md` |
| `\dT+` | tipos definidos pelo usuário, com descrição | os 7 enums do projeto (`plan_code`, `session_status`…) e o `citext` da extensão |
| `\df fn_set_updated_at` | a função do trigger | tipo de retorno `trigger` |
| `\dx` | extensões instaladas | `citext`, `pgcrypto`, `plpgsql` |
| `\x` | liga/desliga exibição vertical (1 coluna por linha) | ótimo para linhas largas, como `SELECT * FROM flashcards LIMIT 1;` |
| `\timing` | liga/desliga a medição de tempo de cada comando | depois rode uma query e veja `Time: 2.1 ms` |
| `\i /sql/03_queries.sql` | executa um arquivo de dentro da sessão | roda as 10 queries |
| `\q` | sai do psql | — |

Dica: comandos SQL terminam com `;`. Se o prompt mudar de `audiopython=#` para `audiopython-#`, o psql está esperando o resto do comando — digite `;` e Enter.

### 3.3 Consultas de inspeção prontas

```sql
-- Quantos registros cada tabela tem (estatística do PostgreSQL — rode ANALYZE; antes)
SELECT relname AS tabela, n_live_tup AS registros_estimados
FROM pg_stat_user_tables ORDER BY relname;

-- Todas as regras CHECK do projeto (devem ser 57)
SELECT count(*) FROM pg_constraint WHERE contype = 'c' AND conname LIKE 'ck_%';

-- Todas as chaves estrangeiras com a regra de exclusão (devem ser 26)
SELECT conrelid::regclass AS tabela, conname AS fk,
       CASE confdeltype WHEN 'r' THEN 'RESTRICT' WHEN 'c' THEN 'CASCADE' END AS on_delete
FROM pg_constraint WHERE contype = 'f' ORDER BY 1;

-- A descrição (comentário) de uma tabela
SELECT obj_description('flashcard_attempts'::regclass);
```

---

## 4. Adminer: o banco no navegador

1. Abra **http://localhost:8080**.
2. Login — atenção ao primeiro campo, que **vem como MySQL**:

   | Campo | Valor |
   |---|---|
   | Sistema | **PostgreSQL** |
   | Servidor | `postgres` (não `localhost`) |
   | Usuário | o `POSTGRES_USER` do seu `.env` (padrão: `audiopython`) |
   | Senha | o `POSTGRES_PASSWORD` do seu `.env` (padrão: `audiopython_dev`) |
   | Base de dados | `audiopython` |

3. O que fazer lá:
   - **Lista de tabelas:** a coluna *Comentário* mostra a descrição de cada tabela (vem dos `COMMENT ON` da migration).
   - **Clicar numa tabela → "Mostrar estrutura":** colunas, índices, chaves estrangeiras e a descrição de cada coluna.
   - **Clicar numa tabela → "Selecionar dados":** navegar pelos registros.
   - **Menu "Comando SQL":** colar e executar qualquer query (ex.: as de `sql/03_queries.sql`).

**"Registros: ~ -1" na lista de tabelas — é erro?** Não. Esse número é uma *estimativa* que o PostgreSQL só calcula depois de **analisar** a tabela (o que acontece automaticamente com o tempo, ou na hora com `ANALYZE`). Tabelas pequenas recém-carregadas ainda não foram analisadas. Para atualizar:

```bash
dbsql -c "ANALYZE;"
```

Recarregue o Adminer e os números aparecem. Para o valor **exato**, use sempre `SELECT count(*) FROM tabela;`.

---

## 5. Prisma: schema, cliente e migrations

| Comando | Para que serve | Saída esperada | Mexe no banco? |
|---|---|---|---|
| `prisma validate` | confere se o `schema.prisma` está correto | `The schema at prisma/schema.prisma is valid 🚀` | não |
| `prisma format` | formata o `schema.prisma` | `Formatted prisma/schema.prisma in ...ms 🚀` | não |
| `prisma generate` | gera o cliente Python usado no `seed.py` | `✔ Generated Prisma Client Python (v0.15.0)` | não |
| `prisma migrate status` | compara as migrations da pasta com as aplicadas no banco | `Database schema is up to date!` | não |
| `prisma migrate dev` | aplica migrations pendentes e confere se o schema mudou | `Already in sync, no schema change or pending migration was found.` | sim (só se houver pendência) |
| `prisma migrate deploy` | aplica migrations pendentes, sem perguntar nada | `All migrations have been successfully applied.` | sim |
| `prisma db seed` | roda o `seed.py` (comando definido no `package.json`) | `Concluído: 1848 registros em 20 tabelas.` | sim (upsert) |
| `prisma migrate reset --force` | ⚠️ **apaga tudo**, reaplica as migrations e roda a seed | migration aplicada + saída da seed | sim (destrutivo) |

**Teste de "drift" (prova de que os objetos manuais não confundem o Prisma):**

```bash
prisma migrate dev
```

Deve responder `Already in sync`. Se o Prisma quisesse criar uma migration nova, significaria que o banco e o `schema.prisma` divergiram.

**Ver o que foi aplicado:**

```bash
dbsql -c "SELECT migration_name, finished_at FROM _prisma_migrations;"
```

```
 migration_name |        finished_at
----------------+----------------------------
 0001_init      | 2026-12-05 14:5x:xx.xxx-03
```

---

## 6. Seeds: carregar os dados

Existem **dois caminhos que produzem exatamente o mesmo banco** (mesmos IDs e valores):

| Caminho | Comando | Como funciona |
|---|---|---|
| Prisma (Python) | `prisma db seed` | `upsert` por chave fixa: rodar de novo **atualiza**, nunca duplica |
| SQL puro | `dbsql -q -v ON_ERROR_STOP=1 -f /sql/02_dml_seeds.sql` | `TRUNCATE` + `INSERT` numa transação: rodar de novo **apaga e recarrega** |

`-v ON_ERROR_STOP=1` faz o psql parar no primeiro erro (sem ele, continuaria executando o resto do arquivo).

### 6.1 Teste de idempotência

```bash
prisma db seed
prisma db seed
dbsql -c "SELECT count(*) FROM flashcard_attempts;"
```

A contagem deve ser **204** nas duas vezes.

### 6.2 Contagem esperada por tabela

```bash
dbsql -c "ANALYZE;" -c "SELECT relname AS tabela, n_live_tup AS registros FROM pg_stat_user_tables WHERE relname <> '_prisma_migrations' ORDER BY relname;"
```

| Tabela | Registros | Tabela | Registros |
|---|---|---|---|
| addresses | 11 | payments | 41 |
| audio_contents | 54 | plans | 3 |
| categories | 9 | refresh_tokens | 11 |
| flashcard_attempts | 204 | review_logs | 837 |
| flashcard_sessions | 52 | review_schedules | 196 |
| flashcards | 216 | roles | 3 |
| listening_sessions | 57 | sections | 18 |
| payment_methods | 8 | subscriptions | 13 |
| user_api_keys | 3 | user_progress | 90 |
| user_roles | 12 | users | 10 |

### 6.3 Quem é quem nas seeds (ajuda a entender os resultados)

| Usuário | Plano | O que a seed demonstra |
|---|---|---|
| Ana Beatriz Souza | Free | atingiu o limite de 10 tentativas no mês (Q5) |
| Bruno Henrique Lima | Free | usa 4 de 10; também tem o papel `support` |
| Carla Mendes Rocha | Free | era Premium (downgrade com estorno); atingiu o limite (Q5) |
| Diego Alves Pereira | Free | só ouviu parte de um áudio; nunca respondeu flashcard (Q9) |
| Eduarda Ferreira Costa | Premium | ~80 tentativas em 30 dias; 3 trilhas a 100% |
| Felipe Nogueira Martins | Premium | trilha de Python completa; também é `admin` |
| Gabriela Ribeiro Santos | Premium | assinatura `past_due` (pagamento falhou) |
| Henrique Duarte Araújo | Pro | usa API key própria; sessão aguardando a IA; cards `graduated` |
| Isabela Castro Moreira | Pro | migrou do Premium; nunca respondeu flashcard (Q9) |
| João Pedro Barbosa | Premium (expirado) | conta inativa; revisões `suspended` |

Senha de demonstração de todos: `Senha@123` (só o hash bcrypt está no banco).

---

## 7. Queries Q1 a Q10

Documentação completa de cada query (objetivo, conceitos, resultado, exercícios): `docs/04_queries_documentadas.md`.

### 7.1 Atalhos

Use os atalhos `q`, `qt` e `qx` criados na [seção 0.1](#01-prepare-o-terminal-atalhos-do-projeto-uma-vez-por-terminal). Cada query no arquivo está entre as linhas `-- >>> Qn` e `-- <<< Qn`; o `sed` recorta esse trecho e o envia ao `psql` do container.

### 7.2 Rodando

```bash
q 1        # uma query
qt 5       # com tempo:  "Time: 2.3 ms"
qx 9       # plano de execução (termina com "Execution Time: ... ms")
for i in 1 2 3 4 5 6 7 8 9 10; do echo "=== Q$i"; q $i; done      # todas, uma a uma
dbsql -f /sql/03_queries.sql   # todas, de uma vez
```

### 7.3 O que conferir em cada uma

| Query | Confira que… |
|---|---|
| Q1 | 10 linhas; Gabriela `past_due`; João `inativo` + `expired` |
| Q2 | no máximo 10 linhas por categoria, taxa de erro decrescente |
| Q3 | Eduarda com 100% em três trilhas; Diego e Isabela com 0% |
| Q4 | só valores de pagamentos `paid`, em reais com 2 casas |
| Q5 | Ana e Carla com `usadas_no_mes = 10` e `limite_mensal = 10` |
| Q6 | cards da Eduarda com maior taxa de erro primeiro |
| Q7 | só usuários com tentativas **corrigidas** no mês |
| Q8 | Ana e Carla hoje com 10 flashcards respondidos |
| Q9 | Diego e Isabela |
| Q10 | os dois primeiros áudios de Python empatados em 1º |

As 10 rodam em poucos milissegundos (critério do projeto: menos de 1 segundo).

### 7.4 Exportar o resultado para CSV (opcional)

```bash
dbsql --csv -c "SELECT * FROM v_user_daily_activity" > atividade.csv
```

---

## 8. Provando as regras do banco (CHECK, FK, trigger)

Cada teste abaixo roda dentro de `BEGIN; ... ROLLBACK;`: o banco **desfaz** tudo no final, então os dados de demonstração não mudam. Abra a sessão interativa (`dbsh`) e cole um bloco por vez.

### T1 — PCI: número de cartão no lugar do token é recusado
```sql
BEGIN;
INSERT INTO payment_methods (user_id, gateway_customer_id, card_token, brand, last4, exp_month, exp_year)
VALUES ('00000001-0000-4000-8000-000000000005', 'cus_fake_0005', '4111111111111111', 'visa', '1111', 8, 2029);
ROLLBACK;
```
```
ERROR:  new row for relation "payment_methods" violates check constraint "ck_payment_methods_token_not_pan"
```

### T2 — Só uma assinatura vigente por usuário
```sql
BEGIN;
INSERT INTO subscriptions (user_id, plan_id) VALUES ('00000001-0000-4000-8000-000000000001', 2);
ROLLBACK;
```
```
ERROR:  duplicate key value violates unique constraint "uq_subscriptions_one_current_per_user"
```

### T3 — E-mail único sem distinção de maiúsculas (`citext`)
```sql
BEGIN;
INSERT INTO users (full_name, email, password_hash) VALUES ('Teste', 'ANA.SOUZA@EXAMPLE.COM', 'x');
ROLLBACK;
```
```
ERROR:  duplicate key value violates unique constraint "users_email_key"
```

### T4 — O histórico do aluno protege o catálogo (`ON DELETE RESTRICT`)
```sql
BEGIN;
DELETE FROM audio_contents WHERE id = 1;
ROLLBACK;
```
```
ERROR:  update or delete on table "audio_contents" violates foreign key constraint "user_progress_audio_content_id_fkey" on table "user_progress"
```

### T5 — Repetição espaçada: errou → volta para 1 dia
```sql
BEGIN;
INSERT INTO review_logs (user_id, flashcard_id, was_correct, interval_before, interval_after)
VALUES ('00000001-0000-4000-8000-000000000005', 121, false, 7, 14);
ROLLBACK;
```
```
ERROR:  new row for relation "review_logs" violates check constraint "ck_review_logs_wrong_resets"
```

### T6 — Intervalos só no conjunto {1, 3, 7, 14, 21, 30}
```sql
BEGIN;
UPDATE review_schedules SET interval_days = 5 WHERE user_id = '00000001-0000-4000-8000-000000000005';
ROLLBACK;
```
```
ERROR:  new row for relation "review_schedules" violates check constraint "ck_review_schedules_interval"
```

### T7 — Trigger atualiza `updated_at` em qualquer UPDATE
```sql
BEGIN;
SELECT updated_at AS antes FROM users WHERE email = 'diego.pereira@example.com';
UPDATE users SET phone = '+5531900000000' WHERE email = 'diego.pereira@example.com';
SELECT updated_at AS depois FROM users WHERE email = 'diego.pereira@example.com';
ROLLBACK;
```
`depois` mostra a data/hora de agora; `antes` mostra a data da carga da seed.

### T8 — Apagar uma sessão apaga as tentativas dela (`ON DELETE CASCADE`)
```sql
BEGIN;
SELECT count(*) AS antes FROM flashcard_attempts WHERE session_id = '0000000a-0000-4000-8000-000000000001';
DELETE FROM flashcard_sessions WHERE id = '0000000a-0000-4000-8000-000000000001';
SELECT count(*) AS depois FROM flashcard_attempts WHERE session_id = '0000000a-0000-4000-8000-000000000001';
ROLLBACK;
```
`antes` = 4, `depois` = 0 — e o `ROLLBACK` devolve tudo.

**Depois de um erro dentro do `BEGIN`**, o psql mostra `ERROR: current transaction is aborted` para os próximos comandos até você digitar `ROLLBACK;`. Isso é normal.

---

## 9. Recriar tudo do zero

Use quando quiser começar limpo (ou para ensaiar a instalação antes da entrega).

```bash
docker compose down -v                    # ⚠️ apaga o banco
docker compose up -d                      # sobe um Postgres vazio
docker compose ps                         # espere o "(healthy)"
prisma migrate deploy                     # cria tabelas, CHECKs, triggers, comentários e a view
prisma db seed                            # carrega os 1848 registros
dbsql -c "SELECT count(*) FROM users;"   # 10
```

Alternativa sem Prisma (só SQL puro), útil para quem for avaliar o projeto:

```bash
docker compose down -v && docker compose up -d
dbsql -q -v ON_ERROR_STOP=1 -f /sql/01_ddl.sql
dbsql -q -v ON_ERROR_STOP=1 -f /sql/04_views.sql
dbsql -q -v ON_ERROR_STOP=1 -f /sql/02_dml_seeds.sql
dbsql -f /sql/03_queries.sql
```

(Nesse caminho a tabela `_prisma_migrations` não existe; se depois quiser usar o Prisma, recrie com o primeiro bloco.)

---

## 10. Problemas comuns e soluções

Todos estes já aconteceram durante o projeto.

| Sintoma | Causa | Solução |
|---|---|---|
| `prisma: comando não encontrado` com o venv "ativo" | a pasta do projeto foi movida/renomeada e o venv aponta para o caminho antigo | `deactivate && rm -rf .venv && uv venv && source .venv/bin/activate && uv pip install -r requirements.txt` |
| `Error: Unexpected end of JSON input` no `prisma db seed` | rodou fora da raiz, ou existe um `package.json` vazio | rode na raiz; confira `cat package.json` (deve ter o bloco `"prisma": {"seed": ...}`) |
| Login do Adminer falha | campo *Sistema* em MySQL, ou *Servidor* = `localhost` | Sistema **PostgreSQL**, Servidor **postgres** |
| `FATAL: role "audiopython" does not exist` | o seu `.env` usa outro usuário (ex.: `POSTGRES_USER=leonardo`) e o comando tinha `-U audiopython` fixo | use `dbsql` / `dbsh` (seção 0.1), que leem o usuário do `.env`; ou troque `-U audiopython` pelo seu usuário |
| `password authentication failed` | o volume foi criado com outra senha | `dbsql -c "ALTER USER seu_usuario WITH PASSWORD 'sua_senha';"` com os valores do `.env` |
| `port is already allocated` (5432 ou 8080) | outro serviço usa a porta (ex.: Postgres instalado no Ubuntu) | no `.env`: `POSTGRES_PORT=5433` e `localhost:5433` na `DATABASE_URL`; ou `ADMINER_PORT=8081` |
| `permission denied ... docker.sock` | usuário fora do grupo `docker` | `sudo usermod -aG docker $USER` e depois `newgrp docker` |
| `sed: não foi possível ler sql/03_queries.sql` e `no configuration file provided: not found` | atalho `q` antigo rodado fora da raiz do projeto | use os atalhos da seção 0.1 (com `AP=`), que funcionam de qualquer pasta |
| `/sql/...: No such file or directory` no `psql -f` | o arquivo não está em `sql/`, ou os containers foram criados a partir de outra pasta | salve o arquivo em `sql/`; rode `docker compose up -d` na raiz atual |
| `migration ... was modified after it was applied` | o `migration.sql` foi editado depois de aplicado | `prisma migrate reset --force` (⚠️ recria o banco e roda a seed) |
| `MissingRequiredValueError ... aiFeedbackBatch` | versão antiga do `seed.py` | use o `seed.py` atualizado (corrigido na Etapa 5) |
| Q5 mostra 0 linhas ou Ana com mais de 10 no mês passado | a seed rodou entre 00h e 01h do dia 1º | rode `prisma db seed` de novo em outro horário |
| Adminer mostra `Registros ~ -1` | tabela ainda não analisada (não é erro) | `dbsql -c "ANALYZE;"` |

---

## 11. Mapa rápido: "quero… → comando"

| Quero… | Comando |
|---|---|
| subir o ambiente | `docker compose up -d` |
| saber se está tudo de pé | `docker compose ps` |
| abrir o banco no terminal | `dbsh` |
| abrir o banco no navegador | http://localhost:8080 |
| ver as tabelas | `\dt` (no psql) |
| ver a estrutura de uma tabela | `\d+ nome_da_tabela` (no psql) |
| validar o schema do Prisma | `prisma validate` |
| conferir as migrations | `prisma migrate status` |
| carregar/atualizar os dados | `prisma db seed` |
| recarregar os dados via SQL | `dbsql -q -v ON_ERROR_STOP=1 -f /sql/02_dml_seeds.sql` |
| rodar a query 5 | `q 5` (depois de criar os atalhos da seção 0.1) |
| medir o tempo da query 5 | `qt 5` |
| rodar as 10 queries | `dbsql -f /sql/03_queries.sql` |
| provar uma regra do banco | blocos T1–T8 da [seção 8](#8-provando-as-regras-do-banco-check-fk-trigger) |
| começar do zero | [seção 9](#9-recriar-tudo-do-zero) |
| parar tudo (mantendo os dados) | `docker compose down` |
