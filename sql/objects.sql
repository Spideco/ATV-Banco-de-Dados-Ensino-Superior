-- Cria (ou recria) todos os objetos programáveis: functions, views, procedures e triggers.
-- Pode ser executado quantas vezes for preciso: cada arquivo remove o objeto antes de criá-lo.
-- Execute a partir da pasta raiz do repositório:
--   mysql -u root -p -e "source sql/objects.sql"
-- A ordem importa: as views e os triggers usam as functions.

-- Functions
SOURCE sql/functions/fn_valida_cpf.sql;
SOURCE sql/functions/fn_situacao_disciplina.sql;
SOURCE sql/functions/fn_idade.sql;

-- Views
SOURCE sql/views/vw_alunos.sql;
SOURCE sql/views/vw_professores.sql;
SOURCE sql/views/vw_boletim.sql;
SOURCE sql/views/vw_turmas_resumo.sql;
SOURCE sql/views/vw_orientacoes.sql;

-- Procedures
SOURCE sql/procedures/sp_cadastrar_aluno.sql;
SOURCE sql/procedures/sp_matricular_aluno.sql;
SOURCE sql/procedures/sp_lancar_nota.sql;
SOURCE sql/procedures/sp_historico_aluno.sql;

-- Triggers
SOURCE sql/triggers/trg_pessoa.sql;
SOURCE sql/triggers/trg_curso.sql;
SOURCE sql/triggers/trg_aluno_turma.sql;
SOURCE sql/triggers/trg_orientacao.sql;
