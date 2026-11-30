-- Triggers da tabela orientacao (antes de INSERT e de UPDATE)
-- Regras:
--   RN15 - O orientador precisa ter titulação de mestre ou doutor.
--   RN16 - Uma orientação nova só pode ser aberta para aluno 'ativo'.
--   RN17 - O professor não pode orientar a si mesmo (mesma pessoa como aluno e professor).

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP TRIGGER IF EXISTS trg_orientacao_bi;
DROP TRIGGER IF EXISTS trg_orientacao_bu;

DELIMITER $$

CREATE TRIGGER trg_orientacao_bi
BEFORE INSERT ON orientacao
FOR EACH ROW
BEGIN
  IF (SELECT titulacao FROM professor WHERE id_professor = NEW.id_professor) NOT IN ('mestre', 'doutor') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Orientador precisa ter titulação de mestre ou doutor.';
  END IF;

  IF (SELECT situacao FROM aluno WHERE ra = NEW.ra) <> 'ativo' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Somente alunos ativos podem iniciar uma orientação.';
  END IF;

  IF (SELECT id_pessoa FROM aluno WHERE ra = NEW.ra)
   = (SELECT id_pessoa FROM professor WHERE id_professor = NEW.id_professor) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O professor não pode orientar a si mesmo.';
  END IF;
END$$

-- Na alteração, as regras de orientador são conferidas só quando o orientador ou o aluno mudam.
CREATE TRIGGER trg_orientacao_bu
BEFORE UPDATE ON orientacao
FOR EACH ROW
BEGIN
  IF NEW.id_professor <> OLD.id_professor
     AND (SELECT titulacao FROM professor WHERE id_professor = NEW.id_professor) NOT IN ('mestre', 'doutor') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Orientador precisa ter titulação de mestre ou doutor.';
  END IF;

  IF (NEW.id_professor <> OLD.id_professor OR NEW.ra <> OLD.ra)
     AND (SELECT id_pessoa FROM aluno WHERE ra = NEW.ra)
       = (SELECT id_pessoa FROM professor WHERE id_professor = NEW.id_professor) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O professor não pode orientar a si mesmo.';
  END IF;
END$$

DELIMITER ;
