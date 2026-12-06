#!/usr/bin/env python3
"""
=============================================================================
check_seeds.py — Verificação automática do banco AudioPython (Etapa 7)
-----------------------------------------------------------------------------
Confere, no banco do .env (DATABASE_URL):
  1. Estrutura ......... 20 tabelas, view, 7 enums, 57 CHECKs, 26 FKs,
                         4 UNIQUEs parciais, 20 triggers e comentários
  2. Contagens ......... número exato de registros das seeds em cada tabela
  3. Integridade ....... nenhuma FK órfã (testa as 26 FKs uma a uma)
  4. Regras de negócio . limite mensal, progressão sequencial, sessões,
                         assinaturas, revisões espaçadas
  5. LGPD / PCI ........ nenhuma coluna de CPF, PAN, CVV ou áudio do usuário
  6. Queries ........... as 10 queries de sql/03_queries.sql rodam sem erro e
                         em menos de 1 segundo
  + Avisos (não reprovam): idade das datas da seed e cobertura dos enums

Uso (na raiz do projeto, venv ativo):
    python scripts/check_seeds.py
    python scripts/check_seeds.py --verbose     # mostra detalhes de cada item

Código de saída: 0 = todos os checks passaram; 1 = algum falhou.
=============================================================================
"""
from __future__ import annotations

import argparse
import sys

from run_queries import (FAIL, OK, TIME_LIMIT_MS, WARN, connect, database_url,
                         load_queries, run_query)

# ----------------------------------------------------------------------------
# Valores esperados (definidos pelas seeds da Etapa 5)
# ----------------------------------------------------------------------------
EXPECTED_COUNTS = {
    "users": 10, "addresses": 11, "roles": 3, "user_roles": 12, "refresh_tokens": 11,
    "plans": 3, "subscriptions": 13, "payment_methods": 8, "payments": 42,
    "categories": 9, "sections": 18, "audio_contents": 54, "flashcards": 216,
    "user_progress": 90, "listening_sessions": 57, "flashcard_sessions": 52,
    "flashcard_attempts": 204, "review_schedules": 196, "review_logs": 837, "user_api_keys": 3,
}
EXPECTED_ENUMS = {
    "user_role": ["admin", "student", "support"],
    "plan_code": ["free", "premium", "pro"],
    "subscription_status": ["active", "past_due", "canceled", "expired"],
    "payment_status": ["pending", "paid", "failed", "refunded"],
    "progress_status": ["locked", "available", "in_progress", "completed"],
    "session_status": ["in_progress", "pending_review", "reviewed"],
    "review_status": ["active", "graduated", "suspended"],
}
EXPECTED_PARTIAL_UNIQUES = {
    "uq_addresses_one_default_per_user", "uq_subscriptions_one_current_per_user",
    "uq_payment_methods_one_default_per_user", "uq_user_api_keys_one_active_per_provider",
}
# As 26 relações do modelo (tabela, coluna, tabela referenciada, coluna referenciada).
# Fixas no script: órfãos são detectados mesmo que alguém apague uma FK do banco.
EXPECTED_FKS = [
    ("addresses", "user_id", "users", "id"),
    ("user_roles", "user_id", "users", "id"),
    ("user_roles", "role_id", "roles", "id"),
    ("refresh_tokens", "user_id", "users", "id"),
    ("subscriptions", "user_id", "users", "id"),
    ("subscriptions", "plan_id", "plans", "id"),
    ("payment_methods", "user_id", "users", "id"),
    ("payments", "subscription_id", "subscriptions", "id"),
    ("sections", "category_id", "categories", "id"),
    ("audio_contents", "section_id", "sections", "id"),
    ("flashcards", "audio_content_id", "audio_contents", "id"),
    ("user_progress", "user_id", "users", "id"),
    ("user_progress", "audio_content_id", "audio_contents", "id"),
    ("listening_sessions", "user_id", "users", "id"),
    ("listening_sessions", "audio_content_id", "audio_contents", "id"),
    ("flashcard_sessions", "user_id", "users", "id"),
    ("flashcard_sessions", "audio_content_id", "audio_contents", "id"),
    ("flashcard_attempts", "user_id", "users", "id"),
    ("flashcard_attempts", "session_id", "flashcard_sessions", "id"),
    ("flashcard_attempts", "flashcard_id", "flashcards", "id"),
    ("flashcard_attempts", "api_key_id", "user_api_keys", "id"),
    ("review_schedules", "user_id", "users", "id"),
    ("review_schedules", "flashcard_id", "flashcards", "id"),
    ("review_logs", "user_id", "users", "id"),
    ("review_logs", "flashcard_id", "flashcards", "id"),
    ("user_api_keys", "user_id", "users", "id"),
]
# Nomes de coluna proibidos pelo projeto (LGPD/PCI): dado sensível em claro
FORBIDDEN_COLUMNS = {"cpf", "cvv", "cvc", "pan", "card_number", "password", "response_audio_url",
                     "audio_response", "transcription", "voice_url"}

