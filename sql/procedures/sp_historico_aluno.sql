-- sp_historico_aluno
-- Devolve o histórico escolar do aluno (uma linha por disciplina cursada, por semestre)
-- e calcula o coeficiente de rendimento: média das notas lançadas ponderada pela
-- carga horária das disciplinas. Disciplinas sem nota ('cursando') ficam de fora do cálculo.
--
-- Entrada: p_ra          VARCHAR(15)
-- Saída:   p_coeficiente DECIMAL(4,2)  NULL se nenhuma nota foi lançada
--          + conjunto de resultados com o histórico

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

DROP PROCEDURE IF EXISTS sp_historico_aluno;

DELIMITER $$

CREATE PROCEDURE sp_historico_aluno(
  IN  p_ra          VARCHAR(15),
  OUT p_coeficiente DECIMAL(4,2)
)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM aluno WHERE ra = p_ra) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aluno não encontrado.';
  END IF;

  SELECT ROUND(SUM(nota_final * carga_horaria) / SUM(carga_horaria), 2)
    INTO p_coeficiente
    FROM vw_boletim
   WHERE ra = p_ra
     AND nota_final IS NOT NULL;

  SELECT semestre, nm_curso, nm_disciplina, carga_horaria,
         nm_professor, nota_final, frequencia, situacao
    FROM vw_boletim
   WHERE ra = p_ra
   ORDER BY semestre, nm_disciplina;
END$$

DELIMITER ;
