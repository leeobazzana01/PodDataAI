-- =============================================================================
-- 03_queries.sql — As 10 consultas SELECT do entregável (AudioPython)
-- -----------------------------------------------------------------------------
-- Requisito do edital: R5 (≥ 10 SELECT documentados; ≥ 3 com JOIN; ≥ 2 aninhadas).
--   JOIN ........ Q1, Q2, Q3, Q4, Q10 (e também Q5, Q6, Q7, Q8)
--   Aninhadas ... Q5 (subconsulta correlacionada), Q6 (subconsulta escalar),
--                 Q9 (NOT EXISTS)
-- Documentação completa: docs/04_queries_documentadas.md
--
-- COMO EXECUTAR
--   Todas:     docker compose exec postgres psql -U audiopython -d audiopython -f /sql/03_queries.sql
--   Uma só:    use os marcadores ">>> Qn" / "<<< Qn" (ver docs/06_guia_de_testes.md)
--   Adminer:   copie o bloco da query para "Comando SQL" e clique em Executar
--
-- CONVENÇÕES
--   - "Mês atual" e "hoje" são calculados no fuso America/Sao_Paulo.
--   - Valores em centavos são exibidos em reais (÷ 100).
--   - Os dados das seeds são relativos à data da carga, então datas e alguns
--     números mudam conforme o dia em que a seed foi executada.
-- =============================================================================


