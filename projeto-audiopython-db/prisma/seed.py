"""
=============================================================================
seed.py — Popula o banco AudioPython com dados de demonstração (Etapa 5)
-----------------------------------------------------------------------------
Como executar (na raiz do projeto, venv ativo):
    prisma db seed            # usa o comando configurado no package.json
    python prisma/seed.py     # equivalente, executando direto

Características:
  - IDEMPOTENTE: toda gravação é um UPSERT por chave fixa. Rodar de novo
    não duplica nada; apenas atualiza os registros para os mesmos valores.
  - DATAS RELATIVAS: as datas são calculadas a partir de "agora" (ou do início
    do mês corrente), para que as consultas de "hoje" e "mês atual" sempre
    tenham dados no dia do pitch. Rodar de novo "rejuvenesce" as datas.
  - FONTE ÚNICA: sql/02_dml_seeds.sql foi gerado a partir deste mesmo
    conjunto de dados (mesmos IDs, mesmos valores e mesmas datas relativas).
  - LGPD/PCI: nenhum CPF, número de cartão (PAN), CVV, senha ou API key em
    claro. CPF só como HMAC + 3 últimos dígitos (pré-calculados), cartão só
    como token "tok_fake_xxxx" + last4, API key só cifrada (bytes simulados).

Volume gerado: 10 usuários, 3 planos, 3 papéis, 9 categorias, 18 seções,
54 áudios, 216 flashcards, ~200 tentativas (uma usuária premium com ~80 nos
últimos 30 dias), sessões, revisões espaçadas, assinaturas e pagamentos.
=============================================================================
"""
from __future__ import annotations

import asyncio
import hashlib
from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal
from typing import Any

# =============================================================================
# 1. TEMPO RELATIVO
# =============================================================================
# Fuso fixo de Brasília (UTC-03:00). O Brasil não tem horário de verão desde 2019.
TZ_BR = timezone(timedelta(hours=-3))


@dataclass(frozen=True)
class T:
    """Instante relativo: 'now' + segundos, ou início do mês (deslocado) + segundos."""

    anchor: str  # "now" ou "month"
    seconds: int
    months: int = 0  # só para anchor="month": 0 = mês atual, -1 = mês anterior

    def __add__(self, delta: timedelta) -> "T":
        return T(self.anchor, self.seconds + int(delta.total_seconds()), self.months)

    def __sub__(self, delta: timedelta) -> "T":
        return self + (-delta)

    def resolve(self, now: datetime) -> datetime:
        """Converte para datetime real (usado pelo seed.py)."""
        if self.anchor == "now":
            return now + timedelta(seconds=self.seconds)
        start = now.astimezone(TZ_BR).replace(day=1, hour=0, minute=0, second=0, microsecond=0)
        for _ in range(-self.months):
            start = (start - timedelta(days=1)).replace(day=1)
        return start + timedelta(seconds=self.seconds)


def ago(days: float = 0, hours: float = 0, minutes: float = 0) -> T:
    """Instante no passado relativo a agora."""
    return T("now", -int(days * 86400 + hours * 3600 + minutes * 60))


def month_at(months: int, day: int, hour: int, minute: int = 0) -> T:
    """Instante ancorado no início de um mês: month_at(-1, 6, 20) = dia 6 do mês passado, 20h."""
    return T("month", (day - 1) * 86400 + hour * 3600 + minute * 60, months)


def h(*parts: Any) -> int:
    """Hash determinístico 0..9999 (substitui aleatoriedade: mesmo resultado sempre)."""
    return int(hashlib.sha256("|".join(map(str, parts)).encode()).hexdigest(), 16) % 10000


def uid(table_code: int, n: int) -> str:
    """UUID fixo e legível: <código da tabela>-0000-4000-8000-<número>."""
    return f"{table_code:08x}-0000-4000-8000-{n:012x}"


# Códigos de tabela usados nos UUIDs fixos
U_USER, U_ADDR, U_RTOK, U_SUB, U_PM, U_PAY, U_KEY = 1, 2, 3, 4, 5, 6, 7
U_PROG, U_LIST, U_FSES, U_ATT, U_RSCH, U_RLOG = 8, 9, 10, 11, 12, 13

