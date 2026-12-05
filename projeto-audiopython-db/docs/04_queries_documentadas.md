# 04 — Queries documentadas (Q1 a Q10)

> **Requisito do edital:** R5 — ≥ 10 SELECT documentados, ≥ 3 com JOIN, ≥ 2 aninhadas
> **Arquivo SQL:** `sql/03_queries.sql` · **Guia de execução:** `docs/06_guia_de_testes.md`

---

## 1. Resumo

| # | Query | Tipo | Linhas* | Tempo* |
|---|---|---|---|---|
| Q1 | Usuários com plano e status de assinatura | JOIN (3 tabelas) | 10 | 14.8 ms |
| Q2 | Top 10 flashcards com maior taxa de erro, por categoria | JOIN (5 tabelas) + GROUP BY + função de janela | 42 | 15.2 ms |
| Q3 | Progresso (%) por categoria, por usuário | JOIN (5 tabelas + CTE) | 15 | 6.4 ms |
| Q4 | Faturamento mensal por plano | JOIN (3 tabelas) + GROUP BY | 20 | 4.9 ms |
| Q5 | Usuários que atingiram o limite mensal de tentativas | SUBCONSULTA ANINHADA (correlacionada) | 2 | 3.4 ms |
| Q6 | Flashcards pendentes de revisão hoje (fila da usuária Eduarda) | Simples (1 usuário) + subconsulta escalar | 3 | 6.6 ms |
| Q7 | Taxa de acerto por usuário no mês atual | Agregação (GROUP BY) | 4 | 3.2 ms |
| Q8 | Atividade diária por usuário nos últimos 7 dias (calendário) | Agregação via view | 10 | 7.9 ms |
| Q9 | Usuários que nunca responderam nenhum flashcard | NOT EXISTS (subconsulta aninhada) | 2 | 2.0 ms |
| Q10 | Ranking dos áudios mais concluídos | JOIN (4 tabelas) + GROUP BY + RANK | 10 | 4.0 ms |

\* Medido no banco de demonstração em 05/12/2026. Como as seeds usam datas relativas, alguns números mudam conforme o dia da carga.

**Cobertura do edital:** JOIN em Q1, Q2, Q3, Q4, Q10 (e também Q5–Q8) · subconsultas aninhadas em Q5 (correlacionada), Q6 (escalar) e Q9 (`NOT EXISTS`) · todas abaixo de 1 segundo.

**Pitch:** Q1, Q2, Q5, Q8 e Q9 (roteiro na Etapa 9).

---

## 2. Como executar cada query (resumo)

Primeiro crie os atalhos `dbsql`, `q`, `qt` e `qx` da **seção 0.1 do `docs/06_guia_de_testes.md`** (uma vez por terminal). Eles funcionam de qualquer pasta e com qualquer usuário definido no `.env`.

```bash
q 5                              # roda a Q5
qt 5                             # roda a Q5 e mostra o tempo
dbsql -f /sql/03_queries.sql     # roda as 10
```

---

## 3. Queries

### Q1 — Usuários com plano e status de assinatura

| | |
|---|---|
| **Pergunta de negócio** | Qual o plano e a situação da assinatura de cada usuário? |
| **Tipo** | JOIN (3 tabelas) |
| **Tabelas** | users, subscriptions, plans |
| **Tempo medido** | 14.8 ms |

**Conceitos de SQL usados**

- `JOIN ... ON` ligando usuário → assinatura → plano
- `DISTINCT ON (u.id)` para pegar só a assinatura mais recente de cada usuário (recurso do PostgreSQL)
- `CASE WHEN` para transformar booleano em texto
- `COALESCE` para trocar NULL por um traço

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 1` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
         usuario         |            email            |  conta  |  plano  | status_assinatura |   desde    |    ate     
-------------------------+-----------------------------+---------+---------+-------------------+------------+------------
 Ana Beatriz Souza       | ana.souza@example.com       | ativo   | Free    | active            | 19/05/2026 | —
 Bruno Henrique Lima     | bruno.lima@example.com      | ativo   | Free    | active            | 08/07/2026 | —
 Carla Mendes Rocha      | carla.rocha@example.com     | ativo   | Free    | active            | 06/10/2026 | —
 Diego Alves Pereira     | diego.pereira@example.com   | ativo   | Free    | active            | 15/11/2026 | —
 Eduarda Ferreira Costa  | eduarda.costa@example.com   | ativo   | Premium | active            | 07/08/2026 | —
 Felipe Nogueira Martins | felipe.martins@example.com  | ativo   | Premium | active            | 08/06/2026 | —
 Gabriela Ribeiro Santos | gabriela.santos@example.com | ativo   | Premium | past_due          | 06/09/2026 | —
 Henrique Duarte Araújo  | henrique.araujo@example.com | ativo   | Pro     | active            | 19/05/2026 | —
 Isabela Castro Moreira  | isabela.moreira@example.com | ativo   | Pro     | active            | 05/11/2026 | —
 João Pedro Barbosa      | joao.barbosa@example.com    | inativo | Premium | expired           | 09/01/2026 | 08/07/2026
(10 rows)
```

