-- Testes automatizados das regras de negócio e dos objetos programáveis.
-- Cria dados fictícios (instituição "TESTE - ...", RAs "TST..."), confere cada regra,
-- mostra um relatório OK/FALHOU e, no final, apaga todos os dados de teste.
-- Execute a partir da pasta raiz do repositório:
--   mysql -u root -p -e "source sql/tests/test_objetos.sql"

USE ensino_superior;

-- textos fixos usam a mesma collation das tabelas (evita o erro 1267, "Illegal mix of collations")
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- Procedimentos auxiliares (removidos no final)
-- ---------------------------------------------------------------------------

DROP PROCEDURE IF EXISTS tst_limpar;
DROP PROCEDURE IF EXISTS tst_ok;
DROP PROCEDURE IF EXISTS tst_erro;

DELIMITER $$

-- Apaga os dados de teste respeitando a ordem das FKs (todas são ON DELETE RESTRICT)
CREATE PROCEDURE tst_limpar()
BEGIN
  DELETE FROM orientacao  WHERE ra LIKE 'TST%';
  DELETE FROM aluno_turma WHERE ra LIKE 'TST%';

  DELETE t FROM turma t
    JOIN disciplina   d  ON d.id_disciplina    = t.id_disciplina
    JOIN curso        c  ON c.id_curso         = d.id_curso
    JOIN departamento dp ON dp.id_departamento = c.id_departamento
    JOIN instituicao  i  ON i.id_instituicao   = dp.id_instituicao
   WHERE i.nm_instituicao LIKE 'TESTE - %';

  DELETE d FROM disciplina d
    JOIN curso        c  ON c.id_curso         = d.id_curso
    JOIN departamento dp ON dp.id_departamento = c.id_departamento
    JOIN instituicao  i  ON i.id_instituicao   = dp.id_instituicao
   WHERE i.nm_instituicao LIKE 'TESTE - %';

  DELETE c FROM curso c
    JOIN departamento dp ON dp.id_departamento = c.id_departamento
    JOIN instituicao  i  ON i.id_instituicao   = dp.id_instituicao
   WHERE i.nm_instituicao LIKE 'TESTE - %';

  DELETE pg FROM programa_pos pg
    JOIN departamento dp ON dp.id_departamento = pg.id_departamento
    JOIN instituicao  i  ON i.id_instituicao   = dp.id_instituicao
   WHERE i.nm_instituicao LIKE 'TESTE - %';

  DELETE pr FROM professor pr
    JOIN departamento dp ON dp.id_departamento = pr.id_departamento
    JOIN instituicao  i  ON i.id_instituicao   = dp.id_instituicao
   WHERE i.nm_instituicao LIKE 'TESTE - %';

  DELETE FROM aluno WHERE ra LIKE 'TST%';

  DELETE FROM pessoa
   WHERE cpf IN ('52601815906', '08301661305', '18609139034',
                 '99603082430', '62819482112', '99351819019');

  DELETE dp FROM departamento dp
    JOIN instituicao i ON i.id_instituicao = dp.id_instituicao
   WHERE i.nm_instituicao LIKE 'TESTE - %';

  DELETE FROM instituicao WHERE nm_instituicao LIKE 'TESTE - %';
END$$

-- Registra um teste de condição verdadeira/falsa
CREATE PROCEDURE tst_ok(IN p_caso VARCHAR(200), IN p_cond BOOLEAN, IN p_detalhe TEXT)
BEGIN
  INSERT INTO tst_resultado (caso, ok, detalhe)
  VALUES (p_caso, COALESCE(p_cond, FALSE), p_detalhe);
END$$

-- Executa um comando que DEVE falhar e confere se a mensagem de erro é a esperada
CREATE PROCEDURE tst_erro(IN p_caso VARCHAR(200), IN p_sql TEXT, IN p_msg_esperada VARCHAR(200))
BEGIN
  DECLARE v_msg TEXT DEFAULT NULL;
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;

  SET @tst_sql = p_sql;
  PREPARE tst_stmt FROM @tst_sql;
  EXECUTE tst_stmt;
  DEALLOCATE PREPARE tst_stmt;

  INSERT INTO tst_resultado (caso, ok, detalhe)
  VALUES (p_caso,
          v_msg IS NOT NULL AND v_msg LIKE CONCAT('%', p_msg_esperada, '%'),
          COALESCE(v_msg, 'ERRO ESPERADO NÃO OCORREU'));