# =============================================================================
# 2. CATÁLOGO (9 categorias × 2 seções × 3 áudios × 4 flashcards)
# =============================================================================
# Cada flashcard: (pergunta, resposta esperada, respostas alternativas, dificuldade 1-3)
CATALOG: list[dict[str, Any]] = [
    {"name": "Python & Algoritmos e Estruturas de Dados", "slug": "python-algoritmos-estruturas-de-dados", "is_free": True,
     "description": "Fundamentos da linguagem Python e algoritmos clássicos com análise de complexidade.",
     "sections": [
        {"name": "Fundamentos de Python", "audios": [
            ("Tipos, variáveis e mutabilidade", "https://docs.python.org/3/library/stdtypes.html", "Python 3.12", [
                ("Qual a diferença entre lista e tupla em Python?", "Lista é mutável e tupla é imutável", ["A tupla não pode ser alterada depois de criada"], 1),
                ("O que a função type() retorna?", "O tipo (classe) do objeto", ["A classe do objeto"], 1),
                ("Strings em Python são mutáveis?", "Não, strings são imutáveis", ["Não"], 1),
                ("O que acontece ao fazer b = a quando a é uma lista?", "b passa a referenciar a mesma lista que a", ["As duas variáveis apontam para o mesmo objeto"], 2)]),
            ("Funções, *args e **kwargs", "https://docs.python.org/3/tutorial/controlflow.html#defining-functions", "Python 3.12", [
                ("Para que serve *args?", "Receber um número variável de argumentos posicionais, como tupla", [], 2),
                ("Para que serve **kwargs?", "Receber argumentos nomeados variáveis, como dicionário", [], 2),
                ("Por que evitar uma lista como valor padrão de parâmetro?", "O valor padrão é criado uma única vez e compartilhado entre chamadas", ["É avaliado só na definição da função"], 3),
                ("O que uma função sem return devolve?", "None", [], 1)]),
            ("Compreensões e geradores", "https://docs.python.org/3/tutorial/datastructures.html#list-comprehensions", "Python 3.12", [
                ("Escreva uma list comprehension com os quadrados de 0 a 4", "[x**2 for x in range(5)]", ["[x*x for x in range(5)]"], 1),
                ("Qual a vantagem de um gerador sobre uma lista?", "Produz valores sob demanda, economizando memória", ["Avaliação preguiçosa"], 2),
                ("Que palavra-chave transforma uma função em gerador?", "yield", [], 1),
                ("Como criar uma expressão geradora?", "Usando parênteses em vez de colchetes: (x for x in it)", [], 2)]),
        ]},
        {"name": "Algoritmos e Estruturas de Dados", "audios": [
            ("Complexidade e notação Big-O", "https://wiki.python.org/moin/TimeComplexity", "Python 3.12", [
                ("O que a notação Big-O descreve?", "Como o custo cresce em função do tamanho da entrada, no pior caso", [], 2),
                ("Qual a complexidade média da busca de uma chave em um dict?", "O(1)", ["Constante"], 2),
                ("Qual a complexidade de procurar um item numa lista com o operador in?", "O(n)", ["Linear"], 1),
                ("Para n grande, o que é mais eficiente: O(n log n) ou O(n²)?", "O(n log n)", [], 1)]),
            ("Busca binária e ordenação", "https://docs.python.org/3/library/bisect.html", "Python 3.12", [
                ("Qual o pré-requisito da busca binária?", "A sequência precisa estar ordenada", [], 1),
                ("Qual a complexidade da busca binária?", "O(log n)", ["Logarítmica"], 2),
                ("Que algoritmo a função sorted() do Python usa?", "Timsort", [], 3),
                ("O que o módulo bisect oferece?", "Busca e inserção em listas ordenadas usando busca binária", [], 2)]),
            ("Pilhas, filas e deque", "https://docs.python.org/3/library/collections.html#collections.deque", "Python 3.12", [
                ("Qual o princípio de funcionamento de uma pilha?", "LIFO: o último a entrar é o primeiro a sair", ["LIFO"], 1),
                ("Qual o princípio de funcionamento de uma fila?", "FIFO: o primeiro a entrar é o primeiro a sair", ["FIFO"], 1),
                ("Por que usar collections.deque para filas?", "Inserção e remoção nas duas pontas em O(1)", ["popleft é O(1)"], 2),
                ("Qual o custo de list.pop(0)?", "O(n), porque desloca todos os elementos", [], 3)]),
        ]},
    ]},
    {"name": "Bancos de Dados", "slug": "bancos-de-dados", "is_free": True,
     "description": "Modelagem relacional, integridade e SQL do básico às subconsultas.",
     "sections": [
        {"name": "Modelagem relacional", "audios": [
            ("Modelo ER e cardinalidades", "https://www.postgresql.org/docs/16/ddl.html", "PostgreSQL 16", [
                ("O que é uma entidade no modelo ER?", "Um objeto do mundo real sobre o qual se guardam dados", [], 1),
                ("Como implementar um relacionamento N:N no modelo relacional?", "Com uma tabela associativa contendo as duas chaves estrangeiras", ["Com uma tabela intermediária"], 2),
                ("O que representa a cardinalidade 1:N?", "Um registro de A se relaciona com vários de B, e cada B com um único A", [], 2),
                ("Como mapear um atributo multivalorado?", "Em uma tabela separada ligada por chave estrangeira", ["Com um array"], 3)]),
            ("Chaves e integridade", "https://www.postgresql.org/docs/16/ddl-constraints.html", "PostgreSQL 16", [
                ("Para que serve uma chave primária?", "Identificar unicamente cada linha da tabela", [], 1),
                ("O que uma chave estrangeira garante?", "Que o valor exista na tabela referenciada (integridade referencial)", [], 2),
                ("Qual a diferença entre ON DELETE CASCADE e RESTRICT?", "CASCADE apaga as linhas filhas junto; RESTRICT impede apagar o pai que tem filhas", [], 2),
                ("O que faz uma restrição CHECK?", "Valida uma condição em cada linha inserida ou alterada", [], 1)]),
            ("Normalização", "https://www.postgresql.org/docs/16/ddl-basics.html", "PostgreSQL 16", [
                ("O que exige a primeira forma normal?", "Atributos atômicos, sem grupos repetitivos", [], 2),
                ("O que a segunda forma normal elimina?", "Dependências parciais da chave primária composta", [], 3),
                ("O que a terceira forma normal elimina?", "Dependências transitivas entre atributos não chave", [], 3),
                ("Por que às vezes se desnormaliza?", "Para ganhar desempenho de leitura aceitando redundância controlada", [], 2)]),
        ]},
        {"name": "SQL na prática", "audios": [
            ("SELECT, filtros e ordenação", "https://www.postgresql.org/docs/16/queries-overview.html", "PostgreSQL 16", [
                ("Qual cláusula filtra linhas antes do agrupamento?", "WHERE", [], 1),
                ("Como ordenar do maior para o menor?", "ORDER BY coluna DESC", [], 1),
                ("Para que serve LIMIT?", "Limitar a quantidade de linhas retornadas", [], 1),
                ("Como remover linhas duplicadas do resultado?", "SELECT DISTINCT", [], 1)]),
            ("JOINs", "https://www.postgresql.org/docs/16/queries-table-expressions.html", "PostgreSQL 16", [
                ("O que retorna um INNER JOIN?", "Apenas as linhas com correspondência nas duas tabelas", [], 1),
                ("O que retorna um LEFT JOIN?", "Todas as linhas da tabela da esquerda, com NULL onde não há correspondência", [], 2),
                ("Como achar registros sem correspondência usando LEFT JOIN?", "Filtrando WHERE coluna_da_direita IS NULL", [], 3),
                ("O que é um self join?", "A junção de uma tabela com ela mesma", [], 2)]),
            ("Agregações e subconsultas", "https://www.postgresql.org/docs/16/functions-aggregate.html", "PostgreSQL 16", [
                ("Qual a diferença entre WHERE e HAVING?", "WHERE filtra linhas; HAVING filtra grupos depois do GROUP BY", [], 2),
                ("COUNT(*) e COUNT(coluna) contam a mesma coisa?", "Não: COUNT(coluna) ignora valores NULL", [], 2),
                ("O que é uma subconsulta correlacionada?", "Uma subconsulta que referencia colunas da consulta externa", [], 3),
                ("Quando usar NOT EXISTS?", "Para verificar a ausência de linhas relacionadas", [], 2)]),
        ]},
    ]},
    {"name": "Bancos de Dados Vetoriais", "slug": "bancos-de-dados-vetoriais", "is_free": False,
     "description": "Embeddings, métricas de similaridade, índices ANN e busca semântica.",
     "sections": [
        {"name": "Embeddings e similaridade", "audios": [
            ("O que são embeddings", "https://github.com/pgvector/pgvector", "pgvector 0.7", [
                ("O que é um embedding?", "Uma representação numérica (vetor) que captura o significado de um dado", [], 1),
                ("Textos com significado parecido geram vetores como?", "Próximos no espaço vetorial", [], 1),
                ("O que define a dimensão de um embedding?", "O modelo que o gera", [], 2),
                ("Embeddings servem apenas para texto?", "Não: também para imagens, áudio e outros dados", [], 1)]),
            ("Métricas de distância", "https://github.com/pgvector/pgvector#querying", "pgvector 0.7", [
                ("O que mede a similaridade de cosseno?", "O ângulo entre dois vetores, ignorando o tamanho deles", [], 2),
                ("Qual operador do pgvector calcula a distância euclidiana?", "<->", [], 3),
                ("Qual operador do pgvector calcula a distância de cosseno?", "<=>", [], 3),
                ("Por que normalizar vetores?", "Para que produto interno e cosseno fiquem equivalentes", [], 3)]),
            ("Busca semântica", "https://github.com/pgvector/pgvector", "pgvector 0.7", [
                ("Qual a diferença entre busca por palavra-chave e busca semântica?", "A semântica compara significado; a por palavra-chave compara termos exatos", [], 1),
                ("O que é k-NN?", "A busca dos k vizinhos mais próximos de um vetor", [], 2),
                ("O que é RAG?", "Geração aumentada por recuperação: buscar contexto relevante e entregá-lo ao modelo", [], 2),
                ("Por que dividir documentos em chunks?", "Para gerar embeddings de trechos focados que caibam no contexto do modelo", [], 2)]),
        ]},
        {"name": "Índices e ferramentas", "audios": [
            ("Índices ANN: HNSW e IVFFlat", "https://github.com/pgvector/pgvector#indexing", "pgvector 0.7", [
                ("O que significa ANN?", "Approximate Nearest Neighbor: vizinho mais próximo aproximado", [], 2),
                ("Qual a vantagem do índice HNSW?", "Bom equilíbrio entre velocidade de busca e recall", [], 3),
                ("Como o IVFFlat funciona?", "Divide os vetores em listas (clusters) e busca só nas mais próximas", [], 3),
                ("Qual o custo de usar um índice aproximado?", "Ele pode não retornar exatamente os vizinhos mais próximos", [], 2)]),
            ("pgvector na prática", "https://github.com/pgvector/pgvector#getting-started", "pgvector 0.7", [
                ("Como habilitar o pgvector no PostgreSQL?", "CREATE EXTENSION vector", [], 1),
                ("Como declarar uma coluna de embedding com 1536 dimensões?", "embedding vector(1536)", [], 2),
                ("Como ordenar os resultados pelos mais parecidos?", "ORDER BY embedding <-> vetor_da_consulta LIMIT k", [], 2),
                ("Qual a vantagem de guardar vetores no próprio Postgres?", "Combinar busca vetorial com filtros e JOINs relacionais", [], 2)]),
            ("Bancos vetoriais dedicados", "https://qdrant.tech/documentation/", "Qdrant 1.10", [
                ("Cite um banco de dados vetorial dedicado", "Qdrant", ["Pinecone", "Milvus", "Weaviate", "Chroma"], 1),
                ("O que é filtragem por metadados?", "Restringir a busca vetorial por atributos como categoria ou data", [], 2),
                ("O que é busca híbrida?", "Combinar busca vetorial com busca por palavras-chave", [], 2),
                ("Quando um banco vetorial dedicado compensa?", "Com volumes muito grandes de vetores ou alta taxa de consultas", [], 3)]),
        ]},
    ]},
    {"name": "Análise Exploratória de Dados", "slug": "analise-exploratoria-de-dados", "is_free": True,
     "description": "pandas, limpeza, agrupamentos, estatística descritiva e visualização.",
     "sections": [
        {"name": "pandas essencial", "audios": [
            ("Series e DataFrame", "https://pandas.pydata.org/docs/user_guide/dsintro.html", "pandas 2.2", [
                ("O que é um DataFrame?", "Uma tabela bidimensional com colunas rotuladas", [], 1),
                ("Como ler um arquivo CSV com pandas?", "pd.read_csv(\"arquivo.csv\")", [], 1),
                ("Para que servem head() e info()?", "Ver as primeiras linhas e o resumo de tipos e valores nulos", [], 1),
                ("Qual a diferença entre loc e iloc?", "loc seleciona por rótulo; iloc seleciona por posição", [], 2)]),
            ("Limpeza de dados", "https://pandas.pydata.org/docs/user_guide/missing_data.html", "pandas 2.2", [
                ("Como contar valores nulos por coluna?", "df.isna().sum()", ["df.isnull().sum()"], 1),
                ("O que faz o método dropna()?", "Remove linhas ou colunas com valores nulos", [], 1),
                ("Quando preferir fillna em vez de dropna?", "Quando remover as linhas perderia dados demais", [], 2),
                ("Como remover linhas duplicadas?", "df.drop_duplicates()", [], 1)]),
            ("Agrupamentos", "https://pandas.pydata.org/docs/user_guide/groupby.html", "pandas 2.2", [
                ("O que o groupby faz?", "Divide os dados em grupos para aplicar agregações", [], 1),
                ("Como calcular a média de vendas por região?", "df.groupby(\"regiao\")[\"vendas\"].mean()", [], 2),
                ("Para que serve o método agg?", "Aplicar várias agregações de uma vez", [], 2),
                ("O que pivot_table produz?", "Uma tabela dinâmica com agregação por linhas e colunas", [], 2)]),
        ]},
        {"name": "Estatística e visualização", "audios": [
            ("Estatística descritiva", "https://pandas.pydata.org/docs/reference/api/pandas.DataFrame.describe.html", "pandas 2.2", [
                ("Qual a diferença entre média e mediana?", "A mediana é o valor central e é menos sensível a outliers", [], 1),
                ("O que mede o desvio padrão?", "A dispersão dos valores em torno da média", [], 2),
                ("O que o método describe() retorna?", "Contagem, média, desvio padrão, mínimo, quartis e máximo", [], 1),
                ("O que é o IQR?", "O intervalo interquartil: Q3 menos Q1", [], 2)]),
            ("Visualização de dados", "https://seaborn.pydata.org/tutorial.html", "seaborn 0.13", [
                ("Qual gráfico mostra a distribuição de uma variável?", "Histograma", [], 1),
                ("Qual gráfico relaciona duas variáveis numéricas?", "Gráfico de dispersão (scatter)", ["Scatter plot"], 1),
                ("Para que serve o boxplot?", "Mostrar mediana, quartis e outliers", [], 2),
                ("Quando usar um gráfico de barras?", "Para comparar valores entre categorias", [], 1)]),
            ("Correlação e outliers", "https://pandas.pydata.org/docs/reference/api/pandas.DataFrame.corr.html", "pandas 2.2", [
                ("O que indica uma correlação de Pearson próxima de -1?", "Forte relação linear negativa", [], 2),
                ("Correlação implica causalidade?", "Não", [], 1),
                ("Como detectar outliers pela regra do IQR?", "Valores abaixo de Q1 - 1,5×IQR ou acima de Q3 + 1,5×IQR", [], 3),
                ("Como calcular a matriz de correlação no pandas?", "df.corr()", [], 1)]),
        ]},
    ]},
    {"name": "Web Scraping & Automação", "slug": "web-scraping-automacao", "is_free": False,
     "description": "Requisições HTTP, parsing de HTML, páginas dinâmicas e automação responsável.",
     "sections": [
        {"name": "Requisições e parsing", "audios": [
            ("HTTP com requests", "https://requests.readthedocs.io/en/latest/user/quickstart/", "requests 2.32", [
                ("Como fazer uma requisição GET com requests?", "requests.get(url)", [], 1),
                ("O que significa o status HTTP 404?", "Recurso não encontrado", [], 1),
                ("Por que definir timeout nas requisições?", "Para a requisição não ficar presa indefinidamente", [], 2),
                ("Como enviar parâmetros de consulta (query string)?", "requests.get(url, params={...})", [], 2)]),
            ("Parsing com BeautifulSoup", "https://www.crummy.com/software/BeautifulSoup/bs4/doc/", "beautifulsoup4 4.12", [
                ("Qual a diferença entre find e find_all?", "find retorna o primeiro elemento; find_all retorna todos", [], 1),
                ("Como selecionar elementos por seletor CSS?", "soup.select(\"seletor\")", [], 2),
                ("Como obter o texto de um elemento?", "elemento.get_text()", [], 1),
                ("Como ler o atributo href de um link?", "link.get(\"href\")", ["link[\"href\"]"], 1)]),
            ("Boas práticas e ética", "https://www.rfc-editor.org/rfc/rfc9309", "RFC 9309", [
                ("Para que serve o arquivo robots.txt?", "Indicar quais caminhos os robôs podem acessar", [], 1),
                ("Por que limitar a taxa de requisições?", "Para não sobrecarregar o servidor", [], 1),
                ("O que é o cabeçalho User-Agent?", "O cabeçalho que identifica o cliente que faz a requisição", [], 2),
                ("Coletar dados pessoais exige atenção a qual lei brasileira?", "LGPD", ["Lei Geral de Proteção de Dados"], 2)]),
        ]},
        {"name": "Automação", "audios": [
            ("Páginas dinâmicas com Playwright", "https://playwright.dev/python/docs/intro", "Playwright 1.45", [
                ("Por que requests não basta em páginas dinâmicas?", "O conteúdo é gerado por JavaScript no navegador", [], 2),
                ("O que o Playwright controla?", "Um navegador real, de forma programática", [], 1),
                ("Como esperar um elemento aparecer na página?", "page.wait_for_selector(\"seletor\")", [], 2),
                ("O que é o modo headless?", "Executar o navegador sem interface gráfica", [], 1)]),
            ("APIs e paginação", "https://developer.mozilla.org/pt-BR/docs/Web/HTTP/Status/429", "MDN", [
                ("Por que preferir uma API ao scraping?", "Dados estruturados, estáveis e com permissão de uso", [], 1),
                ("O que é paginação?", "A divisão dos resultados em páginas", [], 1),
                ("O que significa o status HTTP 429?", "Muitas requisições: o limite de taxa foi atingido", [], 2),
                ("O que é backoff exponencial?", "Aumentar o intervalo entre novas tentativas a cada falha", [], 3)]),
            ("Agendamento e robustez", "https://man7.org/linux/man-pages/man5/crontab.5.html", "Linux man-pages", [
                ("Como agendar um script periódico no Linux?", "Com o cron", ["crontab"], 1),
                ("Por que registrar logs em um scraper?", "Para diagnosticar falhas e mudanças no site", [], 1),
                ("O que torna um scraper frágil?", "Depender de seletores que mudam com o layout do site", [], 2),
                ("O que é idempotência em uma coleta de dados?", "Executar de novo não duplica nem corrompe os dados", [], 3)]),
        ]},
    ]},
    {"name": "Machine Learning", "slug": "machine-learning", "is_free": False,
     "description": "Aprendizado supervisionado, validação, modelos clássicos e métricas com scikit-learn.",
     "sections": [
        {"name": "Fundamentos", "audios": [
            ("Supervisionado e não supervisionado", "https://scikit-learn.org/stable/tutorial/basic/tutorial.html", "scikit-learn 1.5", [
                ("Qual a diferença entre aprendizado supervisionado e não supervisionado?", "O supervisionado usa dados rotulados; o não supervisionado não", [], 1),
                ("O que um modelo de classificação prevê?", "Uma categoria (classe)", [], 1),
                ("O que um modelo de regressão prevê?", "Um valor numérico contínuo", [], 1),
                ("Cite um algoritmo não supervisionado", "K-means", ["DBSCAN", "PCA"], 1)]),
            ("Treino, validação e teste", "https://scikit-learn.org/stable/modules/cross_validation.html", "scikit-learn 1.5", [
                ("Por que separar dados de treino e de teste?", "Para avaliar o modelo em dados que ele não viu", [], 1),
                ("O que é overfitting?", "O modelo decora o treino e generaliza mal", [], 2),
                ("O que é validação cruzada k-fold?", "Dividir os dados em k partes e treinar e avaliar k vezes, alternando a parte de teste", [], 2),
                ("O que é vazamento de dados (data leakage)?", "Informação do teste ou do futuro contaminando o treino", [], 3)]),
            ("Regressão linear", "https://scikit-learn.org/stable/modules/linear_model.html", "scikit-learn 1.5", [
                ("O que a regressão linear minimiza?", "A soma dos erros quadráticos", ["O erro quadrático médio", "MSE"], 2),
                ("O que o coeficiente de uma variável indica?", "Quanto a previsão muda quando a variável aumenta uma unidade", [], 2),
                ("O que mede o R²?", "A proporção da variância explicada pelo modelo", [], 2),
                ("Para que serve a regularização Ridge?", "Penalizar coeficientes grandes e reduzir overfitting", [], 3)]),
        ]},
        {"name": "Modelos e métricas", "audios": [
            ("Árvores e florestas aleatórias", "https://scikit-learn.org/stable/modules/ensemble.html", "scikit-learn 1.5", [
                ("Como uma árvore de decisão toma decisões?", "Por divisões sucessivas baseadas em condições sobre as variáveis", [], 1),
                ("O que é uma random forest?", "Um conjunto de árvores treinadas em amostras diferentes, combinadas por votação", [], 2),
                ("O que é bagging?", "Treinar modelos em amostras bootstrap e combinar suas previsões", [], 3),
                ("Por que árvores muito profundas tendem a overfitting?", "Elas se ajustam demais aos detalhes do treino", [], 2)]),
            ("Métricas de classificação", "https://scikit-learn.org/stable/modules/model_evaluation.html", "scikit-learn 1.5", [
                ("O que é acurácia?", "A proporção de previsões corretas", [], 1),
                ("O que mede a precisão (precision)?", "Dos previstos como positivos, quantos são realmente positivos", [], 2),
                ("O que mede o recall?", "Dos positivos reais, quantos o modelo encontrou", [], 2),
                ("Por que a acurácia engana em dados desbalanceados?", "Prever sempre a classe majoritária já dá acurácia alta", [], 3)]),
            ("Pré-processamento e pipelines", "https://scikit-learn.org/stable/modules/compose.html", "scikit-learn 1.5", [
                ("Por que padronizar as variáveis?", "Para que algoritmos sensíveis à escala tratem as variáveis de forma justa", [], 2),
                ("O que faz o OneHotEncoder?", "Transforma categorias em colunas binárias", [], 2),
                ("Para que serve o Pipeline do scikit-learn?", "Encadear pré-processamento e modelo, evitando vazamento de dados", [], 2),
                ("Em quais dados o scaler deve ser ajustado (fit)?", "Apenas nos dados de treino", [], 3)]),
        ]},
    ]},
    {"name": "Deep Learning", "slug": "deep-learning", "is_free": False,
     "description": "Redes neurais, treinamento com PyTorch e arquiteturas CNN, RNN e Transformers.",
     "sections": [
        {"name": "Redes neurais", "audios": [
            ("Perceptron e funções de ativação", "https://pytorch.org/docs/stable/nn.html", "PyTorch 2.4", [
                ("O que é um neurônio artificial?", "Uma soma ponderada das entradas mais um viés, passada por uma função de ativação", [], 1),
                ("Por que usar funções de ativação não lineares?", "Para a rede aprender relações não lineares", [], 2),
                ("O que a função ReLU retorna?", "max(0, x)", [], 1),
                ("Onde se usa a softmax?", "Na saída de classificação multiclasse, para gerar probabilidades", [], 2)]),
            ("Backpropagation e gradiente", "https://pytorch.org/tutorials/beginner/basics/autogradqs_tutorial.html", "PyTorch 2.4", [
                ("O que o backpropagation calcula?", "Os gradientes da função de perda em relação aos pesos", [], 2),
                ("O que é a taxa de aprendizado?", "O tamanho do passo na atualização dos pesos", ["Learning rate"], 1),
                ("O que acontece com uma taxa de aprendizado alta demais?", "O treino oscila ou diverge", [], 2),
                ("O que é uma época?", "Uma passagem completa por todo o conjunto de treino", [], 1)]),
            ("Treinando com PyTorch", "https://pytorch.org/tutorials/beginner/basics/optimization_tutorial.html", "PyTorch 2.4", [
                ("Para que serve optimizer.zero_grad()?", "Zerar os gradientes acumulados no passo anterior", [], 2),
                ("O que loss.backward() faz?", "Calcula os gradientes via autograd", [], 2),
                ("O que é um DataLoader?", "Um iterador que entrega os dados em lotes, com embaralhamento opcional", [], 1),
                ("Por que chamar model.eval() na avaliação?", "Para desativar o dropout e usar estatísticas fixas no batch norm", [], 3)]),
        ]},
        {"name": "Arquiteturas", "audios": [
            ("Redes convolucionais", "https://pytorch.org/docs/stable/generated/torch.nn.Conv2d.html", "PyTorch 2.4", [
                ("Para que tipo de dado as CNNs são indicadas?", "Imagens e dados com estrutura espacial", [], 1),
                ("O que faz uma camada convolucional?", "Aplica filtros que detectam padrões locais", [], 2),
                ("Para que serve o pooling?", "Reduzir a dimensão espacial mantendo a informação relevante", [], 2),
                ("O que é transfer learning?", "Reaproveitar um modelo pré-treinado em uma nova tarefa", [], 2)]),
            ("Redes recorrentes e sequências", "https://pytorch.org/docs/stable/generated/torch.nn.LSTM.html", "PyTorch 2.4", [
                ("Para que servem as redes recorrentes (RNNs)?", "Processar sequências, como texto e séries temporais", [], 1),
                ("Que problema a LSTM ameniza?", "O desaparecimento do gradiente em sequências longas", [], 3),
                ("O que é tokenização?", "Dividir o texto em unidades menores (tokens)", [], 1),
                ("Por que os Transformers substituíram as RNNs em PLN?", "Processam a sequência em paralelo usando atenção", [], 3)]),
            ("Transformers e atenção", "https://pytorch.org/docs/stable/generated/torch.nn.Transformer.html", "PyTorch 2.4", [
                ("O que o mecanismo de atenção faz?", "Pondera a relevância de cada token para os demais", [], 2),
                ("O que é self-attention?", "A atenção de uma sequência sobre ela mesma", [], 2),
                ("O que é fine-tuning?", "Ajustar um modelo pré-treinado com dados específicos", [], 1),
                ("Para que serve o positional encoding?", "Informar a posição dos tokens, já que a atenção não tem noção de ordem", [], 3)]),
        ]},
    ]},
    {"name": "Desenvolvimento Backend", "slug": "desenvolvimento-backend", "is_free": False,
     "description": "HTTP, APIs com FastAPI, segurança, acesso a dados, cache, filas e deploy.",
     "sections": [
        {"name": "APIs", "audios": [
            ("HTTP e REST", "https://developer.mozilla.org/pt-BR/docs/Web/HTTP/Methods", "MDN", [
                ("Qual método HTTP é usado para criar recursos?", "POST", [], 1),
                ("O que significa um método HTTP ser idempotente?", "Repetir a requisição produz o mesmo efeito", [], 2),
                ("O que indica o status HTTP 201?", "Recurso criado", ["Created"], 1),
                ("Qual a diferença entre PUT e PATCH?", "PUT substitui o recurso; PATCH altera parcialmente", [], 2)]),
            ("APIs com FastAPI", "https://fastapi.tiangolo.com/tutorial/", "FastAPI 0.111", [
                ("Como o FastAPI valida os dados de entrada?", "Com modelos Pydantic e type hints", [], 2),
                ("Onde fica a documentação automática do FastAPI?", "Em /docs (Swagger UI)", [], 1),
                ("Como declarar um parâmetro de rota?", "Com {nome} no caminho e um parâmetro de mesmo nome na função", [], 1),
                ("Para que serve o Depends?", "Injeção de dependências, como sessão do banco ou autenticação", [], 3)]),
            ("Autenticação e segurança", "https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html", "OWASP", [
                ("Como armazenar senhas com segurança?", "Com hash lento e salt, como bcrypt ou argon2", [], 2),
                ("O que é um JWT?", "Um token assinado com claims, usado para autenticação", [], 2),
                ("Para que serve o refresh token?", "Obter novos access tokens sem fazer login de novo", [], 2),
                ("Como evitar SQL injection?", "Usando consultas parametrizadas", ["Prepared statements"], 3)]),
        ]},
        {"name": "Arquitetura", "audios": [
            ("ORMs e acesso a dados", "https://docs.sqlalchemy.org/en/20/orm/", "SQLAlchemy 2.0", [
                ("O que é um ORM?", "Um mapeamento entre objetos da linguagem e tabelas do banco", [], 1),
                ("O que é o problema N+1?", "Fazer uma consulta extra para cada item de uma lista", [], 3),
                ("Para que servem as migrations?", "Versionar e aplicar mudanças no schema do banco", [], 2),
                ("O que é uma transação?", "Um conjunto de operações executado de forma atômica", [], 2)]),
            ("Cache e filas", "https://redis.io/docs/latest/develop/", "Redis 7.4", [
                ("Para que serve um cache como o Redis?", "Guardar resultados frequentes em memória para responder mais rápido", [], 1),
                ("O que é invalidação de cache?", "Remover ou atualizar dados do cache quando a fonte muda", [], 2),
                ("Por que usar uma fila de mensagens?", "Processar tarefas de forma assíncrona e desacoplada", [], 2),
                ("O que é um worker?", "Um processo que consome e executa tarefas da fila", [], 1)]),
            ("Testes e deploy", "https://docs.docker.com/get-started/", "Docker 27", [
                ("Qual a diferença entre teste unitário e teste de integração?", "O unitário testa uma parte isolada; o de integração testa partes funcionando juntas", [], 1),
                ("Para que serve um container Docker?", "Empacotar a aplicação com suas dependências", [], 1),
                ("O que é CI/CD?", "Integração e entrega contínuas: testar e publicar automaticamente", [], 2),
                ("Por que guardar configurações em variáveis de ambiente?", "Para separar segredos e configuração do código", [], 2)]),
        ]},
    ]},
    {"name": "Big Data", "slug": "big-data", "is_free": False,
     "description": "Processamento distribuído, formatos colunares, Spark e pipelines de streaming.",
     "sections": [
        {"name": "Fundamentos", "audios": [
            ("Os Vs do Big Data", "https://spark.apache.org/docs/latest/", "Spark 3.5", [
                ("Quais são os 3 Vs clássicos do Big Data?", "Volume, velocidade e variedade", [], 1),
                ("O que é escalabilidade horizontal?", "Adicionar mais máquinas em vez de máquinas maiores", [], 2),
                ("Qual a diferença entre processamento em lote e em streaming?", "Lote processa blocos acumulados; streaming processa eventos contínuos", [], 2),
                ("O que é um data lake?", "Um repositório que guarda dados brutos em vários formatos", [], 1)]),
            ("Armazenamento distribuído e formatos", "https://parquet.apache.org/docs/", "Parquet 2.10", [
                ("Por que o Parquet é eficiente para análise?", "É colunar e comprimido: lê só as colunas necessárias", [], 2),
                ("O que é particionamento de dados?", "Dividir os dados por uma chave, como data, para ler menos", [], 2),
                ("O que o HDFS faz?", "Armazena arquivos distribuídos em blocos replicados", [], 2),
                ("Por que replicar blocos de dados?", "Para ter tolerância a falhas", [], 1)]),
            ("MapReduce", "https://hadoop.apache.org/docs/stable/hadoop-mapreduce-client/hadoop-mapreduce-client-core/MapReduceTutorial.html", "Hadoop 3.4", [
                ("Quais são as duas fases do MapReduce?", "Map e Reduce", [], 1),
                ("O que acontece na etapa de shuffle?", "Os dados são agrupados por chave entre as fases", [], 3),
                ("Qual a ideia de levar o processamento até os dados?", "Evitar mover grandes volumes pela rede", [], 2),
                ("Qual o exemplo clássico de MapReduce?", "Contagem de palavras", ["Word count"], 1)]),
        ]},
        {"name": "Spark e streaming", "audios": [
            ("Spark e DataFrames", "https://spark.apache.org/docs/latest/sql-programming-guide.html", "Spark 3.5", [
                ("Por que o Spark é mais rápido que o MapReduce clássico?", "Porque processa os dados em memória", [], 1),
                ("O que é uma transformação lazy no Spark?", "Ela só é executada quando uma ação é chamada", [], 2),
                ("Cite uma ação no Spark", "count()", ["collect()", "show()"], 1),
                ("O que é o PySpark?", "A API Python do Spark", [], 1)]),
            ("Spark SQL e otimização", "https://spark.apache.org/docs/latest/sql-performance-tuning.html", "Spark 3.5", [
                ("Como executar SQL sobre um DataFrame do Spark?", "Registrando uma view temporária e usando spark.sql()", [], 2),
                ("O que faz o otimizador Catalyst?", "Otimiza os planos lógico e físico das consultas", [], 3),
                ("O que é um broadcast join?", "Enviar a tabela pequena a todos os nós para evitar shuffle", [], 3),
                ("Por que evitar collect() em dados grandes?", "Traz tudo para o driver e pode estourar a memória", [], 2)]),
            ("Streaming e pipelines", "https://kafka.apache.org/documentation/", "Kafka 3.7", [
                ("O que o Apache Kafka faz?", "É uma plataforma distribuída de streaming de eventos", [], 2),
                ("O que é um tópico no Kafka?", "Um canal nomeado onde eventos são publicados", [], 1),
                ("Qual a diferença entre ETL e ELT?", "No ELT a transformação acontece depois da carga no destino", [], 2),
                ("O que é um orquestrador como o Airflow?", "Uma ferramenta que agenda e monitora pipelines (DAGs)", [], 2)]),
        ]},
    ]},
]

