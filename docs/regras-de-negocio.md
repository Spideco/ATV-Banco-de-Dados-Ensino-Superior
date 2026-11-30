# Regras de Negócio — `ensino_superior`

Este documento explica as validações do banco `ensino_superior`: o que cada regra garante,
por que ela existe e **onde** ela é aplicada (constraint, trigger, function ou procedure).

Todas as regras marcadas como **Banco** são aplicadas pelo próprio MySQL. Assim, valem para
qualquer programa ou pessoa que grave dados, mesmo com `INSERT`/`UPDATE` direto nas tabelas.
As regras marcadas como **Aplicação** dependem de informação que o modelo atual não guarda.
Por isso, elas devem ser conferidas pelo sistema que usa o banco.

## Resumo

| Código | Regra | Onde é aplicada |
|---|---|---|
| RN01 | CPF único por pessoa | Banco — `uq_pessoa_cpf` |
| RN02 | Uma pessoa pode ser aluno e professor, mas tem no máximo um cadastro de cada | Banco — `uq_aluno_pessoa`, `uq_professor_pessoa` |
| RN03 | Situação do aluno e valores padrão do cadastro | Banco — `ck_aluno_situacao`, `DEFAULT` |
| RN04 | CPF precisa ser válido | Banco — `trg_pessoa_bi/bu` + `fn_valida_cpf` |
| RN05 | Data de nascimento não pode estar no futuro | Banco — `trg_pessoa_bi/bu` |
| RN06 | Titulação do professor | Banco — `ck_professor_titulacao` |
| RN07 | Nível do curso e cargas horárias positivas | Banco — `ck_curso_nivel`, `ck_curso_carga`, `ck_disciplina_carga` |
| RN08 | Curso de mestrado/doutorado pertence a um programa de pós; graduação/especialização não | Banco — `trg_curso_bi/bu` |
| RN09 | Registros com dependentes não podem ser excluídos | Banco — FKs `ON DELETE RESTRICT ON UPDATE CASCADE` |
| RN10 | Semestre no formato `AAAA/S` | Banco — `ck_turma_semestre` |
| RN11 | Nota de 0 a 10 (ou vazia) e frequência de 0 a 100% | Banco — `ck_alunoturma_nota`, `ck_alunoturma_freq` |
| RN12 | Só aluno ativo pode ser inscrito em turma | Banco — `trg_aluno_turma_bi` |
| RN13 | No máximo uma turma da mesma disciplina por semestre para cada aluno | Banco — `trg_aluno_turma_bi` |
| RN14 | Critério de aprovação: nota ≥ 6,00 e frequência ≥ 75% | Banco — `fn_situacao_disciplina` |
| RN15 | Orientador precisa ser mestre ou doutor | Banco — `trg_orientacao_bi/bu` |
| RN16 | Só aluno ativo pode iniciar uma orientação | Banco — `trg_orientacao_bi` |
| RN17 | Professor não pode orientar a si mesmo | Banco — `trg_orientacao_bi/bu` |
| RN18 | Coeficiente de rendimento ponderado pela carga horária | Banco — `sp_historico_aluno` |
| RN19 | Cadastro de aluno é atômico (pessoa + aluno juntos ou nada) | Banco — `sp_cadastrar_aluno` |
| RN20 | Orientação apenas para alunos de pós-graduação | Aplicação |
| RN21 | Aluno só se inscreve em disciplinas do próprio curso | Aplicação |

## Detalhamento

### Pessoas, alunos e professores

**RN01 — CPF único.** Cada pessoa é cadastrada uma única vez, identificada pelo CPF.
Isso evita duplicidade quando a mesma pessoa aparece em papéis diferentes.

**RN02 — Papéis de uma pessoa.** Os dados pessoais ficam em `pessoa`, e os papéis ficam em
`aluno` e `professor`. Uma pessoa pode ser aluno e professor ao mesmo tempo (por exemplo,
um professor que faz mestrado), mas não pode ter dois cadastros de aluno nem dois de professor.

**RN03 — Situação do aluno.** A situação só aceita `ativo`, `trancado`, `formado` ou
`desligado`. Todo aluno novo entra como `ativo`, com data de ingresso igual à data atual,
a menos que outra data seja informada.