# ----------------------------------------------------------------------------
# Regras de negócio: cada SQL devolve a QUANTIDADE DE VIOLAÇÕES (esperado: 0)
# ----------------------------------------------------------------------------
BUSINESS_RULES = [
    ("Limite mensal do plano respeitado (tentativas por mês ≤ limite do plano vigente na época)", """
        SELECT count(*) FROM (
            SELECT fa.user_id, p.flashcard_limit,
                   date_trunc('month', fa.attempted_at, 'America/Sao_Paulo') AS mes, count(*) AS usadas
            FROM flashcard_attempts fa
            JOIN subscriptions s ON s.user_id = fa.user_id AND fa.attempted_at >= s.started_at
                                AND (s.ended_at IS NULL OR fa.attempted_at < s.ended_at)
            JOIN plans p ON p.id = s.plan_id
            WHERE p.flashcard_limit IS NOT NULL
            GROUP BY fa.user_id, p.flashcard_limit, mes
            HAVING count(*) > p.flashcard_limit) v"""),
    ("Plano Free só responde flashcards de categorias liberadas", """
        SELECT count(*) FROM flashcard_attempts fa
        JOIN flashcards f ON f.id = fa.flashcard_id
        JOIN audio_contents a ON a.id = f.audio_content_id
        JOIN sections se ON se.id = a.section_id
        JOIN categories c ON c.id = se.category_id
        JOIN subscriptions s ON s.user_id = fa.user_id AND fa.attempted_at >= s.started_at
                            AND (s.ended_at IS NULL OR fa.attempted_at < s.ended_at)
        JOIN plans p ON p.id = s.plan_id
        WHERE NOT p.has_full_content AND NOT c.is_free"""),
    ("Tentativa pertence ao mesmo usuário da sessão", """
        SELECT count(*) FROM flashcard_attempts fa
        JOIN flashcard_sessions fs ON fs.id = fa.session_id
        WHERE fs.user_id <> fa.user_id"""),
    ("Tentativa responde um flashcard do áudio da sessão", """
        SELECT count(*) FROM flashcard_attempts fa
        JOIN flashcard_sessions fs ON fs.id = fa.session_id
        JOIN flashcards f ON f.id = fa.flashcard_id
        WHERE f.audio_content_id <> fs.audio_content_id"""),
    ("Sessão corrigida ('reviewed') tem todos os cards respondidos e corrigidos", """
        SELECT count(*) FROM flashcard_sessions fs
        WHERE fs.status = 'reviewed' AND (
              (SELECT count(*) FROM flashcard_attempts fa WHERE fa.session_id = fs.id AND fa.is_correct IS NOT NULL)
           <> (SELECT count(*) FROM flashcards f WHERE f.audio_content_id = fs.audio_content_id))"""),
    ("Sessões ainda não corrigidas não têm tentativas com nota da IA", """
        SELECT count(*) FROM flashcard_attempts fa
        JOIN flashcard_sessions fs ON fs.id = fa.session_id
        WHERE fs.status IN ('pending_review', 'in_progress') AND fa.is_correct IS NOT NULL"""),
    ("Sessão interrompida ('in_progress') tem menos respostas que cards do áudio", """
        SELECT count(*) FROM flashcard_sessions fs
        WHERE fs.status = 'in_progress'
          AND (SELECT count(*) FROM flashcard_attempts fa WHERE fa.session_id = fs.id)
           >= (SELECT count(*) FROM flashcards f WHERE f.audio_content_id = fs.audio_content_id)"""),
    ("Progressão sequencial: nenhum áudio concluído depois de um bloqueado na mesma categoria", """
        SELECT count(*) FROM user_progress done
        JOIN audio_contents ad ON ad.id = done.audio_content_id
        JOIN sections sd ON sd.id = ad.section_id
        WHERE done.status = 'completed' AND EXISTS (
            SELECT 1 FROM user_progress lk
            JOIN audio_contents al ON al.id = lk.audio_content_id
            JOIN sections sl ON sl.id = al.section_id
            WHERE lk.user_id = done.user_id AND lk.status = 'locked'
              AND sl.category_id = sd.category_id
              AND (sl.order_index, al.order_index) < (sd.order_index, ad.order_index))"""),
    ("Todo usuário ativo tem exatamente uma assinatura vigente", """
        SELECT count(*) FROM users u
        WHERE u.is_active AND u.deleted_at IS NULL
          AND (SELECT count(*) FROM subscriptions s
                WHERE s.user_id = u.id AND s.ended_at IS NULL AND s.deleted_at IS NULL) <> 1"""),
    ("Agenda de revisão só existe para flashcard já respondido e corrigido", """
        SELECT count(*) FROM review_schedules rs
        WHERE NOT EXISTS (SELECT 1 FROM flashcard_attempts fa
                          WHERE fa.user_id = rs.user_id AND fa.flashcard_id = rs.flashcard_id
                            AND fa.is_correct IS NOT NULL)"""),
    ("Revisões registradas são posteriores ao aprendizado do card", """
        SELECT count(*) FROM review_logs rl
        WHERE rl.reviewed_at <= (SELECT min(fa.attempted_at) FROM flashcard_attempts fa
                                 WHERE fa.user_id = rl.user_id AND fa.flashcard_id = rl.flashcard_id)"""),
    ("API key própria só é usada por quem tem plano Pro", """
        SELECT count(*) FROM flashcard_attempts fa
        JOIN user_api_keys k ON k.id = fa.api_key_id
        JOIN subscriptions s ON s.user_id = fa.user_id AND fa.attempted_at >= s.started_at
                            AND (s.ended_at IS NULL OR fa.attempted_at < s.ended_at)
        JOIN plans p ON p.id = s.plan_id
        WHERE NOT p.allows_own_api_key OR k.user_id <> fa.user_id"""),
    ("Usuária premium de destaque tem ~80 tentativas em 30 dias (mínimo 75)", """
        SELECT CASE WHEN count(*) >= 75 THEN 0 ELSE 1 END
        FROM flashcard_attempts fa JOIN users u ON u.id = fa.user_id
        WHERE u.email = 'eduarda.costa@example.com'
          AND fa.attempted_at >= (SELECT max(attempted_at) FROM flashcard_attempts x WHERE x.user_id = u.id) - interval '30 days'"""),
]