# =============================================================================
# 3. USUÁRIOS (10): 4 free, 3 premium, 2 pro, 1 inativo
# =============================================================================
# Senha de demonstração de TODOS os usuários: "Senha@123" (hash bcrypt pré-calculado).
PASSWORD_HASH = "$2a$10$rjKMw5cQ3qfBxLC8Xum54eVLO7.1uBzEITkLngcqVbyDmWJwBzyn."

# cpf: (HMAC-SHA256 do CPF com a chave da aplicação, 3 últimos dígitos) — CPFs fictícios;
# o número em claro NÃO aparece em nenhum arquivo do projeto (LGPD).
USERS: list[dict[str, Any]] = [
    {"no": 1, "full_name": "Ana Beatriz Souza", "email": "ana.souza@example.com", "phone": "+5511987650001", "birth_date": date(2001, 3, 14),
     "cpf": ("7b963357b29d21dfbf5bf588fe964f2e95f838bae3a1542f1b6ff163c96992a3", "803"), "roles": ["student"], "signup_days": 200},
    {"no": 2, "full_name": "Bruno Henrique Lima", "email": "bruno.lima@example.com", "phone": "+5521998760002", "birth_date": date(1997, 8, 2),
     "cpf": None, "roles": ["student", "support"], "signup_days": 150},
    {"no": 3, "full_name": "Carla Mendes Rocha", "email": "carla.rocha@example.com", "phone": None, "birth_date": date(1994, 11, 23),
     "cpf": ("e5c02f0755c984d8c89cf4015dd4114a25589d3cfe68e13672c07330b82cfc16", "917"), "roles": ["student"], "signup_days": 240},
    {"no": 4, "full_name": "Diego Alves Pereira", "email": "diego.pereira@example.com", "phone": "+5531987650004", "birth_date": None,
     "cpf": None, "roles": ["student"], "signup_days": 20},
    {"no": 5, "full_name": "Eduarda Ferreira Costa", "email": "eduarda.costa@example.com", "phone": "+5511976540005", "birth_date": date(1999, 5, 30),
     "cpf": ("a1d6e0825df7c5fa62b9a938494fd1e93d6ee9835a26881f5fce6430d9756b0e", "350"), "roles": ["student"], "signup_days": 300},
    {"no": 6, "full_name": "Felipe Nogueira Martins", "email": "felipe.martins@example.com", "phone": "+5541991230006", "birth_date": date(1990, 1, 9),
     "cpf": ("d856b978eaf897a81f38f1f673fca2f58f0b71d0cb1a0bc1644c7d6e6574cef2", "177"), "roles": ["student", "admin"], "signup_days": 180},
    {"no": 7, "full_name": "Gabriela Ribeiro Santos", "email": "gabriela.santos@example.com", "phone": "+5571988880007", "birth_date": date(2003, 7, 18),
     "cpf": None, "roles": ["student"], "signup_days": 90},
    {"no": 8, "full_name": "Henrique Duarte Araújo", "email": "henrique.araujo@example.com", "phone": "+5511955550008", "birth_date": date(1988, 12, 1),
     "cpf": ("5c8680ff26eb05321f05759c5fee1c507455207d0836ae6bc1ac0ca6c0428278", "072"), "roles": ["student"], "signup_days": 200},
    {"no": 9, "full_name": "Isabela Castro Moreira", "email": "isabela.moreira@example.com", "phone": "+5551977770009", "birth_date": date(1996, 4, 25),
     "cpf": None, "roles": ["student"], "signup_days": 150},
    {"no": 10, "full_name": "João Pedro Barbosa", "email": "joao.barbosa@example.com", "phone": "+5561966660010", "birth_date": date(1985, 9, 12),
     "cpf": ("bff871b5dde0c8900e55530b16c369f96a7f4d02176b0d4976c6212b983241ab", "757"), "roles": ["student"], "signup_days": 330,
     "inactive_since_days": 150},
]

