-- vw_boletim
-- Uma linha por inscrição do aluno em turma: disciplina, curso, semestre, professor,
-- nota, frequência e situação calculada (fn_situacao_disciplina).

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE OR REPLACE VIEW vw_boletim AS
SELECT
  at.ra,
  pa.nm_pessoa       AS nm_aluno,
  t.id_turma,
  t.semestre,
  c.id_curso,
  c.nm_curso,
  d.id_disciplina,
  d.nm_disciplina,
  d.carga_horaria,
  pp.nm_pessoa       AS nm_professor,
  at.nota_final,
  at.frequencia,
  fn_situacao_disciplina(at.nota_final, at.frequencia) AS situacao
FROM aluno_turma at
JOIN aluno      a  ON a.ra            = at.ra
JOIN pessoa     pa ON pa.id_pessoa    = a.id_pessoa
JOIN turma      t  ON t.id_turma      = at.id_turma
JOIN disciplina d  ON d.id_disciplina = t.id_disciplina
JOIN curso      c  ON c.id_curso      = d.id_curso
JOIN professor  pr ON pr.id_professor = t.id_professor
JOIN pessoa     pp ON pp.id_pessoa    = pr.id_pessoa;