**Como ler o resultado:** Os 4 usuários Free, 3 Premium e 2 Pro aparecem com a assinatura vigente. Gabriela está como `past_due` (pagamento em atraso, mas ainda vigente). João aparece **inativo** com a última assinatura `expired` — por isso a query pega a mais recente, e não só as vigentes.

**Para treinar**

- Mostre só os usuários com assinatura `past_due` ou `expired` (adicione um `WHERE s.status IN (...)`).
- Remova o `DISTINCT ON` e veja o histórico completo: Carla, Eduarda e Isabela aparecem duas vezes (troca de plano).

---

### Q2 — Top 10 flashcards com maior taxa de erro, por categoria

| | |
|---|---|
| **Pergunta de negócio** | Quais perguntas os alunos mais erram em cada trilha? (para o time de conteúdo revisar) |
| **Tipo** | JOIN (5 tabelas) + GROUP BY + função de janela |
| **Tabelas** | flashcard_attempts, flashcards, audio_contents, sections, categories |
| **Tempo medido** | 15.2 ms |

**Conceitos de SQL usados**

- `WITH` (CTE) para dividir a consulta em etapas legíveis
- `GROUP BY` + `COUNT(*) FILTER (WHERE ...)` para contar total e erros na mesma passada
- `ROW_NUMBER() OVER (PARTITION BY categoria ORDER BY ...)` — numera os cards dentro de cada categoria
- Filtro `posicao <= 10` = "top N por grupo"

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 2` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
                 categoria                 | posicao | flashcard_id |                             pergunta                              | tentativas | erros | taxa_erro_pct 
-------------------------------------------+---------+--------------+-------------------------------------------------------------------+------------+-------+---------------
 Análise Exploratória de Dados             |       1 |           83 | Para que serve o método agg?                                      |          1 |     1 |         100.0
 Análise Exploratória de Dados             |       2 |           84 | O que pivot_table produz?                                         |          1 |     1 |         100.0
 Análise Exploratória de Dados             |       3 |           73 | O que é um DataFrame?                                             |          2 |     1 |          50.0
 Análise Exploratória de Dados             |       4 |           75 | Para que servem head() e info()?                                  |          2 |     1 |          50.0
 Análise Exploratória de Dados             |       5 |           79 | Quando preferir fillna em vez de dropna?                          |          2 |     1 |          50.0
 Bancos de Dados                           |       1 |           26 | Como implementar um relacionamento N:N no modelo relacional?      |          1 |     1 |         100.0
 Bancos de Dados                           |       2 |           28 | Como mapear um atributo multivalorado?                            |          1 |     1 |         100.0
 Bancos de Dados                           |       3 |           32 | O que faz uma restrição CHECK?                                    |          1 |     1 |         100.0
 Bancos de Dados Vetoriais                 |       1 |           49 | O que é um embedding?                                             |          1 |     1 |         100.0
 Bancos de Dados Vetoriais                 |       2 |           52 | Embeddings servem apenas para texto?                              |          1 |     1 |         100.0
 Bancos de Dados Vetoriais                 |       3 |           54 | Qual operador do pgvector calcula a distância euclidiana?         |          1 |     1 |         100.0
 Bancos de Dados Vetoriais                 |       4 |           57 | Qual a diferença entre busca por palavra-chave e busca semântica? |          1 |     1 |         100.0
 Bancos de Dados Vetoriais                 |       5 |           60 | Por que dividir documentos em chunks?                             |          1 |     1 |         100.0
 ...
(42 rows)
```

