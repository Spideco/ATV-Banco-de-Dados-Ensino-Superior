-- vw_orientacoes
-- Orientações de pós-graduação com o nome do aluno e do orientador.

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE OR REPLACE VIEW vw_orientacoes AS
SELECT
  o.id_orientacao,
  o.ra,
  pa.nm_pessoa       AS nm_aluno,
  a.situacao         AS situacao_aluno,
  o.id_professor,
  pp.nm_pessoa       AS nm_orientador,
  pr.titulacao       AS titulacao_orientador,
  o.dt_inicio
FROM orientacao o
JOIN aluno     a  ON a.ra            = o.ra
JOIN pessoa    pa ON pa.id_pessoa    = a.id_pessoa
JOIN professor pr ON pr.id_professor = o.id_professor
JOIN pessoa    pp ON pp.id_pessoa    = pr.id_pessoa;
