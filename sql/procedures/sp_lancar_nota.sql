-- sp_lancar_nota
-- Lança (ou corrige) a nota final e a frequência de um aluno em uma turma
-- e devolve a situação resultante.
-- Os limites (nota de 0 a 10, frequência de 0 a 100) são garantidos pelos CHECKs da tabela.
--
-- Entrada: p_ra         VARCHAR(15)
--          p_id_turma   INT
--          p_nota_final DECIMAL(4,2)
--          p_frequencia DECIMAL(5,2)
-- Saída:   p_situacao   VARCHAR(20)  resultado de fn_situacao_disciplina

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP PROCEDURE IF EXISTS sp_lancar_nota;

DELIMITER $$

CREATE PROCEDURE sp_lancar_nota(
  IN  p_ra         VARCHAR(15),
  IN  p_id_turma   INT,
  IN  p_nota_final DECIMAL(4,2),
  IN  p_frequencia DECIMAL(5,2),
  OUT p_situacao   VARCHAR(20)
)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM aluno_turma WHERE ra = p_ra AND id_turma = p_id_turma) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aluno não está inscrito nesta turma.';
  END IF;

  IF p_nota_final IS NULL OR p_frequencia IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Informe a nota final e a frequência.';
  END IF;

  UPDATE aluno_turma
     SET nota_final = p_nota_final,
         frequencia = p_frequencia
   WHERE ra = p_ra
     AND id_turma = p_id_turma;

  SET p_situacao = fn_situacao_disciplina(p_nota_final, p_frequencia);
END$$

DELIMITER ;
