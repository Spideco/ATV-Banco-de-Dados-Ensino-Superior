# Objetos Programáveis — `ensino_superior`

Documentação das functions, views, stored procedures e triggers do banco: objetivo,
parâmetros de entrada e saída e regras de negócio relacionadas (veja
[regras-de-negocio.md](regras-de-negocio.md)).

Todos os objetos ficam em `sql/`, um arquivo por objeto, e são criados por `sql/objects.sql`.
Os erros de regra de negócio usam `SQLSTATE '45000'` e trazem uma mensagem em português,
que o sistema pode mostrar direto ao usuário.

| Tipo | Objeto | Arquivo |
|---|---|---|
| Function | `fn_valida_cpf` | `sql/functions/fn_valida_cpf.sql` |
| Function | `fn_situacao_disciplina` | `sql/functions/fn_situacao_disciplina.sql` |
| Function | `fn_idade` | `sql/functions/fn_idade.sql` |
| View | `vw_alunos` | `sql/views/vw_alunos.sql` |
| View | `vw_professores` | `sql/views/vw_professores.sql` |
| View | `vw_boletim` | `sql/views/vw_boletim.sql` |
| View | `vw_turmas_resumo` | `sql/views/vw_turmas_resumo.sql` |
| View | `vw_orientacoes` | `sql/views/vw_orientacoes.sql` |
| Procedure | `sp_cadastrar_aluno` | `sql/procedures/sp_cadastrar_aluno.sql` |
| Procedure | `sp_matricular_aluno` | `sql/procedures/sp_matricular_aluno.sql` |
| Procedure | `sp_lancar_nota` | `sql/procedures/sp_lancar_nota.sql` |
| Procedure | `sp_historico_aluno` | `sql/procedures/sp_historico_aluno.sql` |
| Trigger | `trg_pessoa_bi`, `trg_pessoa_bu` | `sql/triggers/trg_pessoa.sql` |
| Trigger | `trg_curso_bi`, `trg_curso_bu` | `sql/triggers/trg_curso.sql` |
| Trigger | `trg_aluno_turma_bi` | `sql/triggers/trg_aluno_turma.sql` |
| Trigger | `trg_orientacao_bi`, `trg_orientacao_bu` | `sql/triggers/trg_orientacao.sql` |

---

## Functions

### `fn_valida_cpf(p_cpf)`

**Objetivo:** dizer se um CPF é válido pelos dígitos verificadores. Usada pelos triggers da
tabela `pessoa` (RN04).

| Parâmetro | Direção | Tipo | Descrição |
|---|---|---|---|
| `p_cpf` | entrada | `CHAR(11)` | CPF só com números |
| *retorno* | saída | `TINYINT` | `1` = válido, `0` = inválido |

Retorna `0` para valor nulo, com caracteres que não são dígitos, com tamanho diferente de 11
ou com todos os dígitos iguais.

```sql
SELECT fn_valida_cpf('52998224725');  -- 1
SELECT fn_valida_cpf('52998224724');  -- 0
```

### `fn_situacao_disciplina(p_nota_final, p_frequencia)`

**Objetivo:** calcular a situação do aluno em uma turma pelo critério de aprovação (RN14).
Usada por `vw_boletim`, `vw_turmas_resumo` e `sp_lancar_nota`.

| Parâmetro | Direção | Tipo | Descrição |
|---|---|---|---|
| `p_nota_final` | entrada | `DECIMAL(4,2)` | nota final (`NULL` = ainda não lançada) |
| `p_frequencia` | entrada | `DECIMAL(5,2)` | frequência em % |
| *retorno* | saída | `VARCHAR(20)` | `cursando`, `aprovado`, `reprovado por falta` ou `reprovado por nota` |

```sql
SELECT fn_situacao_disciplina(8.5, 90);  -- aprovado
SELECT fn_situacao_disciplina(9.0, 60);  -- reprovado por falta
```

### `fn_idade(p_dt_nascimento)`

**Objetivo:** calcular a idade em anos completos na data atual. Usada por `vw_alunos`.

