-- fn_idade
-- Calcula a idade em anos completos na data atual.
-- Entrada: p_dt_nascimento DATE
-- Saída:   INT (idade em anos completos)

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP FUNCTION IF EXISTS fn_idade;

DELIMITER $$

-- NOT DETERMINISTIC: o resultado muda com a data atual
CREATE FUNCTION fn_idade(p_dt_nascimento DATE)
RETURNS INT
NOT DETERMINISTIC
NO SQL
BEGIN
  RETURN TIMESTAMPDIFF(YEAR, p_dt_nascimento, CURRENT_DATE);
END$$

DELIMITER ;