PLANS = [  # (id, code, name, price_cents, flashcard_limit, has_full_content, allows_own_api_key)
    (1, "free", "Free", 0, 10, False, False),
    (2, "premium", "Premium", 2990, 300, True, False),
    (3, "pro", "Pro", 5990, None, True, True),
]
PLAN_ID = {p[1]: p[0] for p in PLANS}
PLAN_PRICE = {p[1]: p[3] for p in PLANS}

ROLES = [  # (id, code, name, description)
    (1, "admin", "Administrador", "Gerencia conteúdo, planos e usuários."),
    (2, "student", "Aluno", "Ouve áudios, responde flashcards e faz revisões."),
    (3, "support", "Suporte", "Consulta contas para atendimento, sem alterar conteúdo."),
]
ROLE_ID = {r[1]: r[0] for r in ROLES}

# Assinaturas: (usuário, plano, status, início em dias atrás, fim em dias atrás ou None)
SUBSCRIPTIONS = [
    (1, "free", "active", 200, None),
    (2, "free", "active", 150, None),
    (3, "premium", "canceled", 240, 60),   # downgrade: premium → free
    (3, "free", "active", 60, None),
    (4, "free", "active", 20, None),
    (5, "free", "canceled", 300, 120),     # upgrade: free → premium
    (5, "premium", "active", 120, None),
    (6, "premium", "active", 180, None),
    (7, "premium", "past_due", 90, None),  # pagamento em atraso
    (8, "pro", "active", 200, None),
    (9, "premium", "canceled", 150, 30),   # upgrade: premium → pro
    (9, "pro", "active", 30, None),
    (10, "premium", "expired", 330, 150),  # usuário inativo
]