-- >>> Q1 — Usuários com plano e status de assinatura  [JOIN de 3 tabelas]
-- Lista cada usuário com a sua assinatura MAIS RECENTE (a vigente, ou a última
-- encerrada para quem não tem nenhuma vigente — caso do usuário inativo).
-- DISTINCT ON (u.id) mantém só a primeira linha de cada usuário segundo o ORDER BY.
SELECT DISTINCT ON (u.id)
    u.full_name                                   AS usuario,
    u.email,
    CASE WHEN u.is_active THEN 'ativo' ELSE 'inativo' END AS conta,
    p.name                                        AS plano,
    s.status                                      AS status_assinatura,
    to_char(s.started_at AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY') AS desde,
    COALESCE(to_char(s.ended_at AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY'), '—') AS ate
FROM users u
JOIN subscriptions s ON s.user_id = u.id AND s.deleted_at IS NULL   -- assinaturas do usuário
JOIN plans p         ON p.id = s.plan_id                            -- plano de cada assinatura
WHERE u.deleted_at IS NULL
ORDER BY u.id, s.started_at DESC;
-- <<< Q1


-- >>> Q2 — Top 10 flashcards com maior taxa de erro, por categoria  [JOIN + GROUP BY]
-- Taxa de erro = tentativas erradas ÷ tentativas JÁ corrigidas pela IA.
-- ROW_NUMBER() OVER (PARTITION BY categoria) numera os cards dentro de cada
-- categoria; o filtro "posicao <= 10" mantém os 10 piores de cada uma.
-- Desempate: mais tentativas primeiro (taxa mais confiável), depois o id.
WITH erros_por_card AS (
    SELECT
        c.name                                            AS categoria,
        f.id                                              AS flashcard_id,
        f.question                                        AS pergunta,
        COUNT(*)                                          AS tentativas,
        COUNT(*) FILTER (WHERE NOT fa.is_correct)         AS erros,
        ROUND(100.0 * COUNT(*) FILTER (WHERE NOT fa.is_correct) / COUNT(*), 1) AS taxa_erro_pct
    FROM flashcard_attempts fa
    JOIN flashcards     f ON f.id = fa.flashcard_id         -- card respondido
    JOIN audio_contents a ON a.id = f.audio_content_id      -- áudio do card
    JOIN sections       s ON s.id = a.section_id            -- seção do áudio
    JOIN categories     c ON c.id = s.category_id           -- categoria da seção
    WHERE fa.is_correct IS NOT NULL                         -- só tentativas corrigidas
    GROUP BY c.name, f.id, f.question
),
ranking AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY categoria
                              ORDER BY taxa_erro_pct DESC, tentativas DESC, flashcard_id) AS posicao
    FROM erros_por_card
)
SELECT categoria, posicao, flashcard_id, pergunta, tentativas, erros, taxa_erro_pct
FROM ranking
WHERE posicao <= 10
  AND erros > 0                                             -- só cards que alguém errou
ORDER BY categoria, posicao;
-- <<< Q2


-- >>> Q3 — Progresso (%) por categoria, por usuário  [JOIN de 4+ tabelas]
-- Progresso = áudios concluídos ÷ total de áudios da categoria.
-- O total vem de uma CTE que conta os áudios de cada categoria no catálogo.
WITH total_por_categoria AS (
    SELECT s.category_id, COUNT(*) AS total_audios
    FROM audio_contents a
    JOIN sections s ON s.id = a.section_id
    GROUP BY s.category_id
)
SELECT
    u.full_name                                                    AS usuario,
    c.name                                                         AS categoria,
    COUNT(*) FILTER (WHERE up.status = 'completed')                AS concluidos,
    t.total_audios                                                 AS total,
    ROUND(100.0 * COUNT(*) FILTER (WHERE up.status = 'completed') / t.total_audios, 1) AS progresso_pct
FROM user_progress up
JOIN users          u ON u.id = up.user_id              -- dono do progresso
JOIN audio_contents a ON a.id = up.audio_content_id     -- áudio acompanhado
JOIN sections       s ON s.id = a.section_id            -- seção do áudio
JOIN categories     c ON c.id = s.category_id           -- categoria da seção
JOIN total_por_categoria t ON t.category_id = c.id      -- total de áudios da categoria
GROUP BY u.full_name, c.name, t.total_audios
ORDER BY u.full_name, progresso_pct DESC;
-- <<< Q3


-- >>> Q4 — Faturamento mensal por plano  [JOIN]
-- Soma apenas pagamentos com status 'paid' (estornados e falhos não são receita).
-- O mês é o da confirmação do pagamento (paid_at), no fuso de Brasília.
SELECT
    to_char(date_trunc('month', pay.paid_at, 'America/Sao_Paulo') AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM') AS mes,
    p.name                                           AS plano,
    COUNT(*)                                         AS pagamentos,
    (SUM(pay.amount_cents) / 100.0)::numeric(10,2)   AS faturamento_reais
FROM payments pay
JOIN subscriptions s ON s.id = pay.subscription_id   -- assinatura cobrada
JOIN plans p         ON p.id = s.plan_id             -- plano da assinatura
WHERE pay.status = 'paid'
GROUP BY 1, p.name
ORDER BY mes, plano;
-- <<< Q4


-- >>> Q5 — Usuários que atingiram o limite mensal de tentativas  [SUBCONSULTA ANINHADA]
-- A subconsulta CORRELACIONADA (que usa u.id da consulta externa) conta as
-- tentativas do usuário no mês atual; o WHERE compara com o limite do plano.
-- Plano Pro (limite NULL = ilimitado) nunca aparece.
SELECT
    u.full_name                                        AS usuario,
    p.name                                             AS plano,
    p.flashcard_limit                                  AS limite_mensal,
    (SELECT COUNT(*)
       FROM flashcard_attempts fa
      WHERE fa.user_id = u.id
        AND date_trunc('month', fa.attempted_at, 'America/Sao_Paulo')
            = date_trunc('month', now(), 'America/Sao_Paulo'))  AS usadas_no_mes
FROM users u
JOIN subscriptions s ON s.user_id = u.id
                    AND s.ended_at IS NULL AND s.deleted_at IS NULL   -- assinatura vigente
JOIN plans p         ON p.id = s.plan_id
WHERE p.flashcard_limit IS NOT NULL
  AND (SELECT COUNT(*)                                                -- subconsulta aninhada
         FROM flashcard_attempts fa
        WHERE fa.user_id = u.id
          AND date_trunc('month', fa.attempted_at, 'America/Sao_Paulo')
              = date_trunc('month', now(), 'America/Sao_Paulo')) >= p.flashcard_limit
ORDER BY u.full_name;
-- <<< Q5


-- >>> Q6 — Flashcards pendentes de revisão hoje (fila da usuária Eduarda)  [simples + subconsulta escalar]
-- Pendente = agenda ativa com próxima revisão até o fim de hoje (inclui atrasadas).
-- Priorização definida no projeto: maior taxa de erro primeiro, depois a mais antiga.
-- A taxa de erro de cada card vem de uma subconsulta escalar em review_logs.
SELECT
    f.question                                         AS pergunta,
    rs.interval_days                                   AS intervalo_atual_dias,
    to_char(rs.next_review_at AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') AS revisar_em,
    COALESCE((SELECT ROUND(100.0 * COUNT(*) FILTER (WHERE NOT rl.was_correct) / COUNT(*), 1)
                FROM review_logs rl
               WHERE rl.user_id = rs.user_id AND rl.flashcard_id = rs.flashcard_id), 0) AS taxa_erro_pct
FROM review_schedules rs
JOIN flashcards f ON f.id = rs.flashcard_id
WHERE rs.user_id = (SELECT id FROM users WHERE email = 'eduarda.costa@example.com')
  AND rs.status = 'active'
  AND rs.next_review_at < date_trunc('day', now(), 'America/Sao_Paulo') + interval '1 day'
ORDER BY taxa_erro_pct DESC, rs.next_review_at ASC;
-- <<< Q6


-- >>> Q7 — Taxa de acerto por usuário no mês atual  [agregação]
-- Considera só tentativas já corrigidas pela IA (is_correct não nulo).
-- FILTER (WHERE ...) conta apenas as linhas que satisfazem a condição.
SELECT
    u.full_name                                          AS usuario,
    COUNT(*)                                             AS corrigidas,
    COUNT(*) FILTER (WHERE fa.is_correct)                AS acertos,
    ROUND(100.0 * COUNT(*) FILTER (WHERE fa.is_correct) / COUNT(*), 1) AS taxa_acerto_pct,
    ROUND(AVG(fa.ai_score), 1)                           AS nota_media_ia
FROM flashcard_attempts fa
JOIN users u ON u.id = fa.user_id
WHERE fa.is_correct IS NOT NULL
  AND date_trunc('month', fa.attempted_at, 'America/Sao_Paulo') = date_trunc('month', now(), 'America/Sao_Paulo')
GROUP BY u.full_name
ORDER BY taxa_acerto_pct DESC, corrigidas DESC;
-- <<< Q7


-- >>> Q8 — Atividade diária por usuário nos últimos 7 dias (calendário)  [agregação via view]
-- A view v_user_daily_activity (sql/04_views.sql) já agrega por usuário e dia:
-- áudios concluídos, flashcards respondidos, taxa de acerto e minutos ouvidos.
SELECT
    u.full_name                                    AS usuario,
    to_char(v.activity_date, 'DD/MM') || ' (' ||
      (ARRAY['seg','ter','qua','qui','sex','sáb','dom'])[EXTRACT(ISODOW FROM v.activity_date)::int] || ')' AS dia,
    v.audios_completed                             AS audios_concluidos,
    v.flashcards_answered                          AS flashcards_respondidos,
    v.accuracy_pct                                 AS taxa_acerto_pct,
    v.minutes_listened                             AS minutos_ouvidos
FROM v_user_daily_activity v
JOIN users u ON u.id = v.user_id
WHERE v.activity_date >= (now() AT TIME ZONE 'America/Sao_Paulo')::date - 6
ORDER BY v.activity_date DESC, u.full_name;
-- <<< Q8


-- >>> Q9 — Usuários que nunca responderam nenhum flashcard  [NOT EXISTS — aninhada]
-- NOT EXISTS é verdadeiro quando a subconsulta não retorna nenhuma linha.
-- Útil para campanhas de engajamento ("ative seu primeiro flashcard").
SELECT
    u.full_name                                    AS usuario,
    u.email,
    to_char(u.created_at AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY') AS cadastro
FROM users u
WHERE u.deleted_at IS NULL
  AND NOT EXISTS (
        SELECT 1
          FROM flashcard_attempts fa
         WHERE fa.user_id = u.id
      )
ORDER BY u.created_at;
-- <<< Q9


-- >>> Q10 — Ranking dos áudios mais concluídos  [JOIN + GROUP BY]
-- Conta conclusões (primeira conclusão de cada usuário) por áudio.
-- RANK() dá a mesma posição a empates (ex.: 1, 1, 3).
SELECT
    RANK() OVER (ORDER BY COUNT(*) DESC)          AS posicao,
    a.title                                        AS audio,
    c.name                                         AS categoria,
    COUNT(*)                                       AS conclusoes
FROM user_progress up
JOIN audio_contents a ON a.id = up.audio_content_id
JOIN sections       s ON s.id = a.section_id
JOIN categories     c ON c.id = s.category_id
WHERE up.status = 'completed'
GROUP BY a.id, a.title, c.name
ORDER BY posicao, a.id
LIMIT 10;
-- <<< Q10
