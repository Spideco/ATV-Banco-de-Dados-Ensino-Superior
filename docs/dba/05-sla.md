# 5. Acordo de Nível de Serviço (SLA)

Acordo entre a equipe de banco de dados (DBA) e as áreas que usam o sistema acadêmico
(secretaria, coordenações, docentes e TI de aplicação). Ele vale para o ambiente de **produção**
descrito em [01-arquitetura.md](01-arquitetura.md).

## 5.1 Criticidade das aplicações

| Nível | Serviço / funcionalidade | Por que é crítico | Objetos do banco envolvidos |
|---|---|---|---|
| **Crítico** | Matrícula em disciplinas (no período de matrícula) | Prazo fixo do calendário; milhares de alunos ao mesmo tempo | `sp_matricular_aluno`, `aluno_turma`, `trg_aluno_turma_bi` |
| **Crítico** | Lançamento de notas (no fechamento do semestre) | Prazo regimental para publicar resultados | `sp_lancar_nota`, `aluno_turma` |
| **Alto** | Cadastro de alunos e ingressantes | Necessário para a matrícula; concentrado no vestibular | `sp_cadastrar_aluno`, `pessoa`, `aluno` |
| **Alto** | Consulta de boletim e histórico | Usado por alunos e para emitir documentos | `vw_boletim`, `sp_historico_aluno` |
| **Médio** | Cadastros acadêmicos (cursos, disciplinas, turmas, professores) | Feitos com antecedência; podem esperar algumas horas | tabelas de cadastro |
| **Médio** | Orientações de pós-graduação | Baixo volume, sem prazo diário | `orientacao`, `vw_orientacoes` |
| **Baixo** | Relatórios gerenciais e BI | Informativos; podem ser gerados depois | `vw_turmas_resumo`, `vw_professores` |

Fora dos períodos de matrícula e de fechamento de notas, os serviços **Críticos** são tratados como **Alto**.

## 5.2 Disponibilidade

Medida mensalmente: tempo em que o banco aceitou leitura e escrita pelo Router, descontadas as
manutenções programadas e comunicadas.

| Período | Meta | Indisponibilidade máxima |
|---|---|---|
| Normal | **99,5%** | ≈ 3 h 39 min por mês |
| Matrícula e fechamento de notas | **99,9%** | ≈ 43 min por mês |

Metas de recuperação (detalhadas em [02-backup-restore.md](02-backup-restore.md)):

| Situação | RTO | RPO |
|---|---|---|
| Falha de um servidor do cluster | 1 min | 0 |
| Erro lógico (dados apagados/alterados) | 4 h | 5 min |
| Perda do datacenter principal | 2 h | 5 min |
| Perda total / ransomware | 8 h | 24 h (pior caso, cópia externa) |

## 5.3 Desempenho (tempo de resposta do banco)

Medido no banco (`performance_schema`), sem incluir a rede e a aplicação.

| Operação | Meta p95 | Limite p99 |
|---|---|---|
| Consultas por chave (aluno, turma, boletim de um aluno) | 50 ms | 200 ms |
| Matrícula (`sp_matricular_aluno`) | 100 ms | 300 ms |
| Lançamento de nota (`sp_lancar_nota`) | 100 ms | 300 ms |
| Histórico completo (`sp_historico_aluno`) | 300 ms | 1 s |
| Relatórios (`vw_turmas_resumo` completa) | 5 s | 15 s |
| Atraso da réplica de DR | < 10 s | 60 s |

Uma consulta acima do limite p99 por mais de 15 minutos gera um incidente P3. No período crítico, gera um P2.

## 5.4 Atendimento a incidentes

O tempo de resposta conta da abertura do chamado (ou do alerta automático) até um DBA começar a atuar.
A meta de solução é o restabelecimento do serviço, mesmo com solução provisória.

| Prioridade | Definição | Exemplo | Resposta | Solução | Atendimento |
|---|---|---|---|---|---|
| **P1 — Crítica** | Banco indisponível ou risco de perda de dados | Cluster sem PRIMARY; dados corrompidos; suspeita de vazamento | **15 min** | **2 h** | 24×7 (plantão) |
| **P2 — Alta** | Serviço crítico degradado, ou cluster sem redundância | 1 nó fora do cluster; matrícula lenta; backup falhou | **30 min** | **4 h** | 24×7 em período crítico; senão, horário comercial estendido (7h–22h) |
| **P3 — Média** | Problema com contorno ou em serviço Médio/Baixo | Relatório lento; disco em 70% | **4 h** | **2 dias úteis** | Horário comercial |
| **P4 — Baixa** | Solicitação ou melhoria | Novo usuário; novo índice; nova view | **1 dia útil** | **5 dias úteis** | Horário comercial |

Escalonamento: se a meta de solução de um P1 ou P2 estourar, o caso sobe para a coordenação de TI e,
no P1, para a direção. Toda ocorrência P1/P2 tem análise de causa raiz em até 5 dias úteis.

Pedidos de acesso (novos usuários e roles) seguem a P4 e precisam da aprovação do gestor da área
([04-seguranca-acessos.md](04-seguranca-acessos.md)).

## 5.5 Janelas de manutenção

| Janela | Quando | Uso | Aviso prévio |
|---|---|---|---|
| **Semanal** | Domingo, 03:00–06:00 | Atualizações menores do MySQL/SO (um nó por vez, sem parar o serviço), ajustes de configuração | 2 dias úteis |
| **Mensal** | 1º domingo do mês, 03:00–07:00 | Mudanças de estrutura (`sql/migrations`), novas rotinas, teste de restore | 5 dias úteis |
| **Semestral** | Na semana de recesso entre semestres | Atualização de versão, simulação de desastre (DR), revisão de capacidade | 15 dias |
| **Emergencial** | A qualquer momento | Correção de falha grave ou de segurança | O quanto antes, aprovada pela coordenação de TI |

**Congelamento de mudanças:** não há manutenções nem mudanças de estrutura nos **períodos de matrícula**
e nas **2 semanas de fechamento de notas**, exceto as emergenciais.

Como o cluster tem 3 nós, a maioria das manutenções é feita **sem indisponibilidade**: atualiza-se um nó
SECONDARY por vez, e por último o PRIMARY, depois de transferir o papel (`cluster.setPrimaryInstance()`).
Os backups (lógico às 23:30 e físico às 01:00) terminam antes do início das janelas, às 03:00.

## 5.6 Monitoramento e relatórios

| Item monitorado | Alerta |
|---|---|
| Nó do cluster fora do grupo / sem PRIMARY | Imediato (P1/P2) |
| Atraso da réplica de DR | > 60 s |
| Backup com falha ou não executado | Imediato (P2) |
| Disco | 70% (P3) / 85% (P2) |
| CPU | > 70% por 15 min |
| Conexões | > 80% de `max_connections` |
| Certificado TLS | 30 dias antes de vencer |
| Logins com falha | > 20 por minuto (possível ataque) |

**Relatório mensal do SLA:** disponibilidade alcançada, incidentes por prioridade e cumprimento dos prazos,
tempos de resposta p95/p99, resultado dos testes de restore e consumo de capacidade em relação à previsão.
