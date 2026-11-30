-- fn_valida_cpf
-- Valida um CPF (apenas números) pelos dígitos verificadores.
-- Entrada: p_cpf CHAR(11)
-- Saída:   1 = CPF válido | 0 = CPF inválido
--
-- Implementação: depois de conferir o formato, o CPF é convertido em número e os
-- dígitos são extraídos com MOD 10 / DIV 10, da direita para a esquerda.
-- (No MySQL 8.4, SUBSTRING sobre o parâmetro CHAR dentro da função devolveu sempre
-- o primeiro caractere; a versão aritmética evita esse problema.)

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP FUNCTION IF EXISTS fn_valida_cpf;

DELIMITER $$

CREATE FUNCTION fn_valida_cpf(p_cpf CHAR(11))
RETURNS TINYINT
DETERMINISTIC
NO SQL
BEGIN
  DECLARE v_num   BIGINT UNSIGNED;
  DECLARE v_d10   INT;
  DECLARE v_d11   INT;
  DECLARE v_dig   INT;
  DECLARE v_peso  INT DEFAULT 2;
  DECLARE v_soma1 INT DEFAULT 0;
  DECLARE v_soma2 INT DEFAULT 0;
  DECLARE v_dv1   INT;
  DECLARE v_dv2   INT;

  -- precisa ter exatamente 11 dígitos numéricos
  IF p_cpf IS NULL OR p_cpf NOT REGEXP '^[0-9]{11}$' THEN
    RETURN 0;
  END IF;

  SET v_num = CAST(p_cpf AS UNSIGNED);

  -- sequências repetidas (00000000000, 11111111111...) passam no cálculo mas são inválidas;
  -- todas elas são múltiplos de 11111111111
  IF v_num MOD 11111111111 = 0 THEN
    RETURN 0;
  END IF;

  -- separa os dois dígitos verificadores informados
  SET v_d11 = v_num MOD 10;
  SET v_num = v_num DIV 10;
  SET v_d10 = v_num MOD 10;
  SET v_num = v_num DIV 10;

  -- percorre os 9 primeiros dígitos da direita para a esquerda:
  --   1º DV usa pesos 2..10 (o 9º dígito tem peso 2, o 1º tem peso 10)
  --   2º DV usa pesos 3..11 nesses dígitos, mais peso 2 no 1º DV
  WHILE v_peso <= 10 DO
    SET v_dig   = v_num MOD 10;
    SET v_soma1 = v_soma1 + v_dig * v_peso;
    SET v_soma2 = v_soma2 + v_dig * (v_peso + 1);
    SET v_num   = v_num DIV 10;
    SET v_peso  = v_peso + 1;
  END WHILE;
  SET v_soma2 = v_soma2 + v_d10 * 2;

  SET v_dv1 = (v_soma1 * 10) MOD 11;
  IF v_dv1 = 10 THEN SET v_dv1 = 0; END IF;

  SET v_dv2 = (v_soma2 * 10) MOD 11;
  IF v_dv2 = 10 THEN SET v_dv2 = 0; END IF;

  RETURN IF(v_dv1 = v_d10 AND v_dv2 = v_d11, 1, 0);
END$$

DELIMITER ;
