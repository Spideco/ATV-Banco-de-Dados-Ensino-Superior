-- vw_turmas_resumo
-- Indicadores por turma: quantidade de inscritos, média das notas lançadas e
-- quantidade de aprovados. Turmas sem alunos aparecem com zero (LEFT JOIN).

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE OR REPLACE VIEW vw_turmas_resumo AS
SELECT
  t.id_turma,
  t.semestre,
  d.nm_disciplina,
  c.nm_curso,
  pp.nm_pessoa                    AS nm_professor,
  COUNT(at.ra)                    AS qtd_alunos,
  ROUND(AVG(at.nota_final), 2)    AS media_notas,
  COALESCE(SUM(fn_situacao_disciplina(at.nota_final, at.frequencia) = 'aprovado'), 0)
                                  AS qtd_aprovados
FROM turma t
JOIN disciplina d       ON d.id_disciplina = t.id_disciplina
JOIN curso      c       ON c.id_curso      = d.id_curso
JOIN professor  pr      ON pr.id_professor = t.id_professor
JOIN pessoa     pp      ON pp.id_pessoa    = pr.id_pessoa
LEFT JOIN aluno_turma at ON at.id_turma    = t.id_turma
GROUP BY t.id_turma, t.semestre, d.nm_disciplina, c.nm_curso, pp.nm_pessoa;
