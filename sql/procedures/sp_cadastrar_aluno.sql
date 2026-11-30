-- sp_cadastrar_aluno
-- Cadastra um aluno em uma única transação: cria a pessoa (ou reaproveita a pessoa
-- já cadastrada com o mesmo CPF, ex.: um professor que passa a ser aluno) e cria o aluno.
--
-- Entrada: p_ra            VARCHAR(15)  RA do novo aluno
--          p_nm_pessoa     VARCHAR(100) nome completo
--          p_cpf           CHAR(11)     CPF, só números (validado pelo trigger da tabela pessoa)
--          p_dt_nascimento DATE
--          p_dt_ingresso   DATE         NULL = data atual
-- Saída:   p_id_pessoa     INT          id da pessoa vinculada ao aluno

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP PROCEDURE IF EXISTS sp_cadastrar_aluno;

DELIMITER $$

CREATE PROCEDURE sp_cadastrar_aluno(
  IN  p_ra            VARCHAR(15),
  IN  p_nm_pessoa     VARCHAR(100),
  IN  p_cpf           CHAR(11),
  IN  p_dt_nascimento DATE,
  IN  p_dt_ingresso   DATE,
  OUT p_id_pessoa     INT
)
BEGIN
  -- qualquer erro desfaz a pessoa e o aluno juntos e devolve o erro original
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  SET p_id_pessoa = NULL;

  START TRANSACTION;

  IF EXISTS (SELECT 1 FROM aluno WHERE ra = p_ra) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Já existe um aluno com este RA.';
  END IF;

  SELECT id_pessoa INTO p_id_pessoa FROM pessoa WHERE cpf = p_cpf;

  IF p_id_pessoa IS NULL THEN
    INSERT INTO pessoa (nm_pessoa, cpf, dt_nascimento)
    VALUES (p_nm_pessoa, p_cpf, p_dt_nascimento);
    SET p_id_pessoa = LAST_INSERT_ID();
  ELSEIF EXISTS (SELECT 1 FROM aluno WHERE id_pessoa = p_id_pessoa) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Esta pessoa (CPF) já está cadastrada como aluno.';
  END IF;

  INSERT INTO aluno (ra, id_pessoa, dt_ingresso)
  VALUES (p_ra, p_id_pessoa, COALESCE(p_dt_ingresso, CURRENT_DATE));

  COMMIT;
END$$

DELIMITER ;
