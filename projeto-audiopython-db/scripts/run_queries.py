#!/usr/bin/env python3
"""
=============================================================================
run_queries.py — Executa as 10 queries do entregável e mede o tempo (Etapa 7)
-----------------------------------------------------------------------------
Lê sql/03_queries.sql, separa cada query pelos marcadores "-- >>> Qn" /
"-- <<< Qn", executa no banco do .env (DATABASE_URL), mostra as primeiras
linhas de cada resultado e verifica o critério do projeto: sem erro e em
menos de 1 segundo.

Uso (na raiz do projeto, venv ativo):
    python scripts/run_queries.py                # as 10 queries
    python scripts/run_queries.py --only 1,5,9   # só algumas
    python scripts/run_queries.py --rows 20      # mostra até 20 linhas de cada
    python scripts/run_queries.py --quiet        # só o resumo final

Código de saída: 0 = todas OK; 1 = alguma falhou (erro ou tempo > limite).
=============================================================================
"""
from __future__ import annotations

import argparse
import os
import re
import sys
import time
from pathlib import Path
from urllib.parse import parse_qsl, urlencode, urlsplit, urlunsplit

import psycopg
from dotenv import load_dotenv
from tabulate import tabulate

# Raiz do projeto (pasta acima de scripts/), para o script rodar de qualquer pasta
ROOT = Path(__file__).resolve().parent.parent
QUERIES_FILE = ROOT / "sql" / "03_queries.sql"
TIME_LIMIT_MS = 1000  # critério de aceite: cada query em menos de 1 s
# Queries que dependem de "hoje" / "mês atual": 0 linhas vira AVISO (seed antiga), não falha
DATE_SENSITIVE = {5, 6, 7, 8}

OK, FAIL, WARN = "✔", "✘", "⚠"


def database_url(cli_url: str | None = None) -> str:
    """Lê a DATABASE_URL (argumento --url ou arquivo .env) e remove o parâmetro
    ?schema=public, que é do Prisma e não é aceito pelo driver psycopg."""
    load_dotenv(ROOT / ".env")
    url = cli_url or os.environ.get("DATABASE_URL")
    if not url:
        sys.exit(f"{FAIL} DATABASE_URL não encontrada. Crie o .env na raiz do projeto (cp .env.example .env).")
    parts = urlsplit(url)
    query = [(k, v) for k, v in parse_qsl(parts.query) if k != "schema"]
    return urlunsplit(parts._replace(query=urlencode(query)))


def connect(url: str) -> psycopg.Connection:
    """Abre a conexão (autocommit: cada consulta é independente)."""
    try:
        return psycopg.connect(url, autocommit=True, connect_timeout=5)
    except psycopg.OperationalError as e:
        sys.exit(f"{FAIL} Não foi possível conectar ao banco.\n  {str(e).strip()}\n"
                 "  Confira: 'docker compose ps' (postgres healthy?) e a DATABASE_URL do .env.")


def load_queries(path: Path = QUERIES_FILE) -> list[dict]:
    """Extrai as queries do arquivo pelos marcadores. Retorna número, título, tipo e SQL."""
    text = path.read_text(encoding="utf-8")
    pattern = re.compile(r"^-- >>> Q(\d+) — (.+?)\s+\[(.+?)\]\s*$\n(.*?)^-- <<< Q\1\s*$", re.S | re.M)
    queries = [{"n": int(m.group(1)), "title": m.group(2).strip(), "kind": m.group(3).strip(), "sql": m.group(4)}
               for m in pattern.finditer(text)]
    if not queries:
        sys.exit(f"{FAIL} Nenhuma query encontrada em {path} (marcadores '-- >>> Qn' ausentes?).")
    return queries


def run_query(conn: psycopg.Connection, sql: str) -> tuple[list[str], list[tuple], float]:
    """Executa uma query e devolve (colunas, linhas, tempo em ms)."""
    with conn.cursor() as cur:
        t0 = time.perf_counter()
        cur.execute(sql)
        rows = cur.fetchall()
        ms = (time.perf_counter() - t0) * 1000
        cols = [d.name for d in cur.description] if cur.description else []
    return cols, rows, ms


def evaluate(q: dict, rows: list, ms: float, error: str | None) -> tuple[str, str]:
    """Classifica o resultado de uma query: (símbolo, observação)."""
    if error:
        return FAIL, error
    if ms >= TIME_LIMIT_MS:
        return FAIL, f"tempo acima de {TIME_LIMIT_MS} ms"
    if not rows:
        if q["n"] in DATE_SENSITIVE:
            return WARN, "0 linhas: as datas da seed podem estar antigas — rode 'prisma db seed'"
        return FAIL, "0 linhas (esperado ao menos 1 com as seeds)"
    return OK, ""


def main() -> int:
    ap = argparse.ArgumentParser(description="Executa as queries Q1–Q10 de sql/03_queries.sql.")
    ap.add_argument("--only", help="lista de queries, ex.: 1,5,9")
    ap.add_argument("--rows", type=int, default=5, help="linhas exibidas por query (padrão: 5)")
    ap.add_argument("--quiet", action="store_true", help="mostra só o resumo")
    ap.add_argument("--url", help="URL de conexão (padrão: DATABASE_URL do .env)")
    args = ap.parse_args()

    queries = load_queries()
    if args.only:
        wanted = {int(x) for x in args.only.split(",") if x.strip()}
        queries = [q for q in queries if q["n"] in wanted]

    conn = connect(database_url(args.url))
    summary = []
    for q in queries:
        error = None
        cols, rows, ms = [], [], 0.0
        try:
            cols, rows, ms = run_query(conn, q["sql"])
        except psycopg.Error as e:
            error = str(e).strip().splitlines()[0]
        status, note = evaluate(q, rows, ms, error)
        summary.append([f"Q{q['n']}", q["title"][:55], q["kind"][:30], len(rows), f"{ms:.1f}", status, note])
        if not args.quiet:
            print(f"\n=== Q{q['n']} — {q['title']}  [{q['kind']}]")
            if rows:
                print(tabulate(rows[: args.rows], headers=cols, tablefmt="psql"))
                if len(rows) > args.rows:
                    print(f"... ({len(rows) - args.rows} linhas a mais; use --rows para ver mais)")
            print(f"{status} {len(rows)} linha(s) em {ms:.1f} ms" + (f" — {note}" if note else ""))

    print("\n=== Resumo")
    print(tabulate(summary, headers=["Query", "Título", "Tipo", "Linhas", "ms", "", "Observação"], tablefmt="psql"))
    failed = sum(1 for s in summary if s[5] == FAIL)
    warned = sum(1 for s in summary if s[5] == WARN)
    print(f"\n{len(summary) - failed - warned} OK, {warned} aviso(s), {failed} falha(s) — limite de tempo: {TIME_LIMIT_MS} ms por query")
    conn.close()
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