class Report:
    """Acumula e imprime os resultados dos checks."""

    def __init__(self, verbose: bool):
        self.verbose, self.failed, self.passed, self.warnings = verbose, 0, 0, 0

    def section(self, title: str) -> None:
        print(f"\n{title}")

    def check(self, ok: bool, label: str, detail: str = "") -> None:
        if ok:
            self.passed += 1
            print(f"  {OK} {label}" + (f"  ({detail})" if detail and self.verbose else ""))
        else:
            self.failed += 1
            print(f"  {FAIL} {label}" + (f"  → {detail}" if detail else ""))

    def warn(self, label: str) -> None:
        self.warnings += 1
        print(f"  {WARN} {label}")


def scalar(conn, sql: str, params: tuple = ()):
    with conn.cursor() as cur:
        cur.execute(sql, params or None)  # None: o "%" do SQL não é tratado como parâmetro
        return cur.fetchone()[0]


def rows(conn, sql: str, params: tuple = ()):
    with conn.cursor() as cur:
        cur.execute(sql, params or None)  # None: o "%" do SQL não é tratado como parâmetro
        return cur.fetchall()


def check_structure(conn, r: Report) -> None:
    r.section("1. Estrutura do banco")
    version = scalar(conn, "SHOW server_version")
    r.check(version.startswith("16"), "PostgreSQL 16", f"versão {version}")
    tables = {t for (t,) in rows(conn, "SELECT tablename FROM pg_tables WHERE schemaname = 'public'")}
    missing = set(EXPECTED_COUNTS) - tables
    r.check(not missing, f"{len(EXPECTED_COUNTS)} tabelas do projeto existem",
            f"faltando: {', '.join(sorted(missing))}" if missing else f"{len(tables)} tabelas no schema public")
    r.check(scalar(conn, "SELECT count(*) FROM pg_views WHERE schemaname = 'public' AND viewname = 'v_user_daily_activity'") == 1,
            "View v_user_daily_activity existe")
    enums = {}
    for name, label in rows(conn, """SELECT t.typname, e.enumlabel FROM pg_type t JOIN pg_enum e ON e.enumtypid = t.oid
                                     ORDER BY t.typname, e.enumsortorder"""):
        enums.setdefault(name, []).append(label)
    bad = [n for n, v in EXPECTED_ENUMS.items() if enums.get(n) != v]
    r.check(not bad, "7 enums com os valores definidos", f"divergentes: {', '.join(bad)}" if bad else "")
    n_ck = scalar(conn, "SELECT count(*) FROM pg_constraint WHERE contype = 'c' AND conname LIKE 'ck\\_%'")
    r.check(n_ck == 57, "57 regras CHECK", f"encontradas: {n_ck}")
    n_fk = scalar(conn, "SELECT count(*) FROM pg_constraint WHERE contype = 'f' AND connamespace = 'public'::regnamespace")
    r.check(n_fk == 26, "26 chaves estrangeiras", f"encontradas: {n_fk}")
    partial = {i for (i,) in rows(conn, "SELECT indexname FROM pg_indexes WHERE schemaname = 'public' AND indexdef LIKE '% WHERE %'")}
    r.check(EXPECTED_PARTIAL_UNIQUES <= partial, "4 índices UNIQUE parciais",
            f"faltando: {', '.join(sorted(EXPECTED_PARTIAL_UNIQUES - partial))}" if not EXPECTED_PARTIAL_UNIQUES <= partial else "")
    n_trg = scalar(conn, "SELECT count(*) FROM pg_trigger WHERE NOT tgisinternal AND tgname LIKE 'trg\\_%\\_updated\\_at'")
    r.check(n_trg == 20, "20 triggers de updated_at", f"encontrados: {n_trg}")
    no_comment = [t for (t,) in rows(conn, """SELECT c.relname FROM pg_class c
                                              WHERE c.relnamespace = 'public'::regnamespace AND c.relkind = 'r'
                                                AND c.relname <> '_prisma_migrations'
                                                AND obj_description(c.oid, 'pg_class') IS NULL""")]
    r.check(not no_comment, "Todas as tabelas documentadas (COMMENT ON)",
            f"sem comentário: {', '.join(no_comment)}" if no_comment else "")