**Como ler o resultado:** Cada categoria tem no máximo 10 linhas, ordenadas da maior para a menor taxa de erro. Muitos cards têm só 1 ou 2 tentativas (base pequena de demonstração), por isso aparecem taxas de 100% e 50%. Com mais tentativas, o desempate por `tentativas DESC` faz os cards com taxa mais confiável subirem.

**Variação — Para o pitch (resultado curto, uma categoria só)**

```sql
-- troque a última linha do WHERE por:
WHERE posicao <= 10
  AND erros > 0
  AND categoria = 'Python & Algoritmos e Estruturas de Dados'
```

**Para treinar**

- Mude para top 3 por categoria.
- Exija pelo menos 2 tentativas por card (`HAVING COUNT(*) >= 2` na primeira CTE) e compare o resultado.

---

### Q3 — Progresso (%) por categoria, por usuário

| | |
|---|---|
| **Pergunta de negócio** | Quanto de cada trilha cada aluno já concluiu? |
| **Tipo** | JOIN (5 tabelas + CTE) |
| **Tabelas** | user_progress, users, audio_contents, sections, categories |
| **Tempo medido** | 6.4 ms |

**Conceitos de SQL usados**

- CTE `total_por_categoria` com o denominador (6 áudios por categoria)
- `COUNT(*) FILTER (WHERE up.status = 'completed')` — conta só os concluídos
- Percentual com `ROUND(100.0 * x / y, 1)` (o `100.0` força divisão decimal)

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 3` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
         usuario         |                 categoria                 | concluidos | total | progresso_pct 
-------------------------+-------------------------------------------+------------+-------+---------------
 Ana Beatriz Souza       | Python & Algoritmos e Estruturas de Dados |          5 |     6 |          83.3
 Bruno Henrique Lima     | Análise Exploratória de Dados             |          2 |     6 |          33.3
 Carla Mendes Rocha      | Bancos de Dados                           |          3 |     6 |          50.0
 Carla Mendes Rocha      | Deep Learning                             |          2 |     6 |          33.3
 Diego Alves Pereira     | Python & Algoritmos e Estruturas de Dados |          0 |     6 |           0.0
 Eduarda Ferreira Costa  | Machine Learning                          |          6 |     6 |         100.0
 Eduarda Ferreira Costa  | Bancos de Dados Vetoriais                 |          6 |     6 |         100.0
 Eduarda Ferreira Costa  | Deep Learning                             |          6 |     6 |         100.0
 Eduarda Ferreira Costa  | Desenvolvimento Backend                   |          2 |     6 |          33.3
 Felipe Nogueira Martins | Python & Algoritmos e Estruturas de Dados |          6 |     6 |         100.0
 Gabriela Ribeiro Santos | Análise Exploratória de Dados             |          3 |     6 |          50.0
 Henrique Duarte Araújo  | Machine Learning                          |          6 |     6 |         100.0
 Henrique Duarte Araújo  | Web Scraping & Automação                  |          3 |     6 |          50.0
 Isabela Castro Moreira  | Big Data                                  |          0 |     6 |           0.0
 João Pedro Barbosa      | Python & Algoritmos e Estruturas de Dados |          2 |     6 |          33.3
(15 rows)
```

**Como ler o resultado:** Eduarda concluiu 100% de três trilhas em 30 dias; Diego e Isabela estão em 0% (ouviram parte do primeiro áudio, mas não concluíram). Carla aparece em duas trilhas: Deep Learning (da época em que era Premium) e Bancos de Dados (atual, plano Free).

**Para treinar**

- Mostre só quem tem progresso entre 1% e 99% (trilhas em andamento).
- Calcule o progresso médio de cada categoria entre todos os alunos.

---

### Q4 — Faturamento mensal por plano

| | |
|---|---|
| **Pergunta de negócio** | Quanto cada plano faturou em cada mês? |
| **Tipo** | JOIN (3 tabelas) + GROUP BY |
| **Tabelas** | payments, subscriptions, plans |
| **Tempo medido** | 4.9 ms |

**Conceitos de SQL usados**

