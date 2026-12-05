-- =============================================================================
-- 04_views.sql — Views do banco AudioPython
-- -----------------------------------------------------------------------------
-- v_user_daily_activity: base da aba "Calendário" do app e da query Q8.
-- Uma linha por (usuário, dia) em que houve QUALQUER atividade:
--   - áudios concluídos pela primeira vez   (user_progress.completed_at)
--   - flashcards respondidos e acertos      (flashcard_attempts)
--   - minutos ouvidos, incluindo reouvidas  (listening_sessions)
--
-- O dia é calculado SEMPRE no fuso America/Sao_Paulo (AT TIME ZONE), para o
-- resultado não depender do fuso da conexão (psql, Prisma ou Adminer).
--
-- Este arquivo é acrescentado ao final do migration.sql (Etapa 4) e também
-- pode ser executado sozinho depois do 01_ddl.sql:
--   docker compose exec postgres psql -U audiopython -d <banco> -v ON_ERROR_STOP=1 -f /sql/04_views.sql
-- =============================================================================

CREATE OR REPLACE VIEW v_user_daily_activity AS
WITH
-- Minutos ouvidos por usuário e dia (todas as sessões de escuta, inclusive reouvidas)
listening AS (
    SELECT
        ls.user_id,
        (ls.started_at AT TIME ZONE 'America/Sao_Paulo')::date AS activity_date,
        SUM(ls.seconds_played)                                 AS seconds_listened
    FROM listening_sessions ls
    GROUP BY ls.user_id, (ls.started_at AT TIME ZONE 'America/Sao_Paulo')::date
),
-- Áudios concluídos pela PRIMEIRA vez em cada dia (completed_at não muda em reouvidas)
completions AS (
    SELECT
        up.user_id,
        (up.completed_at AT TIME ZONE 'America/Sao_Paulo')::date AS activity_date,
        COUNT(*)                                                 AS audios_completed
    FROM user_progress up
    WHERE up.completed_at IS NOT NULL
    GROUP BY up.user_id, (up.completed_at AT TIME ZONE 'America/Sao_Paulo')::date
),
-- Flashcards respondidos, já corrigidos pela IA e acertados, por usuário e dia
attempts AS (
    SELECT
        fa.user_id,
        (fa.attempted_at AT TIME ZONE 'America/Sao_Paulo')::date AS activity_date,
        COUNT(*)                                                 AS flashcards_answered,
        COUNT(*) FILTER (WHERE fa.is_correct IS NOT NULL)        AS flashcards_reviewed,
        COUNT(*) FILTER (WHERE fa.is_correct)                    AS flashcards_correct
    FROM flashcard_attempts fa
    GROUP BY fa.user_id, (fa.attempted_at AT TIME ZONE 'America/Sao_Paulo')::date
),
-- Todos os pares (usuário, dia) com alguma atividade
active_days AS (
    SELECT user_id, activity_date FROM listening
    UNION
    SELECT user_id, activity_date FROM completions
    UNION
    SELECT user_id, activity_date FROM attempts
)
SELECT
    d.user_id,
    d.activity_date,
    COALESCE(c.audios_completed, 0)::integer      AS audios_completed,
    COALESCE(a.flashcards_answered, 0)::integer   AS flashcards_answered,
    COALESCE(a.flashcards_correct, 0)::integer    AS flashcards_correct,
    -- Taxa de acerto sobre as tentativas JÁ corrigidas; NULL se nenhuma foi corrigida no dia
    CASE
        WHEN COALESCE(a.flashcards_reviewed, 0) = 0 THEN NULL
        ELSE ROUND(100.0 * a.flashcards_correct / a.flashcards_reviewed, 1)
    END                                           AS accuracy_pct,
    ROUND(COALESCE(l.seconds_listened, 0) / 60.0, 1) AS minutes_listened
FROM active_days d
LEFT JOIN listening   l ON l.user_id = d.user_id AND l.activity_date = d.activity_date
LEFT JOIN completions c ON c.user_id = d.user_id AND c.activity_date = d.activity_date
LEFT JOIN attempts    a ON a.user_id = d.user_id AND a.activity_date = d.activity_date;

-- Documentação no catálogo (aparece no Adminer e no \d+ do psql)
COMMENT ON VIEW v_user_daily_activity IS 'Atividade diária por usuário (calendário): áudios concluídos, flashcards respondidos, taxa de acerto e minutos ouvidos. Dia no fuso America/Sao_Paulo.';
COMMENT ON COLUMN v_user_daily_activity.user_id IS 'Usuário da atividade.';
COMMENT ON COLUMN v_user_daily_activity.activity_date IS 'Dia da atividade (fuso America/Sao_Paulo).';
COMMENT ON COLUMN v_user_daily_activity.audios_completed IS 'Áudios concluídos pela primeira vez no dia.';
COMMENT ON COLUMN v_user_daily_activity.flashcards_answered IS 'Tentativas de flashcard registradas no dia (cada uma consome 1 crédito).';
COMMENT ON COLUMN v_user_daily_activity.flashcards_correct IS 'Tentativas do dia corrigidas como corretas pela IA.';
COMMENT ON COLUMN v_user_daily_activity.accuracy_pct IS 'Percentual de acerto sobre as tentativas já corrigidas; NULL se nenhuma foi corrigida.';
COMMENT ON COLUMN v_user_daily_activity.minutes_listened IS 'Minutos ouvidos no dia, incluindo reouvidas.';