END$$

DELIMITER ;

DROP TEMPORARY TABLE IF EXISTS tst_resultado;
CREATE TEMPORARY TABLE tst_resultado (
  id      INT AUTO_INCREMENT PRIMARY KEY,
  caso    VARCHAR(200),
  ok      BOOLEAN,
  detalhe TEXT
);

CALL tst_limpar();

-- ---------------------------------------------------------------------------
-- Dados de teste (caminho feliz: tudo aqui precisa funcionar)
-- ---------------------------------------------------------------------------

INSERT INTO instituicao (nm_instituicao) VALUES ('TESTE - Faculdade de Tecnologia');
SET @inst = LAST_INSERT_ID();

INSERT INTO departamento (id_instituicao, nm_departamento) VALUES (@inst, 'Computação');
SET @dep = LAST_INSERT_ID();

INSERT INTO pessoa (nm_pessoa, cpf, dt_nascimento) VALUES ('Prof. Doutor Teste', '52601815906', '1980-03-03');
SET @pes_dr = LAST_INSERT_ID();
INSERT INTO pessoa (nm_pessoa, cpf, dt_nascimento) VALUES ('Prof. Especialista Teste', '08301661305', '1985-07-21');
SET @pes_esp = LAST_INSERT_ID();

INSERT INTO professor (id_pessoa, id_departamento, titulacao) VALUES (@pes_dr, @dep, 'doutor');
SET @prof_dr = LAST_INSERT_ID();
INSERT INTO professor (id_pessoa, id_departamento, titulacao) VALUES (@pes_esp, @dep, 'especialista');
SET @prof_esp = LAST_INSERT_ID();

INSERT INTO programa_pos (id_departamento, nm_programa) VALUES (@dep, 'Programa de Pós em Computação');
SET @prog = LAST_INSERT_ID();

INSERT INTO curso (id_departamento, id_programa, nm_curso, nivel, carga_horaria)
VALUES (@dep, NULL, 'Análise e Desenvolvimento de Sistemas', 'graduacao', 2400);
SET @c_grad = LAST_INSERT_ID();
INSERT INTO curso (id_departamento, id_programa, nm_curso, nivel, carga_horaria)
VALUES (@dep, @prog, 'Mestrado em Computação', 'mestrado', 960);
SET @c_mest = LAST_INSERT_ID();

INSERT INTO disciplina (id_curso, nm_disciplina, carga_horaria) VALUES (@c_grad, 'Banco de Dados', 80);
SET @d_bd = LAST_INSERT_ID();
INSERT INTO disciplina (id_curso, nm_disciplina, carga_horaria) VALUES (@c_grad, 'Algoritmos', 40);
SET @d_alg = LAST_INSERT_ID();
INSERT INTO disciplina (id_curso, nm_disciplina, carga_horaria) VALUES (@c_mest, 'Metodologia Científica', 60);
SET @d_met = LAST_INSERT_ID();

INSERT INTO turma (id_disciplina, id_professor, semestre) VALUES (@d_bd, @prof_dr, '2026/2');
SET @t_bd = LAST_INSERT_ID();
INSERT INTO turma (id_disciplina, id_professor, semestre) VALUES (@d_bd, @prof_esp, '2026/2');
SET @t_bd_b = LAST_INSERT_ID();
INSERT INTO turma (id_disciplina, id_professor, semestre) VALUES (@d_alg, @prof_esp, '2026/2');
SET @t_alg = LAST_INSERT_ID();
INSERT INTO turma (id_disciplina, id_professor, semestre) VALUES (@d_met, @prof_dr, '2026/2');
SET @t_met = LAST_INSERT_ID();

