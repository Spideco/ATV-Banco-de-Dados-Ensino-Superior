-- vw_alunos
-- Cadastro completo do aluno: junta aluno + dados pessoais e calcula a idade.

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE OR REPLACE VIEW vw_alunos AS
SELECT
  a.ra,
  p.nm_pessoa                 AS nm_aluno,
  p.cpf,
  p.dt_nascimento,
  fn_idade(p.dt_nascimento)   AS idade,
  a.dt_ingresso,
  a.situacao
FROM aluno a
JOIN pessoa p ON p.id_pessoa = a.id_pessoa;