- `date_trunc('month', data, 'America/Sao_Paulo')` agrupa por mês no fuso de Brasília
- Valores em centavos convertidos para reais com `/ 100.0` e `::numeric(10,2)`
- Filtro `status = 'paid'`: estorno (`refunded`) e falha (`failed`) não contam como receita

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 4` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
   mes   |  plano  | pagamentos | faturamento_reais 
---------+---------+------------+-------------------
 2026-01 | Premium |          1 |             29.90
 2026-02 | Premium |          1 |             29.90
 2026-03 | Premium |          1 |             29.90
 2026-04 | Premium |          2 |             59.80
 2026-05 | Premium |          2 |             59.80
 2026-05 | Pro     |          1 |             59.90
 2026-06 | Premium |          3 |             89.70
 2026-06 | Pro     |          1 |             59.90
 2026-07 | Premium |          3 |             89.70
 2026-07 | Pro     |          1 |             59.90
 2026-08 | Premium |          4 |            119.60
 2026-08 | Pro     |          1 |             59.90
 2026-09 | Premium |          4 |            119.60
 ...
(20 rows)
```

**Como ler o resultado:** O Premium cresce até 4 assinantes pagantes por mês e cai quando Carla faz downgrade e Isabela migra para o Pro. O mês atual pode aparecer com valor menor porque o mês ainda não terminou. Os meses exibidos dependem do dia em que a seed foi carregada.

**Para treinar**

- Inclua uma coluna com o total geral do mês (dica: `SUM(...) OVER (PARTITION BY mes)`).
- Liste os pagamentos que **não** viraram receita (`status <> 'paid'`) com o nome do usuário.

---

### Q5 — Usuários que atingiram o limite mensal de tentativas

| | |
|---|---|
| **Pergunta de negócio** | Quem já gastou todos os créditos de flashcard deste mês? |
| **Tipo** | SUBCONSULTA ANINHADA (correlacionada) |
| **Tabelas** | users, subscriptions, plans, flashcard_attempts (na subconsulta) |
| **Tempo medido** | 3.4 ms |

**Conceitos de SQL usados**

- Subconsulta **correlacionada**: usa `u.id` da consulta externa e é avaliada para cada usuário
- A mesma subconsulta aparece no `SELECT` (para exibir o número) e no `WHERE` (para filtrar)
- Contagem mensal **derivada** de `flashcard_attempts` — o banco não tem tabela de contador
- Plano Pro (`flashcard_limit` NULL) é excluído pelo `IS NOT NULL`

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 5` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
      usuario       | plano | limite_mensal | usadas_no_mes 
--------------------+-------+---------------+---------------
 Ana Beatriz Souza  | Free  |            10 |            10
 Carla Mendes Rocha | Free  |            10 |            10
(2 rows)
```

**Como ler o resultado:** Ana e Carla (plano Free, limite 10) usaram 10 de 10. Por isso a última sessão de cada uma ficou `in_progress` com só 2 respostas: as tentativas seguintes foram bloqueadas e, pela regra do projeto, **não foram gravadas**.

**Para treinar**

- Mostre também quem está a 2 créditos ou menos do limite (`>= p.flashcard_limit - 2`).
- Reescreva usando `JOIN` com uma subconsulta agrupada no `FROM` e compare o resultado (deve ser igual).

---

### Q6 — Flashcards pendentes de revisão hoje (fila da usuária Eduarda)

| | |
|---|---|
| **Pergunta de negócio** | O que a Eduarda precisa revisar hoje, e em que ordem? (aba "Revisão" do app) |
| **Tipo** | Simples (1 usuário) + subconsulta escalar |
| **Tabelas** | review_schedules, flashcards, review_logs (na subconsulta), users (na subconsulta) |
| **Tempo medido** | 6.6 ms |

**Conceitos de SQL usados**

- Pendente = `status = 'active'` e `next_review_at` antes do fim de hoje (inclui atrasadas)
- Subconsulta escalar no `SELECT` calcula a taxa de erro de cada card em `review_logs`
- Priorização do projeto: `ORDER BY taxa_erro_pct DESC, next_review_at ASC`
- Subconsulta no `WHERE` acha o id da usuária pelo e-mail

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 6` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
                         pergunta                          | intervalo_atual_dias | revisar_em  | taxa_erro_pct 
-----------------------------------------------------------+----------------------+-------------+---------------
 Qual operador do pgvector calcula a distância euclidiana? |                    3 | 05/12 14:38 |          50.0
 O que o coeficiente de uma variável indica?               |                    1 | 05/12 22:50 |          25.0
 Cite um banco de dados vetorial dedicado                  |                    3 | 05/12 11:49 |           0.0
(3 rows)
```

**Como ler o resultado:** Os cards que ela mais errou nas revisões vêm primeiro. Um card com taxa 0% e horário mais cedo vem depois dos que têm erro. A quantidade de linhas muda ao longo do dia (cards agendados para mais tarde entram na fila).