CALL sp_cadastrar_aluno('TST001', 'Ana Teste',   '18609139034', '2004-05-10', NULL,         @id_ana);
CALL sp_cadastrar_aluno('TST002', 'Bruno Teste', '99603082430', '2003-01-20', '2025-02-01', @id_bruno);
CALL sp_cadastrar_aluno('TST003', 'Carla Teste', '62819482112', '2002-09-15', NULL,         @id_carla);
UPDATE aluno SET situacao = 'trancado' WHERE ra = 'TST003';
-- o professor doutor também passa a ser aluno: a pessoa deve ser reaproveitada pelo CPF
CALL sp_cadastrar_aluno('TST004', 'Prof. Doutor Teste', '52601815906', '1980-03-03', NULL, @id_prof_aluno);

CALL sp_matricular_aluno('TST001', @t_bd);
CALL sp_matricular_aluno('TST001', @t_alg);
CALL sp_matricular_aluno('TST002', @t_bd);
CALL sp_matricular_aluno('TST002', @t_alg);
CALL sp_matricular_aluno('TST004', @t_met);

CALL sp_lancar_nota('TST001', @t_bd,  8.50, 90, @sit_ana_bd);
CALL sp_lancar_nota('TST001', @t_alg, 7.00, 60, @sit_ana_alg);
CALL sp_lancar_nota('TST002', @t_bd,  4.00, 80, @sit_bruno_bd);

INSERT INTO orientacao (ra, id_professor) VALUES ('TST002', @prof_dr);
SET @ori = LAST_INSERT_ID();

-- ---------------------------------------------------------------------------
-- Functions
-- ---------------------------------------------------------------------------

CALL tst_ok('fn_valida_cpf: CPF válido',                 fn_valida_cpf('52998224725') = 1, 'esperado 1');
CALL tst_ok('fn_valida_cpf: dígito verificador errado',  fn_valida_cpf('52998224724') = 0, 'esperado 0');
CALL tst_ok('fn_valida_cpf: números repetidos',          fn_valida_cpf('11111111111') = 0, 'esperado 0');
CALL tst_ok('fn_valida_cpf: com letras/curto',           fn_valida_cpf('123.456.789') = 0, 'esperado 0');
CALL tst_ok('fn_situacao_disciplina: sem nota',          fn_situacao_disciplina(NULL, 100) = 'cursando', 'esperado cursando');
CALL tst_ok('fn_situacao_disciplina: limite 6,00 e 75%', fn_situacao_disciplina(6.00, 75) = 'aprovado', 'esperado aprovado');
CALL tst_ok('fn_situacao_disciplina: falta prevalece',   fn_situacao_disciplina(3.00, 50) = 'reprovado por falta', 'esperado reprovado por falta');
CALL tst_ok('fn_idade: anos completos',                  fn_idade('2000-01-01') = TIMESTAMPDIFF(YEAR, '2000-01-01', CURRENT_DATE), 'idade em anos completos');

-- ---------------------------------------------------------------------------
-- Procedures (caminho feliz)
-- ---------------------------------------------------------------------------

CALL tst_ok('sp_cadastrar_aluno: cria pessoa + aluno',
  (SELECT COUNT(*) FROM vw_alunos WHERE ra IN ('TST001', 'TST002', 'TST003', 'TST004')) = 4, '4 alunos de teste');
CALL tst_ok('sp_cadastrar_aluno: ingresso padrão = hoje',
  (SELECT dt_ingresso FROM aluno WHERE ra = 'TST001') = CURRENT_DATE, 'p_dt_ingresso NULL');
CALL tst_ok('sp_cadastrar_aluno: reaproveita pessoa pelo CPF',
  @id_prof_aluno = @pes_dr, CONCAT('id_pessoa devolvido = ', COALESCE(@id_prof_aluno, 'NULL')));
CALL tst_ok('sp_lancar_nota: 8,50 e 90% = aprovado',             @sit_ana_bd   = 'aprovado',            @sit_ana_bd);
CALL tst_ok('sp_lancar_nota: 7,00 e 60% = reprovado por falta',  @sit_ana_alg  = 'reprovado por falta', @sit_ana_alg);
CALL tst_ok('sp_lancar_nota: 4,00 e 80% = reprovado por nota',   @sit_bruno_bd = 'reprovado por nota',  @sit_bruno_bd);

CALL sp_historico_aluno('TST001', @cr_ana);
CALL tst_ok('sp_historico_aluno: CR ponderado (8,5x80 + 7x40)/120 = 8,00',
  @cr_ana = 8.00, CONCAT('CR = ', COALESCE(@cr_ana, 'NULL')));

