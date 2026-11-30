-- sp_matricular_aluno
-- Inscreve um aluno em uma turma, com nota vazia e frequência 0.
-- Verifica se o aluno e a turma existem e se a inscrição já foi feita, com mensagens claras.
-- As regras "aluno precisa estar ativo" e "uma turma por disciplina no semestre"
-- ficam no trigger trg_aluno_turma_bi, para valerem também em INSERTs diretos.
--
-- Entrada: p_ra       VARCHAR(15)
--          p_id_turma INT
-- Saída:   nenhuma

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP PROCEDURE IF EXISTS sp_matricular_aluno;

DELIMITER $$

CREATE PROCEDURE sp_matricular_aluno(
  IN p_ra       VARCHAR(15),
  IN p_id_turma INT
)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM aluno WHERE ra = p_ra) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aluno não encontrado.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM turma WHERE id_turma = p_id_turma) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Turma não encontrada.';
  END IF;

  IF EXISTS (SELECT 1 FROM aluno_turma WHERE ra = p_ra AND id_turma = p_id_turma) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aluno já está inscrito nesta turma.';
  END IF;

  INSERT INTO aluno_turma (ra, id_turma) VALUES (p_ra, p_id_turma);
END$$

DELIMITER ;
