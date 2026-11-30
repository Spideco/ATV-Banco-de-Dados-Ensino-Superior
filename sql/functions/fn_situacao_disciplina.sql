-- fn_situacao_disciplina
-- Calcula a situação do aluno em uma turma a partir da nota final e da frequência.
-- Critério de aprovação: nota final >= 6,00 E frequência >= 75%.
-- Entrada: p_nota_final DECIMAL(4,2) (NULL = nota ainda não lançada)
--          p_frequencia DECIMAL(5,2)
-- Saída:   'cursando' | 'aprovado' | 'reprovado por falta' | 'reprovado por nota'

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP FUNCTION IF EXISTS fn_situacao_disciplina;

DELIMITER $$

CREATE FUNCTION fn_situacao_disciplina(p_nota_final DECIMAL(4,2), p_frequencia DECIMAL(5,2))
RETURNS VARCHAR(20)
DETERMINISTIC
NO SQL
BEGIN
  IF p_nota_final IS NULL THEN
    RETURN 'cursando';
  ELSEIF p_frequencia < 75 THEN
    -- a reprovação por falta prevalece sobre a nota
    RETURN 'reprovado por falta';
  ELSEIF p_nota_final < 6 THEN
    RETURN 'reprovado por nota';
  END IF;
  RETURN 'aprovado';
END$$

DELIMITER ;