**RN04 — CPF válido.** Além de ter 11 dígitos numéricos, o CPF precisa ter os dois dígitos
verificadores corretos, calculados pelo algoritmo oficial da Receita Federal (pesos 10..2 e 11..2,
módulo 11). Sequências repetidas como `11111111111` são recusadas. A regra vale na inclusão e
na alteração.

**RN05 — Data de nascimento.** Não é possível cadastrar uma pessoa nascida no futuro.

**RN06 — Titulação.** O professor tem uma titulação: `especialista`, `mestre` ou `doutor`.

### Cursos, disciplinas e turmas

**RN07 — Nível e carga horária.** O curso tem um nível: `graduacao`, `especializacao`,
`mestrado` ou `doutorado`. A carga horária de cursos e disciplinas precisa ser maior que zero.

**RN08 — Curso e programa de pós.** Cursos de mestrado e doutorado precisam estar ligados a um
programa de pós-graduação. Cursos de graduação e especialização não podem estar.
*Por que trigger e não CHECK:* o MySQL não permite `CHECK` em coluna que participa de uma FK
com `ON UPDATE CASCADE` (erro 3823), como `curso.id_programa`.

**RN09 — Integridade referencial.** Todas as chaves estrangeiras usam
`ON DELETE RESTRICT ON UPDATE CASCADE`. Não é possível excluir, por exemplo, uma disciplina
que já tem turmas, nem um aluno que já tem notas. Isso preserva o histórico acadêmico.
Se uma chave mudar, a mudança é propagada para as tabelas dependentes.

**RN10 — Semestre.** O período letivo da turma segue o formato `AAAA/S`, com semestre 1 ou 2
(ex.: `2026/2`). Essa regra estava no dicionário de dados e foi incluída no script físico
(veja `sql/migrations/001_ck_turma_semestre.sql`).

### Inscrições, notas e aprovação

**RN11 — Limites de nota e frequência.** A nota final vai de 0 a 10 e pode ficar vazia enquanto
a disciplina está em andamento. A frequência vai de 0 a 100% e começa em 0.

**RN12 — Inscrição só para aluno ativo.** Alunos trancados, formados ou desligados não podem
ser inscritos em novas turmas. A regra vale só na inscrição. Por isso, depois que o aluno muda
de situação, ainda é possível corrigir as notas que ele já tem.

**RN13 — Uma turma por disciplina no semestre.** Se uma disciplina tem várias turmas no mesmo
semestre, o aluno só pode se inscrever em uma delas.

**RN14 — Critério de aprovação.** A situação do aluno em uma disciplina é calculada,
não digitada:

| Condição | Situação |
|---|---|
| nota final ainda não lançada | `cursando` |
| frequência < 75% | `reprovado por falta` (prevalece sobre a nota) |
| nota final < 6,00 | `reprovado por nota` |
| nota ≥ 6,00 e frequência ≥ 75% | `aprovado` |

**RN18 — Coeficiente de rendimento (CR).** O CR é a média das notas finais lançadas, ponderada
pela carga horária de cada disciplina: `Σ(nota × carga) / Σ(carga)`. Disciplinas em andamento
(sem nota) não entram no cálculo.

**RN19 — Cadastro atômico.** O cadastro de um aluno grava a pessoa e o aluno em uma única
transação. Se qualquer parte falhar (CPF inválido, RA repetido...), nada é gravado.
Se o CPF já existir (por exemplo, um professor), a pessoa existente é reaproveitada.

### Orientação de pós-graduação

**RN15 — Titulação do orientador.** Só professores mestres ou doutores podem orientar.

**RN16 — Orientando ativo.** Uma orientação só pode ser iniciada para aluno com situação `ativo`.

**RN17 — Sem auto-orientação.** Como uma pessoa pode ser professor e aluno ao mesmo tempo
(RN02), o banco impede que ela seja orientadora de si mesma.

### Regras que ficam na aplicação

**RN20 — Orientação apenas para alunos de pós.** **RN21 — Inscrição em disciplinas do próprio curso.**
No modelo atual, a tabela `aluno` não guarda a qual curso o aluno pertence. Sem essa informação,
o banco não consegue saber se o aluno é de graduação ou de pós, nem se a disciplina é do curso dele.
Essas duas regras devem ser conferidas pelo sistema. Se no futuro o modelo ganhar um vínculo
aluno → curso, elas podem virar triggers como as demais.