| Parâmetro | Direção | Tipo | Descrição |
|---|---|---|---|
| `p_dt_nascimento` | entrada | `DATE` | data de nascimento |
| *retorno* | saída | `INT` | idade em anos completos |

---

## Views

As views não têm parâmetros: são consultas prontas, filtradas com `WHERE` como qualquer tabela.

### `vw_alunos`

**Objetivo:** cadastro completo do aluno sem precisar juntar `aluno` e `pessoa`.

| Coluna | Descrição |
|---|---|
| `ra` | Registro Acadêmico |
| `nm_aluno`, `cpf`, `dt_nascimento` | dados pessoais |
| `idade` | idade atual (`fn_idade`) |
| `dt_ingresso`, `situacao` | dados acadêmicos |

### `vw_professores`

**Objetivo:** professores com nome, titulação, departamento e instituição.

Colunas: `id_professor`, `nm_professor`, `titulacao`, `id_departamento`, `nm_departamento`,
`id_instituicao`, `nm_instituicao`.

### `vw_boletim`

**Objetivo:** uma linha por inscrição do aluno em turma, com a situação já calculada. É a base
do boletim e do histórico escolar.

| Coluna | Descrição |
|---|---|
| `ra`, `nm_aluno` | aluno |
| `id_turma`, `semestre` | turma |
| `id_curso`, `nm_curso` | curso da disciplina |
| `id_disciplina`, `nm_disciplina`, `carga_horaria` | disciplina |
| `nm_professor` | professor da turma |
| `nota_final`, `frequencia` | desempenho |
| `situacao` | `fn_situacao_disciplina(nota_final, frequencia)` |

```sql
SELECT nm_disciplina, nota_final, frequencia, situacao
  FROM vw_boletim
 WHERE ra = '2026001' AND semestre = '2026/2';
```

### `vw_turmas_resumo`

**Objetivo:** indicadores por turma. Turmas sem alunos também aparecem, com zero.

| Coluna | Descrição |
|---|---|
| `id_turma`, `semestre`, `nm_disciplina`, `nm_curso`, `nm_professor` | identificação |
| `qtd_alunos` | quantidade de inscritos |
| `media_notas` | média das notas já lançadas (2 casas) |
| `qtd_aprovados` | inscritos com situação `aprovado` |

### `vw_orientacoes`

**Objetivo:** orientações de pós com nome do aluno e do orientador.

Colunas: `id_orientacao`, `ra`, `nm_aluno`, `situacao_aluno`, `id_professor`, `nm_orientador`,
`titulacao_orientador`, `dt_inicio`.

---

## Stored Procedures

### `sp_cadastrar_aluno`

**Objetivo:** cadastrar um aluno em uma única transação, criando a pessoa ou reaproveitando
uma pessoa que já tem o mesmo CPF (RN02, RN19).

| Parâmetro | Direção | Tipo | Descrição |
|---|---|---|---|
| `p_ra` | entrada | `VARCHAR(15)` | RA do novo aluno |
| `p_nm_pessoa` | entrada | `VARCHAR(100)` | nome completo |
| `p_cpf` | entrada | `CHAR(11)` | CPF, só números |
| `p_dt_nascimento` | entrada | `DATE` | data de nascimento |
| `p_dt_ingresso` | entrada | `DATE` | data de ingresso (`NULL` = hoje) |
| `p_id_pessoa` | saída | `INT` | id da pessoa vinculada ao aluno |

**Erros:** `Já existe um aluno com este RA.` · `Esta pessoa (CPF) já está cadastrada como aluno.`
· `CPF inválido.` e `Data de nascimento não pode estar no futuro.` (vindos do trigger de `pessoa`).
Em qualquer erro é feito `ROLLBACK`.

```sql
CALL sp_cadastrar_aluno('2026001', 'Maria Silva', '52998224725', '2005-04-12', NULL, @id);
SELECT @id;
```

### `sp_matricular_aluno`

**Objetivo:** inscrever um aluno em uma turma (nota vazia, frequência 0), com mensagens claras
para os erros mais comuns. As regras RN12 e RN13 são aplicadas pelo trigger `trg_aluno_turma_bi`.