# Cartões tokenizados: (usuário, bandeira, last4, mês, ano, principal?)
PAYMENT_METHODS = [
    (3, "visa", "4242", 9, 2027, True),
    (5, "mastercard", "5454", 3, 2029, True),
    (5, "elo", "6363", 11, 2028, False),
    (6, "visa", "1881", 6, 2028, True),
    (7, "elo", "5067", 1, 2030, True),
    (8, "amex", "0005", 8, 2029, True),
    (9, "mastercard", "2223", 12, 2027, True),
    (10, "visa", "4000", 2, 2026, True),
]

ADDRESSES = [  # (usuário, cep, rua, número, complemento, bairro, cidade, UF, principal?)
    (1, "01310100", "Avenida Paulista", "1578", "Apto 52", "Bela Vista", "São Paulo", "SP", True),
    (2, "22071000", "Avenida Atlântica", "1702", None, "Copacabana", "Rio de Janeiro", "RJ", True),
    (3, "80020000", "Rua XV de Novembro", "300", "Sala 4", "Centro", "Curitiba", "PR", True),
    (4, "30130010", "Avenida Afonso Pena", "1500", None, "Centro", "Belo Horizonte", "MG", True),
    (5, "04538133", "Avenida Brigadeiro Faria Lima", "3477", "Torre B", "Itaim Bibi", "São Paulo", "SP", False),
    (5, "05402000", "Rua Cardeal Arcoverde", "120", "Casa 2", "Pinheiros", "São Paulo", "SP", True),
    (6, "80250000", "Rua Padre Anchieta", "2050", None, "Bigorrilho", "Curitiba", "PR", True),
    (7, "40140130", "Avenida Sete de Setembro", "2000", "Apto 801", "Vitória", "Salvador", "BA", True),
    (8, "01452000", "Avenida Brasil", "1000", None, "Jardim América", "São Paulo", "SP", True),
    (9, "90010000", "Rua dos Andradas", "1234", "Apto 33", "Centro Histórico", "Porto Alegre", "RS", True),
    (10, "70040010", "SBS Quadra 2", "s/n", "Bloco E", "Asa Sul", "Brasília", "DF", True),
]

