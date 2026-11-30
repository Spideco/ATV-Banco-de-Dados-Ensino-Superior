-- Triggers da tabela curso (antes de INSERT e de UPDATE)
-- Regra:
--   RN08 - Cursos de mestrado e doutorado precisam pertencer a um programa de pós;
--          cursos de graduação e especialização não podem ter programa.
-- Obs.: no MySQL isso não pode ser um CHECK, porque id_programa é usado em uma FK
-- com ON UPDATE CASCADE (erro 3823). Por isso a regra fica em trigger.

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP TRIGGER IF EXISTS trg_curso_bi;
DROP TRIGGER IF EXISTS trg_curso_bu;

DELIMITER $$

CREATE TRIGGER trg_curso_bi
BEFORE INSERT ON curso
FOR EACH ROW
BEGIN
  IF NEW.nivel IN ('mestrado', 'doutorado') AND NEW.id_programa IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Curso de mestrado ou doutorado precisa de um programa de pós.';
  END IF;
  IF NEW.nivel IN ('graduacao', 'especializacao') AND NEW.id_programa IS NOT NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Curso de graduação ou especialização não pertence a programa de pós.';
  END IF;
END$$

CREATE TRIGGER trg_curso_bu
BEFORE UPDATE ON curso
FOR EACH ROW
BEGIN
  IF NEW.nivel IN ('mestrado', 'doutorado') AND NEW.id_programa IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Curso de mestrado ou doutorado precisa de um programa de pós.';
  END IF;
  IF NEW.nivel IN ('graduacao', 'especializacao') AND NEW.id_programa IS NOT NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Curso de graduação ou especialização não pertence a programa de pós.';
  END IF;
END$$

DELIMITER ;