def check_counts(conn, r: Report) -> None:
    r.section("2. Contagem de registros (seeds)")
    for table, expected in EXPECTED_COUNTS.items():
        got = scalar(conn, f"SELECT count(*) FROM {table}")
        r.check(got == expected, f"{table:<20} {got:>4} registros", f"esperado {expected}")


def check_orphans(conn, r: Report) -> None:
    r.section("3. Integridade referencial (FKs órfãs)")
    total = 0
    for child, col, parent, pcol in EXPECTED_FKS:
        n = scalar(conn, f"""SELECT count(*) FROM {child} ch
                             WHERE ch.{col} IS NOT NULL
                               AND NOT EXISTS (SELECT 1 FROM {parent} p WHERE p.{pcol} = ch.{col})""")
        total += n
        if n or r.verbose:
            r.check(n == 0, f"{child}.{col} → {parent}.{pcol}", f"{n} órfão(s)")
    if not r.verbose:
        r.check(total == 0, f"{len(EXPECTED_FKS)} relações verificadas, 0 registros órfãos", f"{total} órfão(s) no total")


def check_business(conn, r: Report) -> None:
    r.section("4. Regras de negócio")
    for label, sql in BUSINESS_RULES:
        n = scalar(conn, sql)
        r.check(n == 0, label, f"{n} violação(ões)")


