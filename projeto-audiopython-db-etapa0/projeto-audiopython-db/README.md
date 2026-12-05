# PodDataAI — Projeto de Banco de Dados

Projeto acadêmico de banco de dados do aplicativo **AudioPython**, um app *audio-first* para aprendizado ativo de Python, Algoritmos, Bancos de Dados, Análise de Dados, Web Scraping, Machine Learning, Deep Learning, Backend e Big Data.

Fluxo do app: o usuário ouve um áudio → responde flashcards por **texto** → a IA corrige todas as respostas em lote → o sistema agenda revisões espaçadas (1/3/7/14/21/30 dias).

> Esta entrega cobre **apenas o banco de dados**: modelo ER, modelo relacional, DDL, DML (seeds), 10 consultas SELECT e roteiro de pitch. Não há app mobile nesta etapa.

---

## Stack

| Componente | Versão / Ferramenta |
|---|---|
| SGBD | PostgreSQL 16 (Docker) |
| Interface web | Adminer 4 |
| ORM / Migrations | Prisma Client Python 0.15.0 |
| Linguagem dos scripts | Python 3.11 ou 3.12 |
| Extensões PostgreSQL | `citext`, `pgcrypto` |

---

## Pré-requisitos

- **Docker** com **Docker Compose v2** (`docker compose version` deve funcionar)
- **Python 3.11 ou 3.12**
- Portas **5432** (Postgres) e **8080** (Adminer) livres no seu computador
- Internet na primeira execução (download das imagens Docker e do motor do Prisma)

> Não é preciso instalar Node.js nem `psql` no computador: o Prisma Python baixa o Node automaticamente, e o `psql` é usado de dentro do container.

---

## Subindo o ambiente (ETAPA 0)

```bash
# 1. Entre na pasta do projeto
cd projeto-audiopython-db

# 2. Crie o arquivo de variáveis de ambiente
cp .env.example .env

# 3. Suba Postgres + Adminer em segundo plano
docker compose up -d

# 4. Confira se os dois containers estão rodando (postgres deve estar "healthy")
docker compose ps

# 5. Teste a conexão com o banco via psql (dentro do container)
docker compose exec postgres psql -U audiopython -d audiopython -c "SELECT version();"
```

### Acessando o Adminer

Abra **http://localhost:8080** e preencha:

| Campo | Valor |
|---|---|
| Sistema | PostgreSQL |
| Servidor | `postgres` |
| Usuário | `audiopython` |
| Senha | `audiopython_dev` |
| Base de dados | `audiopython` |

### Ambiente Python

```bash
# Linux / macOS COM UV
uv venv 
source .venv/bin/activate

# Windows (PowerShell)
python -m venv .venv
.venv\Scripts\Activate.ps1

# Instalar dependências (qualquer SO, com o venv ativo, com o gerenciador de pacotes uv)
uv pip install -r requirements.txt
```

### Comandos úteis

| Ação | Comando |
|---|---|
| Parar os containers (mantém os dados) | `docker compose down` |
| Parar e **apagar todos os dados** | `docker compose down -v` |
| Ver logs do Postgres | `docker compose logs -f postgres` |
| Abrir o psql interativo | `docker compose exec postgres psql -U audiopython -d audiopython` |

---

## Estrutura do projeto

```
projeto-audiopython-db/
├── docker-compose.yml        # Postgres 16 + Adminer
├── .env.example              # Modelo de variáveis de ambiente
├── README.md                 # Este arquivo
├── requirements.txt          # Dependências Python
├── prisma/                   # schema.prisma, seed.py e migrations
├── sql/                      # DDL, DML, queries e views em SQL puro
├── docs/                     # Modelo ER, relacional, dicionário, queries, pitch
└── scripts/                  # Testes automatizados (check_seeds, run_queries)
```

---

## Andamento das etapas

| Etapa | Descrição | Status |
|---|---|---|
| 0 | Setup inicial (Docker, .env, requirements, README) | ✅ Concluída |
| 1 | Modelo ER (`docs/01_modelo_er.md`) | ⏳ Pendente |
| 2 | Modelo Relacional + Dicionário de Dados | ⏳ Pendente |
| 3 | `prisma/schema.prisma` | ⏳ Pendente |
| 4 | Migration SQL + DDL + Views | ⏳ Pendente |
| 5 | Seeds (`seed.py` + `02_dml_seeds.sql`) | ⏳ Pendente |
| 6 | 10 queries SELECT documentadas | ⏳ Pendente |
| 7 | Testes (`check_seeds.py`, `run_queries.py`) | ⏳ Pendente |
| 8 | README final + troubleshooting | ⏳ Pendente |
| 9 | Roteiro do pitch | ⏳ Pendente |

---

## Conformidade LGPD / PCI-DSS (resumo)

- CPF opcional, armazenado apenas como **hash + 3 últimos dígitos**
- Cartões: somente **token do gateway + últimos 4 dígitos** (sem PAN, sem CVV)
- **Nenhum áudio do usuário é armazenado** — respostas aos flashcards são somente texto
- API keys de usuários Pro armazenadas **cifradas (AES-GCM)** e revogadas, nunca apagadas