**Para treinar**

- Troque o e-mail para `henrique.araujo@example.com` (usuário Pro).
- Conte quantos cards estão pendentes por usuário (`GROUP BY` em `review_schedules`).

---

### Q7 — Taxa de acerto por usuário no mês atual

| | |
|---|---|
| **Pergunta de negócio** | Como cada aluno está indo nos flashcards este mês? |
| **Tipo** | Agregação (GROUP BY) |
| **Tabelas** | flashcard_attempts, users |
| **Tempo medido** | 3.2 ms |

**Conceitos de SQL usados**

- `COUNT(*) FILTER (WHERE fa.is_correct)` conta só os acertos
- `AVG(fa.ai_score)` — nota média atribuída pela IA
- Filtro `is_correct IS NOT NULL`: tentativas aguardando correção não entram na taxa

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 7` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
        usuario         | corrigidas | acertos | taxa_acerto_pct | nota_media_ia 
------------------------+------------+---------+-----------------+---------------
 Ana Beatriz Souza      |          8 |       8 |           100.0 |          83.9
 Eduarda Ferreira Costa |         12 |      11 |            91.7 |          80.1
 Bruno Henrique Lima    |          4 |       3 |            75.0 |          61.7
 Carla Mendes Rocha     |          8 |       5 |            62.5 |          57.5
(4 rows)
```

**Como ler o resultado:** Só aparece quem tem tentativas **corrigidas** no mês. Henrique respondeu hoje, mas a sessão dele está `pending_review` (aguardando a IA), então ainda não entra na taxa. Os números variam com o dia do mês em que a seed rodou.

**Para treinar**

- Calcule a taxa de acerto por categoria em vez de por usuário.
- Inclua as tentativas pendentes numa coluna separada (`COUNT(*) FILTER (WHERE fa.is_correct IS NULL)`) — tire o filtro do `WHERE`.

---

### Q8 — Atividade diária por usuário nos últimos 7 dias (calendário)

| | |
|---|---|
| **Pergunta de negócio** | O que cada aluno fez em cada dia? (aba "Calendário" do app) |
| **Tipo** | Agregação via view |
| **Tabelas** | v_user_daily_activity (view), users |
| **Tempo medido** | 7.9 ms |

**Conceitos de SQL usados**

- Consulta sobre uma **view**: a agregação pesada fica em `sql/04_views.sql`
- A view une 3 fontes (escuta, conclusões e tentativas) por usuário e dia
- Dia calculado no fuso de Brasília dentro da view

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 8` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
        usuario         |     dia     | audios_concluidos | flashcards_respondidos | taxa_acerto_pct | minutos_ouvidos 
------------------------+-------------+-------------------+------------------------+-----------------+-----------------
 Ana Beatriz Souza      | 05/12 (sáb) |                 3 |                     10 |           100.0 |            38.1
 Bruno Henrique Lima    | 05/12 (sáb) |                 1 |                      4 |            75.0 |            13.4
 Carla Mendes Rocha     | 05/12 (sáb) |                 3 |                     10 |            62.5 |            33.9
 Henrique Duarte Araújo | 05/12 (sáb) |                 1 |                      4 |                 |             7.3
 Eduarda Ferreira Costa | 04/12 (sex) |                 1 |                      4 |            75.0 |             9.4
 Diego Alves Pereira    | 03/12 (qui) |                 0 |                      0 |                 |             2.0
 Eduarda Ferreira Costa | 02/12 (qua) |                 1 |                      4 |           100.0 |             8.1
 Isabela Castro Moreira | 02/12 (qua) |                 0 |                      0 |                 |             3.3
 Eduarda Ferreira Costa | 01/12 (ter) |                 1 |                      4 |           100.0 |            11.6
 Eduarda Ferreira Costa | 29/11 (dom) |                 1 |                      4 |           100.0 |            11.6
(10 rows)
```

**Como ler o resultado:** Ana e Carla aparecem hoje com 10 flashcards (o limite). `taxa_acerto_pct` vazia significa que não houve tentativa corrigida naquele dia (ex.: Henrique, aguardando IA; Diego e Isabela, que só ouviram).

**Variação — Para o pitch (uma usuária, 30 dias)**

```sql
WHERE u.email = 'eduarda.costa@example.com'
  AND v.activity_date >= (now() AT TIME ZONE 'America/Sao_Paulo')::date - 29
```