def check_privacy(conn, r: Report) -> None:
    r.section("5. LGPD / PCI-DSS")
    cols = rows(conn, """SELECT table_name, column_name FROM information_schema.columns
                         WHERE table_schema = 'public'""")
    bad = [f"{t}.{c}" for t, c in cols if c in FORBIDDEN_COLUMNS]
    r.check(not bad, "Nenhuma coluna de CPF/senha em claro, PAN, CVV ou áudio do usuário",
            f"encontradas: {', '.join(bad)}" if bad else "")
    r.check(scalar(conn, "SELECT count(*) FROM users WHERE cpf_hash IS NOT NULL AND cpf_hash !~ '^[0-9a-f]{64}$'") == 0,
            "CPF guardado só como hash HMAC-SHA256 (64 hexadecimais) + 3 últimos dígitos")
    r.check(scalar(conn, "SELECT count(*) FROM payment_methods WHERE card_token ~ '^[0-9 -]{12,23}$'") == 0,
            "Cartões guardados só como token do gateway (nenhum token parece número de cartão)")
    r.check(scalar(conn, "SELECT count(*) FROM refresh_tokens WHERE token_hash !~ '^[0-9a-f]{64}$'") == 0,
            "Refresh tokens guardados só como hash SHA-256")
    r.check(scalar(conn, "SELECT count(*) FROM users WHERE password_hash !~ '^\\$2[aby]\\$'") == 0,
            "Senhas guardadas só como hash bcrypt")


def check_queries(conn, r: Report) -> None:
    r.section(f"6. Queries Q1–Q10 (sem erro e em menos de {TIME_LIMIT_MS} ms)")
    for q in load_queries():
        try:
            _, result, ms = run_query(conn, q["sql"])
            r.check(ms < TIME_LIMIT_MS, f"Q{q['n']:<2} {q['title'][:60]}", f"{len(result)} linha(s), {ms:.1f} ms")
        except Exception as e:  # noqa: BLE001 — queremos reportar qualquer erro de SQL
            r.check(False, f"Q{q['n']:<2} {q['title'][:60]}", str(e).strip().splitlines()[0])


def check_warnings(conn, r: Report) -> None:
    r.section("Avisos (não reprovam)")
    hours = scalar(conn, "SELECT EXTRACT(EPOCH FROM now() - max(attempted_at)) / 3600 FROM flashcard_attempts")
    if hours is not None and hours > 24:
        r.warn(f"As datas da seed têm {hours / 24:.1f} dia(s). Antes do pitch, rode 'prisma db seed' "
               "para que 'hoje' e 'mês atual' tenham dados.")
    else:
        print(f"  {OK} Datas da seed recentes (última tentativa há {hours or 0:.1f} h)")
    unused = []
    for table, col, enum in [("subscriptions", "status", "subscription_status"), ("payments", "status", "payment_status"),
                             ("user_progress", "status", "progress_status"), ("flashcard_sessions", "status", "session_status"),
                             ("review_schedules", "status", "review_status")]:
        used = {v for (v,) in rows(conn, f"SELECT DISTINCT {col}::text FROM {table}")}
        unused += [f"{enum}.{v}" for v in EXPECTED_ENUMS[enum] if v not in used]
    if unused:
        r.warn(f"Valores de enum sem exemplo nas seeds: {', '.join(unused)}")
    else:
        print(f"  {OK} Todos os valores de status dos enums aparecem nas seeds")


def main() -> int:
    ap = argparse.ArgumentParser(description="Verifica estrutura, seeds, integridade e queries do banco AudioPython.")
    ap.add_argument("--verbose", action="store_true", help="mostra detalhes de cada item")
    ap.add_argument("--url", help="URL de conexão (padrão: DATABASE_URL do .env)")
    args = ap.parse_args()

    conn = connect(database_url(args.url))
    who = rows(conn, "SELECT current_user, current_database()")[0]
    print(f"check_seeds — banco '{who[1]}' (usuário '{who[0]}')")
    r = Report(args.verbose)
    for step in (check_structure, check_counts, check_orphans, check_business, check_privacy, check_queries, check_warnings):
        step(conn, r)
    conn.close()

    print(f"\nResultado: {r.passed} OK, {r.failed} falha(s), {r.warnings} aviso(s)")
    print("✔ TODOS OS CHECKS PASSARAM" if r.failed == 0 else "✘ HÁ CHECKS COM FALHA — veja as linhas marcadas com ✘")
    return 1 if r.failed else 0


if __name__ == "__main__":
    sys.exit(main())