# API keys próprias (plano Pro): (nº, usuário, provedor, revogada há N dias ou None)
API_KEYS = [
    (1, 8, "anthropic", None),
    (2, 9, "openai", 20),
    (3, 9, "anthropic", None),
]

AI_MODEL = "claude-haiku-4-5"
REVIEW_STEPS = [1, 3, 7, 14, 21, 30]

# =============================================================================
# 4. ROTEIRO DE ATIVIDADE (o que cada usuário estudou e quando)
# =============================================================================
# Cada item: (áudio_id, instante em que terminou de ouvir). Depois de ouvir, o usuário
# responde todos os flashcards do áudio, respeitando o limite mensal do plano.
# Usuários Free usam instantes ancorados no mês (month_at) para o mês passado e a
# última hora para o mês atual: assim o limite mensal fica correto em qualquer dia
# em que a seed rodar (exceto entre 00h e 01h do dia 1º, quando "a última hora"
# ainda pertence ao mês anterior).
ACTIVITY: dict[int, list[tuple[int, T]]] = {
    # Ana (free): 2 áudios no mês passado; no mês atual atinge o limite de 10 tentativas
    1: [(1, month_at(-1, 6, 20)), (2, month_at(-1, 13, 21)),
        (3, ago(minutes=56)), (4, ago(minutes=36)), (5, ago(minutes=16))],
    # Bruno (free): 1 áudio no mês passado, 1 hoje
    2: [(19, month_at(-1, 9, 19)), (20, ago(hours=5))],
    # Carla: era premium (Deep Learning); agora free (Bancos de Dados), atinge o limite hoje
    3: [(37, ago(days=200)), (38, ago(days=180)),
        (7, ago(minutes=58)), (8, ago(minutes=38)), (9, ago(minutes=18))],
    # Eduarda (premium): 20 áudios em 30 dias → ~80 tentativas
    5: [(a, ago(days=29 - 1.45 * i, hours=2 + (i % 3))) for i, a in enumerate(
        [31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 13, 14, 15, 16, 17, 18, 43, 44])],
    # Felipe (premium): trilha de Python completa em 60 dias
    6: [(a, ago(days=60 - 10 * i, hours=3)) for i, a in enumerate([1, 2, 3, 4, 5, 6])],
    # Gabriela (premium, pagamento em atraso): Análise Exploratória
    7: [(19, ago(days=80)), (20, ago(days=70)), (21, ago(days=45))],
    # Henrique (pro, API key própria): ML completo + início de Web Scraping; última sessão aguarda IA
    8: [(31, ago(days=100)), (32, ago(days=95)), (33, ago(days=90)), (34, ago(days=80)),
        (35, ago(days=60)), (36, ago(days=40)), (25, ago(days=20)), (26, ago(days=7)),
        (27, ago(hours=2))],
    # João (inativo): estudou enquanto era premium
    10: [(1, ago(days=170)), (2, ago(days=160))],
}
PENDING_REVIEW = {(8, 27)}  # sessão concluída, aguardando correção em lote da IA
PARTIAL_LISTEN = {4: (1, ago(days=2), 120), 9: (49, ago(days=3), 200)}  # ouviu parte, sem flashcards
RELISTEN = {5: [31, 37, 13]}  # reouviu depois de concluir (não altera completed_at)
FREE_USERS = {1, 2, 3, 4}  # plano no período da atividade recente
WRONG_ANSWERS = ["Não lembro dessa parte", "Acho que é o contrário", "Não tenho certeza",
                 "Algo relacionado a desempenho", "Esqueci o nome"]


# =============================================================================
# 5. CONSTRUÇÃO DO CONJUNTO DE DADOS (linhas com nomes de coluna do banco)
# =============================================================================
def catalog_rows() -> dict[str, list[dict[str, Any]]]:
    cats, secs, auds, cards = [], [], [], []
    for ci, cat in enumerate(CATALOG, start=1):
        cats.append({"id": ci, "name": cat["name"], "slug": cat["slug"], "description": cat["description"],
                     "is_free": cat["is_free"], "order_index": ci})
        for si, sec in enumerate(cat["sections"], start=1):
            sid = (ci - 1) * 2 + si
            secs.append({"id": sid, "category_id": ci, "name": sec["name"],
                         "description": f"Seção {si} da trilha {cat['name']}.", "order_index": si})
            for ai, (title, src, ver, fcs) in enumerate(sec["audios"], start=1):
                aid = (sid - 1) * 3 + ai
                slug = f"{cat['slug']}-{sid:02d}-{ai}"
                auds.append({"id": aid, "section_id": sid, "title": title,
                             "description": f"Episódio sobre {title.lower()}.",
                             "audio_url": f"https://cdn.example.com/audio/{slug}.mp3",
                             "transcript_text": f"Neste episódio de {cat['name']}, vamos estudar {title.lower()}, "
                                                f"com exemplos práticos e os pontos que mais caem nas revisões.",
                             "duration_seconds": 300 + h("dur", aid) % 600, "order_index": ai,
                             "source_doc_url": src, "source_version": ver,
                             "is_free": cat["is_free"] or (si == 1 and ai == 1)})
                for fi, (q, a, alts, diff) in enumerate(fcs, start=1):
                    cards.append({"id": (aid - 1) * 4 + fi, "audio_content_id": aid, "question": q,
                                  "expected_answer": a, "alternative_answers": alts, "difficulty": diff,
                                  "order_index": fi})
    return {"categories": cats, "sections": secs, "audio_contents": auds, "flashcards": cards}


