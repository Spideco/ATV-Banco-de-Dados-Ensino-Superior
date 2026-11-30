-- vw_professores
-- Professores com nome, titulação, departamento e instituição.

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE OR REPLACE VIEW vw_professores AS
SELECT
  pr.id_professor,
  p.nm_pessoa        AS nm_professor,
  pr.titulacao,
  d.id_departamento,
  d.nm_departamento,
  i.id_instituicao,
  i.nm_instituicao
FROM professor pr
JOIN pessoa       p ON p.id_pessoa       = pr.id_pessoa
JOIN departamento d ON d.id_departamento = pr.id_departamento
JOIN instituicao  i ON i.id_instituicao  = d.id_instituicao;