-- ---------------------------------------------------------------------------
-- Views
-- ---------------------------------------------------------------------------

CALL tst_ok('vw_alunos: idade calculada',
  (SELECT idade FROM vw_alunos WHERE ra = 'TST001') = fn_idade('2004-05-10'), 'Ana, nascida em 2004-05-10');
CALL tst_ok('vw_professores: departamento e instituição',
  (SELECT COUNT(*) FROM vw_professores WHERE nm_instituicao = 'TESTE - Faculdade de Tecnologia') = 2, '2 professores');
CALL tst_ok('vw_boletim: inscrição sem nota = cursando',
  (SELECT situacao FROM vw_boletim WHERE ra = 'TST002' AND id_turma = @t_alg) = 'cursando', 'Bruno em Algoritmos');
CALL tst_ok('vw_turmas_resumo: 2 alunos, média 6,25, 1 aprovado',
  (SELECT qtd_alunos = 2 AND media_notas = 6.25 AND qtd_aprovados = 1 FROM vw_turmas_resumo WHERE id_turma = @t_bd),
  'turma de Banco de Dados');
CALL tst_ok('vw_turmas_resumo: turma sem alunos aparece zerada',
  (SELECT qtd_alunos = 0 AND qtd_aprovados = 0 FROM vw_turmas_resumo WHERE id_turma = @t_bd_b), 'turma B de Banco de Dados');
CALL tst_ok('vw_orientacoes: orientação válida registrada',
  (SELECT nm_orientador FROM vw_orientacoes WHERE id_orientacao = @ori) = 'Prof. Doutor Teste', 'Bruno com o doutor');

-- ---------------------------------------------------------------------------
-- Regras que devem BLOQUEAR a operação
-- ---------------------------------------------------------------------------

CALL tst_erro('RN04 trg_pessoa: CPF inválido',
  "INSERT INTO pessoa (nm_pessoa, cpf, dt_nascimento) VALUES ('X', '12345678900', '2000-01-01')", 'CPF inválido');
CALL tst_erro('RN04 trg_pessoa: alterar para CPF inválido',
  "UPDATE pessoa SET cpf = '11111111111' WHERE cpf = '18609139034'", 'CPF inválido');
CALL tst_erro('RN05 trg_pessoa: nascimento no futuro',
  "INSERT INTO pessoa (nm_pessoa, cpf, dt_nascimento) VALUES ('X', '99351819019', '2999-01-01')", 'futuro');
CALL tst_erro('RN08 trg_curso: mestrado sem programa',
  "INSERT INTO curso (id_departamento, id_programa, nm_curso, nivel, carga_horaria) VALUES (@dep, NULL, 'X', 'mestrado', 100)",
  'precisa de um programa');
CALL tst_erro('RN08 trg_curso: graduação com programa',
  "INSERT INTO curso (id_departamento, id_programa, nm_curso, nivel, carga_horaria) VALUES (@dep, @prog, 'X', 'graduacao', 100)",
  'não pertence a programa');
CALL tst_erro('RN08 trg_curso: alterar mestrado para sem programa',
  "UPDATE curso SET id_programa = NULL WHERE id_curso = @c_mest", 'precisa de um programa');
CALL tst_erro('RN10 ck_turma_semestre: formato 2026-2',
  "INSERT INTO turma (id_disciplina, id_professor, semestre) VALUES (@d_bd, @prof_dr, '2026-2')", 'ck_turma_semestre');
CALL tst_erro('RN10 ck_turma_semestre: semestre 3',
  "INSERT INTO turma (id_disciplina, id_professor, semestre) VALUES (@d_bd, @prof_dr, '2026/3')", 'ck_turma_semestre');
CALL tst_erro('RN11 ck_alunoturma_nota: nota 11',
  "CALL sp_lancar_nota('TST002', @t_alg, 11, 80, @x)", 'ck_alunoturma_nota');
CALL tst_erro('RN11 ck_alunoturma_freq: frequência 120%',
  "CALL sp_lancar_nota('TST002', @t_alg, 7, 120, @x)", 'ck_alunoturma_freq');
