-- Triggers da tabela pessoa (antes de INSERT e de UPDATE)
-- Regras:
--   RN04 - O CPF deve ser válido (11 dígitos e dígitos verificadores corretos).
--   RN05 - A data de nascimento não pode estar no futuro.

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP TRIGGER IF EXISTS trg_pessoa_bi;
DROP TRIGGER IF EXISTS trg_pessoa_bu;

DELIMITER $$

CREATE TRIGGER trg_pessoa_bi
BEFORE INSERT ON pessoa
FOR EACH ROW
BEGIN
  IF fn_valida_cpf(NEW.cpf) = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CPF inválido.';
  END IF;
  IF NEW.dt_nascimento > CURRENT_DATE THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Data de nascimento não pode estar no futuro.';
  END IF;
END$$

CREATE TRIGGER trg_pessoa_bu
BEFORE UPDATE ON pessoa
FOR EACH ROW
BEGIN
  IF fn_valida_cpf(NEW.cpf) = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CPF inválido.';
  END IF;
  IF NEW.dt_nascimento > CURRENT_DATE THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Data de nascimento não pode estar no futuro.';
  END IF;
END$$

DELIMITER ;