def build_dataset() -> dict[str, list[dict[str, Any]]]:
    """Monta todas as linhas, em ordem de dependência (pais antes de filhos)."""
    cat = catalog_rows()
    audio = {a["id"]: a for a in cat["audio_contents"]}
    cards_by_audio: dict[int, list[dict[str, Any]]] = {}
    for c in cat["flashcards"]:
        cards_by_audio.setdefault(c["audio_content_id"], []).append(c)
    cat_of_audio = {a["id"]: (a["section_id"] - 1) // 2 + 1 for a in cat["audio_contents"]}
    audios_of_cat = {ci: [a["id"] for a in cat["audio_contents"] if cat_of_audio[a["id"]] == ci] for ci in range(1, 10)}
    free_cats = {c["id"] for c in cat["categories"] if c["is_free"]}

    ds: dict[str, list[dict[str, Any]]] = {
        "roles": [{"id": i, "code": c, "name": n, "description": d} for i, c, n, d in ROLES],
        "plans": [{"id": i, "code": c, "name": n, "price_cents": p, "currency": "BRL", "cycle": "monthly",
                   "flashcard_limit": lim, "has_full_content": full, "allows_own_api_key": key, "is_active": True}
                  for i, c, n, p, lim, full, key in PLANS],
        **cat,
    }

    # ---- Usuários, papéis, endereços, tokens ----
    users, user_roles, addrs, rtoks = [], [], [], []
    for u in USERS:
        n, signup = u["no"], ago(days=u["signup_days"])
        inactive = u.get("inactive_since_days")
        users.append({
            "id": uid(U_USER, n), "full_name": u["full_name"], "email": u["email"], "password_hash": PASSWORD_HASH,
            "phone": u["phone"], "birth_date": u["birth_date"],
            "cpf_hash": u["cpf"][0] if u["cpf"] else None, "cpf_last3": u["cpf"][1] if u["cpf"] else None,
            "is_active": inactive is None,
            "email_verified_at": None if n == 4 else signup + timedelta(minutes=12),
            "last_login_at": ago(days=inactive + 1) if inactive else ago(hours=1 + n),
            "created_at": signup, "updated_at": signup})
        for r in u["roles"]:
            user_roles.append({"user_id": uid(U_USER, n), "role_id": ROLE_ID[r], "created_at": signup, "updated_at": signup})
        # refresh token ativo (ou expirado, para o inativo)
        exp = ago(days=inactive - 30) if inactive else ago(days=-30)
        issued = exp - timedelta(days=30)
        rtoks.append({"id": uid(U_RTOK, n), "user_id": uid(U_USER, n),
                      "token_hash": hashlib.sha256(f"tok_fake_refresh_{n}".encode()).hexdigest(),
                      "expires_at": exp, "revoked_at": None, "created_at": issued, "updated_at": issued})
    # um token revogado (logout em outro dispositivo)
    rtoks.append({"id": uid(U_RTOK, 11), "user_id": uid(U_USER, 5),
                  "token_hash": hashlib.sha256(b"tok_fake_refresh_11").hexdigest(),
                  "expires_at": ago(days=-10), "revoked_at": ago(days=5), "created_at": ago(days=20), "updated_at": ago(days=5)})
    for i, (un, cep, st, num, comp, nb, city, uf, dflt) in enumerate(ADDRESSES, start=1):
        t = ago(days=next(x["signup_days"] for x in USERS if x["no"] == un))
        addrs.append({"id": uid(U_ADDR, i), "user_id": uid(U_USER, un), "cep": cep, "street": st, "number": num,
                      "complement": comp, "neighborhood": nb, "city": city, "state": uf, "country": "BR",
                      "is_default": dflt, "created_at": t, "updated_at": t})
    ds.update(users=users, user_roles=user_roles, addresses=addrs, refresh_tokens=rtoks)

    # ---- Assinaturas e pagamentos ----
    subs, pays = [], []
    pay_no = 0
    for i, (un, plan, status, start_d, end_d) in enumerate(SUBSCRIPTIONS, start=1):
        start, end = ago(days=start_d), (ago(days=end_d) if end_d is not None else None)
        subs.append({"id": uid(U_SUB, i), "user_id": uid(U_USER, un), "plan_id": PLAN_ID[plan], "status": status,
                     "started_at": start, "ended_at": end, "created_at": start, "updated_at": end or start})
        if plan == "free":
            continue
        last_day = end_d if end_d is not None else 0
        cycles = [start_d - 30 * k for k in range(20) if start_d - 30 * k >= last_day and start_d - 30 * k >= 0]
        if end_d is not None:  # período encerrado: não cobra no dia do encerramento
            cycles = [d for d in cycles if d > end_d]
        for k, d in enumerate(cycles):
            pay_no += 1
            when = ago(days=d, minutes=30)  # cobrança no dia do ciclo
            pstatus = "paid"
            if status == "past_due" and k == len(cycles) - 1:
                pstatus = "failed"
            if un == 3 and k == len(cycles) - 1:
                pstatus = "refunded"  # estorno do último mês antes do downgrade
            pays.append({"id": uid(U_PAY, pay_no), "subscription_id": uid(U_SUB, i), "amount_cents": PLAN_PRICE[plan],
                         "status": pstatus, "paid_at": when if pstatus in ("paid", "refunded") else None,
                         "gateway_payment_id": f"pay_fake_{pay_no:06d}", "created_at": when, "updated_at": when})
    ds.update(subscriptions=subs)

    pms = []
    for i, (un, brand, last4, mm, yy, dflt) in enumerate(PAYMENT_METHODS, start=1):
        t = ago(days=next(s[3] for s in SUBSCRIPTIONS if s[0] == un and s[1] != "free"))
        pms.append({"id": uid(U_PM, i), "user_id": uid(U_USER, un), "gateway": "fakepay",
                    "gateway_customer_id": f"cus_fake_{un:04d}", "card_token": f"tok_fake_{h('card', i):04x}",
                    "brand": brand, "last4": last4, "exp_month": mm, "exp_year": yy, "is_default": dflt,
                    "created_at": t, "updated_at": t})
    ds.update(payment_methods=pms, payments=pays)

    keys = []
    for kn, un, prov, rev in API_KEYS:
        t = ago(days=29) if un == 9 and prov == "anthropic" else ago(days=60 if un == 9 else 199)
        enc = (hashlib.sha256(f"enc-{kn}-a".encode()).digest() + hashlib.sha256(f"enc-{kn}-b".encode()).digest())[:60]
        keys.append({"id": uid(U_KEY, kn), "user_id": uid(U_USER, un), "provider": prov, "encrypted_key": enc,
                     "key_fingerprint": hashlib.sha256(f"sk-fake-{prov}-{kn}".encode()).hexdigest()[:16],
                     "created_at": t, "updated_at": ago(days=rev) if rev else t,
                     "revoked_at": ago(days=rev) if rev else None})
    ds.update(user_api_keys=keys)
    active_key = {8: uid(U_KEY, 1)}

    # ---- Progresso, escuta, sessões, tentativas e revisões ----
    prog, lis, fses, atts, rsch, rlog = [], [], [], [], [], []
    n_lis = n_fses = n_att = n_rs = n_rl = n_prog = 0
    monthly_used: dict[tuple[int, str], int] = {}

    def add_listen(un: int, aid: int, end: T, seconds: int) -> None:
        nonlocal n_lis
        n_lis += 1
        start = end - timedelta(seconds=seconds)
        lis.append({"id": uid(U_LIST, n_lis), "user_id": uid(U_USER, un), "audio_content_id": aid,
                    "started_at": start, "ended_at": end, "seconds_played": seconds,
                    "created_at": start, "updated_at": end})

    def schedule(un: int, card: dict[str, Any], learned: T, suspended_at_days: int | None) -> None:
        """Agenda a revisão espaçada e simula as revisões já vencidas (intervalos fixos)."""
        nonlocal n_rs, n_rl
        interval, reps, status, last = 1, 0, "active", None
        nxt = learned + timedelta(days=1)
        k = 0
        if learned.anchor == "now":  # só simula revisões em datas relativas a agora
            stop = -suspended_at_days * 86400 if suspended_at_days else -3600
            while True:
                r = nxt + timedelta(hours=3 + card["id"] % 5)
                if r.seconds >= stop:
                    break
                k += 1
                ok = h("rev", un, card["id"], k) % 100 >= {1: 10, 2: 20, 3: 30}[card["difficulty"]]
                before = interval
                if ok:
                    reps += 1
                    after = 30 if interval == 30 else REVIEW_STEPS[REVIEW_STEPS.index(interval) + 1]
                    if interval == 30:
                        status = "graduated"
                else:
                    reps, after = 0, 1
                n_rl += 1
                rlog.append({"id": uid(U_RLOG, n_rl), "user_id": uid(U_USER, un), "flashcard_id": card["id"],
                             "reviewed_at": r, "was_correct": ok, "interval_before": before, "interval_after": after,
                             "created_at": r, "updated_at": r})
                interval, last = after, r
                nxt = r + timedelta(days=after)
                if status == "graduated":
                    break
            if suspended_at_days:
                status = "suspended" if status != "graduated" else status
        n_rs += 1
        rsch.append({"id": uid(U_RSCH, n_rs), "user_id": uid(U_USER, un), "flashcard_id": card["id"],
                     "interval_days": interval, "ease_factor": Decimal("2.50"), "repetitions": reps,
                     "next_review_at": nxt, "last_reviewed_at": last, "status": status,
                     "created_at": learned, "updated_at": last or learned})

    for u in USERS:
        un = u["no"]
        events = ACTIVITY.get(un, [])
        completed_at: dict[int, T] = {}
        for aid, done in events:
            dur = audio[aid]["duration_seconds"]
            add_listen(un, aid, done, dur)
            completed_at[aid] = done
            # ---- respostas aos flashcards (limite mensal do plano Free) ----
            is_free_now = un in FREE_USERS and not (un == 3 and done.anchor == "now" and done.seconds < -60 * 86400)
            if is_free_now:
                assert cat_of_audio[aid] in free_cats, f"usuário free {un} em categoria paga"
            bucket = f"m{done.months}" if done.anchor == "month" else ("m0" if done.seconds > -86400 else f"d{done.seconds}")
            n_fses += 1
            sid = uid(U_FSES, n_fses)
            s_start = done + timedelta(minutes=2)
            cards = cards_by_audio[aid]
            answered = []
            for idx, card in enumerate(cards):
                if is_free_now:
                    used = monthly_used.get((un, bucket), 0)
                    if used >= 10:
                        break  # limite atingido: tentativa bloqueada NÃO é registrada
                    monthly_used[(un, bucket)] = used + 1
                answered.append((idx, card))
            pending = (un, aid) in PENDING_REVIEW
            full = len(answered) == len(cards)
            last_att = s_start + timedelta(seconds=75 * len(answered))
            status = "in_progress" if not full else ("pending_review" if pending else "reviewed")
            completed = last_att + timedelta(seconds=10) if full else None
            reviewed = completed + timedelta(seconds=25) if status == "reviewed" else None
            ok_ids = []
            for idx, card in answered:
                n_att += 1
                hv = h("att", un, card["id"])
                graded = status == "reviewed"
                ok = hv % 100 >= {1: 15, 2: 30, 3: 50}[card["difficulty"]]
                if ok:
                    ok_ids.append(card["id"])
                alts = card["alternative_answers"]
                text = (alts[0] if alts and hv % 2 else card["expected_answer"]) if ok else WRONG_ANSWERS[hv % len(WRONG_ANSWERS)]
                score = (Decimal(7000 + hv % 3001) / 100) if ok else (Decimal(500 + hv % 4501) / 100)
                at = s_start + timedelta(seconds=75 * (idx + 1))
                atts.append({
                    "id": uid(U_ATT, n_att), "user_id": uid(U_USER, un), "session_id": sid, "flashcard_id": card["id"],
                    "api_key_id": active_key.get(un), "response_text": text,
                    "ai_feedback": ({"veredito": "correta", "comentario": "Resposta alinhada à referência."} if ok else
                                    {"veredito": "incorreta", "comentario": "Faltou o ponto principal.",
                                     "resposta_esperada": card["expected_answer"]}) if graded else None,
                    "ai_score": score.quantize(Decimal("0.01")) if graded else None,
                    "ai_model": AI_MODEL if graded else None, "is_correct": ok if graded else None,
                    "attempted_at": at, "created_at": at, "updated_at": reviewed or at})
                if graded:
                    schedule(un, card, at, u.get("inactive_since_days"))
            wrong_ids = [c["id"] for _, c in answered if c["id"] not in ok_ids]
            fses.append({"id": sid, "user_id": uid(U_USER, un), "audio_content_id": aid, "status": status,
                         "started_at": s_start, "completed_at": completed, "reviewed_at": reviewed,
                         "ai_model": AI_MODEL if status == "reviewed" else None,
                         "ai_feedback_batch": {"resumo": f"{len(ok_ids)} de {len(answered)} respostas corretas",
                                               "acertos": len(ok_ids), "total": len(answered),
                                               "revisar_flashcards": wrong_ids} if status == "reviewed" else None,
                         "created_at": s_start, "updated_at": reviewed or completed or last_att})
        for aid in RELISTEN.get(un, []):
            again = completed_at[aid] + timedelta(days=3)
            if again.seconds < 0:
                add_listen(un, aid, again, audio[aid]["duration_seconds"])
        partial = PARTIAL_LISTEN.get(un)
        if partial:
            add_listen(un, partial[0], partial[1], partial[2])

        # ---- user_progress: para cada categoria tocada, uma linha por áudio (sequencial) ----
        touched = sorted({cat_of_audio[a] for a in completed_at} | ({cat_of_audio[partial[0]]} if partial else set()))
        for ci in touched:
            first_touch = min([completed_at[a] for a in audios_of_cat[ci] if a in completed_at] or [partial[1]],
                              key=lambda t: (t.anchor != "month", t.months, t.seconds))
            prev_done = True
            for aid in audios_of_cat[ci]:
                n_prog += 1
                row = {"id": uid(U_PROG, n_prog), "user_id": uid(U_USER, un), "audio_content_id": aid,
                       "completed_at": None, "listened_seconds": 0, "created_at": first_touch, "updated_at": first_touch}
                if aid in completed_at:
                    row.update(status="completed", completed_at=completed_at[aid],
                               listened_seconds=audio[aid]["duration_seconds"], updated_at=completed_at[aid])
                elif partial and partial[0] == aid:
                    row.update(status="in_progress", listened_seconds=partial[2], updated_at=partial[1])
                elif prev_done:
                    row.update(status="available")
                else:
                    row.update(status="locked")
                prev_done = aid in completed_at
                prog.append(row)

    ds.update(user_progress=prog, listening_sessions=lis, flashcard_sessions=fses,
              flashcard_attempts=atts, review_schedules=rsch, review_logs=rlog)
    return ds



# Ordem de gravação (pais antes de filhos) e chave primária de cada tabela
TABLE_ORDER = ["roles", "plans", "categories", "sections", "audio_contents", "flashcards",
               "users", "user_roles", "addresses", "refresh_tokens", "subscriptions", "payment_methods",
               "payments", "user_api_keys", "user_progress", "listening_sessions", "flashcard_sessions",
               "flashcard_attempts", "review_schedules", "review_logs"]
SERIAL_TABLES = ["roles", "plans", "categories", "sections", "audio_contents", "flashcards"]

# =============================================================================
# 6. GRAVAÇÃO VIA PRISMA (upsert idempotente)
# =============================================================================
MODEL_ATTR = {"users": "user", "addresses": "address", "roles": "role", "user_roles": "userrole",
              "refresh_tokens": "refreshtoken", "plans": "plan", "subscriptions": "subscription",
              "payment_methods": "paymentmethod", "payments": "payment", "categories": "category",
              "sections": "section", "audio_contents": "audiocontent", "flashcards": "flashcard",
              "user_progress": "userprogress", "listening_sessions": "listeningsession",
              "flashcard_sessions": "flashcardsession", "flashcard_attempts": "flashcardattempt",
              "review_schedules": "reviewschedule", "review_logs": "reviewlog", "user_api_keys": "userapikey"}
# Colunas FK: entram só no "create" (o cliente Python não aceita FK escalar no "update")
FK_COLUMNS = {"user_id", "role_id", "plan_id", "subscription_id", "category_id", "section_id",
              "audio_content_id", "session_id", "flashcard_id", "api_key_id"}


def camel(col: str) -> str:
    first, *rest = col.split("_")
    return first + "".join(p.capitalize() for p in rest)


def to_prisma(table: str, row: dict[str, Any], now: datetime) -> tuple[dict[str, Any], dict[str, Any], dict[str, Any]]:
    """Converte uma linha (colunas do banco) em (where, create, update) do Prisma Client Python."""
    from prisma import Json, enums
    from prisma.fields import Base64

    enum_cols = {("plans", "code"): enums.PlanCode, ("roles", "code"): enums.RoleCode,
                 ("subscriptions", "status"): enums.SubscriptionStatus, ("payments", "status"): enums.PaymentStatus,
                 ("user_progress", "status"): enums.ProgressStatus, ("flashcard_sessions", "status"): enums.SessionStatus,
                 ("review_schedules", "status"): enums.ReviewStatus}
    data: dict[str, Any] = {}
    for col, val in row.items():
        if isinstance(val, T):
            val = val.resolve(now)
        elif isinstance(val, date) and not isinstance(val, datetime):
            val = datetime(val.year, val.month, val.day, tzinfo=timezone.utc)
        elif isinstance(val, (bytes, bytearray)):
            val = Base64.encode(bytes(val))
        elif col in ("ai_feedback", "ai_feedback_batch"):
            if val is None:
                # O Prisma Client Python não aceita None em campos Json: omitimos o campo
                # e o banco grava NULL (a coluna não tem default).
                continue
            val = Json(val)
        elif (table, col) in enum_cols:
            val = enum_cols[(table, col)](val)
        data[camel(col)] = val
    if table == "user_roles":
        where = {"userId_roleId": {"userId": row["user_id"], "roleId": row["role_id"]}}
        pk = {"user_id", "role_id"}
    else:
        where = {"id": row["id"]}
        pk = {"id"}
    update = {camel(c): data[camel(c)] for c in row if c not in pk and c not in FK_COLUMNS and camel(c) in data}
    return where, data, update


async def main() -> None:
    from prisma import Prisma

    now = datetime.now(TZ_BR)
    ds = build_dataset()
    db = Prisma()
    await db.connect()
    try:
        print("Seed AudioPython — gravando com upsert (idempotente)\n")
        for table in TABLE_ORDER:
            rows = ds[table]
            async with db.batch_() as batcher:  # uma transação por tabela
                actions = getattr(batcher, MODEL_ATTR[table])
                for row in rows:
                    where, create, update = to_prisma(table, row, now)
                    actions.upsert(where=where, data={"create": create, "update": update})
            print(f"  {table:<20} {len(rows):>4} registros")
        # Tabelas SERIAL receberam IDs fixos: ajusta as sequências para o próximo INSERT
        for table in SERIAL_TABLES:
            await db.query_raw(f"SELECT setval(pg_get_serial_sequence('{table}', 'id'), (SELECT MAX(id) FROM {table}))")
        total = sum(len(ds[t]) for t in TABLE_ORDER)
        print(f"\nConcluído: {total} registros em {len(TABLE_ORDER)} tabelas.")
    finally:
        await db.disconnect()


if __name__ == "__main__":
    asyncio.run(main())
