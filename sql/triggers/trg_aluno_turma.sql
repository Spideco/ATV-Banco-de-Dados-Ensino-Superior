-- Trigger da tabela aluno_turma (antes de INSERT)
-- Regras:
--   RN12 - Só aluno com situação 'ativo' pode ser inscrito em uma turma.
--   RN13 - O aluno não pode se inscrever em duas turmas da mesma disciplina no mesmo semestre.
-- Obs.: só vale na inscrição (INSERT). Assim, depois que o aluno se forma ou tranca,
-- ainda é possível corrigir as notas e frequências que ele já tem.

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP TRIGGER IF EXISTS trg_aluno_turma_bi;

DELIMITER $$

CREATE TRIGGER trg_aluno_turma_bi
BEFORE INSERT ON aluno_turma
FOR EACH ROW
BEGIN
  IF (SELECT situacao FROM aluno WHERE ra = NEW.ra) <> 'ativo' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Somente alunos ativos podem ser inscritos em turmas.';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM aluno_turma at
      JOIN turma t_existente ON t_existente.id_turma = at.id_turma
      JOIN turma t_nova      ON t_nova.id_turma      = NEW.id_turma
     WHERE at.ra = NEW.ra
       AND at.id_turma <> NEW.id_turma
       AND t_existente.id_disciplina = t_nova.id_disciplina
       AND t_existente.semestre      = t_nova.semestre
  ) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aluno já está inscrito em outra turma desta disciplina no semestre.';
  END IF;
END$$

DELIMITER ;
