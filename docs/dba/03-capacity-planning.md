# 3. Planejamento de Capacidade (Capacity Planning)

Previsão de consumo de disco, memória RAM, CPU e concorrência do banco `ensino_superior`
para os próximos 5 anos. As estimativas partem do porte de uma instituição média. As premissas
estão explícitas e devem ser revisadas com os números reais (seção 3.7).

## 3.1 Premissas de volume

| Premissa | Valor |
|---|---|
| Alunos ativos no início | 20.000 |
| Ingressantes por ano | 6.000 (alunos nunca são excluídos — histórico permanente) |
| Professores | 800 |
| Departamentos / programas de pós / cursos | 30 / 15 / 120 |
| Disciplinas | 5.000 |
| Turmas por semestre | 2.500 |
| Disciplinas por aluno por semestre | 6 |
| Orientações novas por ano | 300 |

## 3.2 Crescimento das tabelas

O tamanho por linha considera dados, cabeçalho do InnoDB (~18 bytes), chave primária,
índices secundários e páginas com ~70% de ocupação.

| Tabela | Linhas — ano 1 | Linhas — ano 5 | Bytes/linha (estim.) | Tamanho — ano 5 |
|---|---|---|---|---|
| aluno_turma | 240.000 | 1.200.000 | 100 | 115 MB |
| pessoa | 26.800 | 50.800 | 170 | 8 MB |
| aluno | 26.000 | 50.000 | 150 | 7 MB |
| turma | 5.000 | 25.000 | 120 | 3 MB |
| disciplina | 5.000 | 5.500 | 150 | 1 MB |
| orientacao | 300 | 1.500 | 80 | < 1 MB |
| demais (instituicao, departamento, programa_pos, curso, professor) | ~1.000 | ~1.100 | 150 | < 1 MB |
| **Total de dados + índices** | | | | **≈ 135 MB** |

**Conclusão:** em volume, o banco é pequeno. A tabela `aluno_turma` concentra cerca de 85% do espaço
e cresce cerca de 24 MB por ano. O que exige dimensionamento é a **concorrência nos picos**
(seção 3.5), não o espaço em disco.

## 3.3 Disco

| Componente | Ano 1 | Ano 5 | Observação |
|---|---|---|---|
| Dados + índices | 30 MB | 135 MB | tabela acima |
| Tablespaces do sistema, undo, dicionário | 1 GB | 1 GB | tamanho fixo aproximado |
| Redo log | 2 GB | 2 GB | `innodb_redo_log_capacity` |
| Binlogs (7 dias) | 0,5 GB | 1 GB | ~150 MB/dia nos picos de matrícula |
| Tabelas temporárias, logs, folga para operações | 5 GB | 5 GB | `ALTER TABLE`, ordenações grandes |
| **Total usado** | **≈ 9 GB** | **≈ 10 GB** | |
| **Provisionado por nó** | **100 GB SSD** | **100 GB SSD** | ocupação < 15%; alerta em 70%, crítico em 85% |

Requisito de desempenho do disco: SSD com **≥ 3.000 IOPS** e latência < 2 ms. Com `sync_binlog = 1`
e `innodb_flush_log_at_trx_commit = 1`, cada commit faz gravações síncronas. Por isso, a latência
importa mais que o tamanho.

**Servidor de backup (bkp01):** backup físico compactado ≈ 30% do tamanho dos dados.

| Item | Cálculo (ano 5) | Espaço |
|---|---|---|
| 5 full semanais | 5 × ~0,5 GB | 2,5 GB |
| 14 diferenciais | 14 × ~0,1 GB | 1,4 GB |
| 12 full mensais | 12 × ~0,5 GB | 6 GB |
| 30 dumps lógicos | 30 × ~0,1 GB | 3 GB |
| Binlogs de 14 dias | | 2 GB |
| **Total** | | **≈ 15 GB** → **500 GB provisionados** (folga para crescimento e outros sistemas) |

## 3.4 Memória RAM

Meta: **todo o conjunto de dados cabe no buffer pool** (leituras sem acesso a disco).

| Componente | Cálculo | Memória |
|---|---|---|
| `innodb_buffer_pool_size` | dados do ano 5 (135 MB) com folga para índices de novos módulos e relatórios | 5 GB |
| Buffers por conexão | ~2 MB (sort, join, read, thread stack) × 300 conexões máximas | 0,6 GB |
| Estruturas internas, Group Replication, cache de tabelas | | 0,5 GB |
| Sistema operacional e agentes (monitoramento, backup) | | 1,5 GB |
| **Total por nó** | | **≈ 7,6 GB → 8 GB** |