| Parâmetro | Direção | Tipo | Descrição |
|---|---|---|---|
| `p_ra` | entrada | `VARCHAR(15)` | RA do aluno |
| `p_id_turma` | entrada | `INT` | turma |

**Erros:** `Aluno não encontrado.` · `Turma não encontrada.` · `Aluno já está inscrito nesta turma.`
· `Somente alunos ativos podem ser inscritos em turmas.` · `Aluno já está inscrito em outra turma desta disciplina no semestre.`

### `sp_lancar_nota`

**Objetivo:** lançar ou corrigir a nota final e a frequência de um aluno em uma turma e devolver
a situação resultante (RN11, RN14).

| Parâmetro | Direção | Tipo | Descrição |
|---|---|---|---|
| `p_ra` | entrada | `VARCHAR(15)` | RA do aluno |
| `p_id_turma` | entrada | `INT` | turma |
| `p_nota_final` | entrada | `DECIMAL(4,2)` | nota de 0 a 10 |
| `p_frequencia` | entrada | `DECIMAL(5,2)` | frequência de 0 a 100 |
| `p_situacao` | saída | `VARCHAR(20)` | situação calculada |

**Erros:** `Aluno não está inscrito nesta turma.` · `Informe a nota final e a frequência.`
· violação de `ck_alunoturma_nota` / `ck_alunoturma_freq` para valores fora dos limites.

```sql
CALL sp_lancar_nota('2026001', 1, 7.5, 88, @sit);
SELECT @sit;  -- aprovado
```

### `sp_historico_aluno`

**Objetivo:** gerar o histórico escolar do aluno e calcular o coeficiente de rendimento (RN18).

| Parâmetro | Direção | Tipo | Descrição |
|---|---|---|---|
| `p_ra` | entrada | `VARCHAR(15)` | RA do aluno |
| `p_coeficiente` | saída | `DECIMAL(4,2)` | CR ponderado pela carga horária (`NULL` se não há notas) |
| *conjunto de resultados* | saída | — | `semestre`, `nm_curso`, `nm_disciplina`, `carga_horaria`, `nm_professor`, `nota_final`, `frequencia`, `situacao`, ordenado por semestre |

**Erros:** `Aluno não encontrado.`

```sql
CALL sp_historico_aluno('2026001', @cr);
SELECT @cr;
```

---

## Triggers

Os triggers não têm parâmetros: são disparados automaticamente e usam `NEW` (linha nova)
e `OLD` (linha anterior). Todos são `BEFORE`. Quando uma regra é violada, o comando é
cancelado com `SIGNAL SQLSTATE '45000'`.

| Trigger | Tabela / evento | Regras | Mensagem de erro |
|---|---|---|---|
| `trg_pessoa_bi` / `trg_pessoa_bu` | `pessoa` / INSERT, UPDATE | RN04, RN05 | `CPF inválido.` · `Data de nascimento não pode estar no futuro.` |
| `trg_curso_bi` / `trg_curso_bu` | `curso` / INSERT, UPDATE | RN08 | `Curso de mestrado ou doutorado precisa de um programa de pós.` · `Curso de graduação ou especialização não pertence a programa de pós.` |
| `trg_aluno_turma_bi` | `aluno_turma` / INSERT | RN12, RN13 | `Somente alunos ativos podem ser inscritos em turmas.` · `Aluno já está inscrito em outra turma desta disciplina no semestre.` |
| `trg_orientacao_bi` | `orientacao` / INSERT | RN15, RN16, RN17 | `Orientador precisa ter titulação de mestre ou doutor.` · `Somente alunos ativos podem iniciar uma orientação.` · `O professor não pode orientar a si mesmo.` |
| `trg_orientacao_bu` | `orientacao` / UPDATE | RN15, RN17 | mesmas mensagens; só confere quando o orientador ou o aluno mudam |

---

## Testes

`sql/tests/test_objetos.sql` cria dados fictícios e testa todas as functions, views, procedures
e triggers. Ele confere os casos que devem funcionar e os que devem ser bloqueados, mostra um
relatório `OK`/`FALHOU` e, no final, apaga os dados de teste.

```bash
mysql -u root -p --default-character-set=utf8mb4 -e "source sql/tests/test_objetos.sql"
```