CALL tst_erro('RN12 trg_aluno_turma: aluno trancado',
  "CALL sp_matricular_aluno('TST003', @t_bd)", 'Somente alunos ativos');
CALL tst_erro('RN12 trg_aluno_turma: INSERT direto também é bloqueado',
  "INSERT INTO aluno_turma (ra, id_turma) VALUES ('TST003', @t_bd)", 'Somente alunos ativos');
CALL tst_erro('RN13 trg_aluno_turma: 2 turmas da mesma disciplina no semestre',
  "CALL sp_matricular_aluno('TST001', @t_bd_b)", 'outra turma desta disciplina');
CALL tst_erro('sp_matricular_aluno: inscrição repetida',
  "CALL sp_matricular_aluno('TST001', @t_bd)", 'inscrito nesta turma');
CALL tst_erro('sp_matricular_aluno: aluno inexistente',
  "CALL sp_matricular_aluno('TST999', @t_bd)", 'Aluno não encontrado');
CALL tst_erro('sp_matricular_aluno: turma inexistente',
  "CALL sp_matricular_aluno('TST001', -1)", 'Turma não encontrada');
CALL tst_erro('sp_lancar_nota: aluno não inscrito',
  "CALL sp_lancar_nota('TST002', @t_met, 7, 80, @x)", 'não está inscrito');
CALL tst_erro('sp_lancar_nota: nota não informada',
  "CALL sp_lancar_nota('TST002', @t_alg, NULL, 80, @x)", 'Informe a nota');
CALL tst_erro('sp_cadastrar_aluno: RA repetido',
  "CALL sp_cadastrar_aluno('TST001', 'X', '99351819019', '2000-01-01', NULL, @x)", 'Já existe um aluno com este RA');
CALL tst_erro('sp_cadastrar_aluno: CPF já é aluno',
  "CALL sp_cadastrar_aluno('TST010', 'X', '18609139034', '2000-01-01', NULL, @x)", 'já está cadastrada como aluno');
CALL tst_erro('sp_cadastrar_aluno: CPF inválido',
  "CALL sp_cadastrar_aluno('TST011', 'X', '00000000000', '2000-01-01', NULL, @x)", 'CPF inválido');
CALL tst_ok('sp_cadastrar_aluno: erro desfaz tudo (rollback)',
  NOT EXISTS (SELECT 1 FROM aluno WHERE ra IN ('TST010', 'TST011'))
  AND NOT EXISTS (SELECT 1 FROM pessoa WHERE cpf IN ('99351819019', '00000000000')),
  'nenhuma pessoa/aluno criado pelas chamadas com erro');
CALL tst_erro('RN15 trg_orientacao: orientador especialista',
  "INSERT INTO orientacao (ra, id_professor) VALUES ('TST001', @prof_esp)", 'mestre ou doutor');
CALL tst_erro('RN15 trg_orientacao: trocar para orientador especialista',
  "UPDATE orientacao SET id_professor = @prof_esp WHERE id_orientacao = @ori", 'mestre ou doutor');
CALL tst_erro('RN16 trg_orientacao: aluno trancado',
  "INSERT INTO orientacao (ra, id_professor) VALUES ('TST003', @prof_dr)", 'Somente alunos ativos');
CALL tst_erro('RN17 trg_orientacao: professor orientando a si mesmo',
  "INSERT INTO orientacao (ra, id_professor) VALUES ('TST004', @prof_dr)", 'a si mesmo');

-- ---------------------------------------------------------------------------
-- Relatório
-- ---------------------------------------------------------------------------

SELECT id AS n, IF(ok, 'OK', 'FALHOU') AS resultado, caso, detalhe
  FROM tst_resultado
 ORDER BY id;

SELECT COUNT(*) AS total_testes,
       SUM(ok) AS ok,
       COUNT(*) - SUM(ok) AS falhas
  FROM tst_resultado;

-- ---------------------------------------------------------------------------
-- Limpeza
-- ---------------------------------------------------------------------------

CALL tst_limpar();
DROP TEMPORARY TABLE tst_resultado;
DROP PROCEDURE tst_limpar;
DROP PROCEDURE tst_ok;
DROP PROCEDURE tst_erro;