O buffer pool de 5 GB é cerca de 35 vezes o tamanho previsto para o ano 5. Assim, o banco
comporta novos módulos (financeiro, biblioteca, etc.) sem trocar de servidor.
Taxa de acerto esperada no buffer pool: > 99,9%.

## 3.5 Concorrência e CPU

O pico de uso é o **período de matrícula** (início de cada semestre). O segundo maior pico é o
**fechamento de notas**, no fim do semestre.

| Indicador | Cálculo | Pico estimado |
|---|---|---|
| Alunos se matriculando na hora de pico | 20.000 × 70% no 1º dia × 20% na hora mais cheia | 2.800 alunos/h |
| Consultas por matrícula | ~30 requisições × ~10 consultas | 300 |
| Consultas por segundo (média do pico) | 2.800 × 300 / 3.600 | ~230 QPS |
| Rajadas | 4 × a média | **~1.000 QPS** |
| Escritas (inscrições) | 2.800 × 6 / 3.600 | ~5 TPS (rajadas de 20 TPS) |
| Lançamento de notas no fechamento | 800 professores, ~120 notas cada, concentrado em 3 dias | < 5 TPS |
| Usuários simultâneos na aplicação | | ~3.000 sessões web |
| Conexões ao banco | pool de 50 por servidor de aplicação × 2 + 20 administrativas | **~120** (limite configurado: 300) |

**CPU:** as consultas são simples e indexadas, e os dados ficam em memória. Nessa situação, um
núcleo atende alguns milhares de consultas por segundo. **4 vCPU por nó** mantêm a CPU abaixo
de 50% no pico, com margem para o processamento do Group Replication (certificação das transações).

**Por que 300 conexões e não 3.000:** os 3.000 usuários web compartilham o *pool* de conexões da
aplicação. Cada requisição usa uma conexão por poucos milissegundos. Abrir uma conexão por usuário
consumiria memória sem ganho de desempenho.

**Contenção de bloqueios:** as escritas de matrícula são `INSERT`s em linhas diferentes de `aluno_turma`.
O trigger `trg_aluno_turma_bi` faz consultas por chave primária (`ra`). Por isso, a contenção esperada é baixa.

## 3.6 Resumo do dimensionamento

| Recurso | Uso previsto (pico, ano 5) | Provisionado por nó | Alerta |
|---|---|---|---|
| Disco | ~10 GB | 100 GB SSD, ≥ 3.000 IOPS | 70% / 85% |
| RAM | ~7,6 GB | 8 GB (buffer pool 5 GB) | swap > 0 |
| CPU | < 50% | 4 vCPU | > 70% por 15 min |
| Conexões | ~120 | `max_connections = 300` | > 240 (80%) |
| Replicação (atraso do DR) | segundos | — | > 60 s |

**Quando revisar:** a cada semestre, após o período de matrícula, ou se a instituição crescer mais de 30%.
Gatilhos de ampliação: CPU > 70% no pico, buffer pool hit ratio < 99% ou disco > 70%.

## 3.7 Consultas de acompanhamento

Tamanho real por tabela (comparar com a seção 3.2):

```sql
SELECT table_name,
       table_rows,
       ROUND((data_length + index_length) / 1024 / 1024, 1) AS tamanho_mb
  FROM information_schema.TABLES
 WHERE table_schema = 'ensino_superior'
 ORDER BY (data_length + index_length) DESC;
```

Pico de conexões desde a última inicialização:

```sql
SHOW GLOBAL STATUS WHERE Variable_name IN
  ('Max_used_connections', 'Threads_connected', 'Threads_running');
```

Taxa de acerto do buffer pool (meta > 99,9%):

```sql
SELECT ROUND(100 * (1 - r.v / q.v), 3) AS hit_ratio_pct
  FROM (SELECT VARIABLE_VALUE v FROM performance_schema.global_status
         WHERE VARIABLE_NAME = 'Innodb_buffer_pool_reads') r,
       (SELECT VARIABLE_VALUE v FROM performance_schema.global_status
         WHERE VARIABLE_NAME = 'Innodb_buffer_pool_read_requests') q;
```

Consultas mais pesadas (candidatas a otimização):

```sql
SELECT LEFT(digest_text, 80) AS consulta, count_star AS execucoes,
       ROUND(avg_timer_wait / 1e9, 2) AS media_ms
  FROM performance_schema.events_statements_summary_by_digest
 WHERE schema_name = 'ensino_superior'
 ORDER BY sum_timer_wait DESC
 LIMIT 10;
```