**Para treinar**

- Some os minutos ouvidos por usuário nos últimos 30 dias.
- Ache o dia com mais flashcards respondidos de toda a base.

---

### Q9 — Usuários que nunca responderam nenhum flashcard

| | |
|---|---|
| **Pergunta de negócio** | Quem se cadastrou, mas ainda não usou os flashcards? (campanha de engajamento) |
| **Tipo** | NOT EXISTS (subconsulta aninhada) |
| **Tabelas** | users, flashcard_attempts (na subconsulta) |
| **Tempo medido** | 2.0 ms |

**Conceitos de SQL usados**

- `NOT EXISTS (SELECT 1 ...)` — verdadeiro quando a subconsulta não retorna linhas
- O `SELECT 1` é convenção: o conteúdo não importa, só se existe linha
- Equivale a um `LEFT JOIN ... WHERE fa.id IS NULL` (anti-join)

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 9` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
        usuario         |            email            |  cadastro  
------------------------+-----------------------------+------------
 Isabela Castro Moreira | isabela.moreira@example.com | 08/07/2026
 Diego Alves Pereira    | diego.pereira@example.com   | 15/11/2026
(2 rows)
```

**Como ler o resultado:** Diego (Free, só ouviu parte do primeiro áudio) e Isabela (Pro recém-migrada, só ouviu) nunca responderam flashcards.

**Para treinar**

- Reescreva com `LEFT JOIN flashcard_attempts fa ON ... WHERE fa.id IS NULL` e confirme o mesmo resultado.
- Ache usuários que nunca ouviram nenhum áudio (troque a tabela da subconsulta para `listening_sessions`).

---

### Q10 — Ranking dos áudios mais concluídos

| | |
|---|---|
| **Pergunta de negócio** | Quais episódios são mais concluídos? |
| **Tipo** | JOIN (4 tabelas) + GROUP BY + RANK |
| **Tabelas** | user_progress, audio_contents, sections, categories |
| **Tempo medido** | 4.0 ms |

**Conceitos de SQL usados**

- `GROUP BY a.id` conta conclusões por áudio
- `RANK() OVER (ORDER BY COUNT(*) DESC)` — empates recebem a mesma posição e a próxima pula (1, 1, 3)
- `LIMIT 10` mantém só o top 10

**SQL**

```sql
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
```

**Como testar**

- Terminal: `q 10` (atalho da seção 2)
- Adminer: menu **Comando SQL** → cole o SQL acima → **Executar**

**Resultado de exemplo** (banco de demonstração, 05/12/2026)

```
 posicao |                audio                |                 categoria                 | conclusoes 
---------+-------------------------------------+-------------------------------------------+------------
       1 | Tipos, variáveis e mutabilidade     | Python & Algoritmos e Estruturas de Dados |          3
       1 | Funções, *args e **kwargs           | Python & Algoritmos e Estruturas de Dados |          3
       3 | Compreensões e geradores            | Python & Algoritmos e Estruturas de Dados |          2
       3 | Complexidade e notação Big-O        | Python & Algoritmos e Estruturas de Dados |          2
       3 | Busca binária e ordenação           | Python & Algoritmos e Estruturas de Dados |          2
       3 | Series e DataFrame                  | Análise Exploratória de Dados             |          2
       3 | Limpeza de dados                    | Análise Exploratória de Dados             |          2
       3 | Supervisionado e não supervisionado | Machine Learning                          |          2
       3 | Treino, validação e teste           | Machine Learning                          |          2
       3 | Regressão linear                    | Machine Learning                          |          2
(10 rows)
```

**Como ler o resultado:** Os dois primeiros áudios de Python empatam em 1º lugar (concluídos por Ana, Felipe e João). Depois vem um grande empate na 3ª posição.

**Para treinar**

- Troque `RANK()` por `DENSE_RANK()` e veja a diferença na numeração (1, 1, 2).
- Mostre o ranking de **categorias** mais concluídas.

---

## 4. Checklist de aceite da Etapa 6

- [x] 10 consultas SELECT, cada uma com descrição em PT-BR, SQL e resultado de exemplo
- [x] ≥ 3 com JOIN (Q1, Q2, Q3, Q4, Q10)
- [x] ≥ 2 aninhadas (Q5, Q6, Q9)
- [x] Todas executam em menos de 1 segundo
- [x] Resultados coerentes com as seeds (Etapa 5)
