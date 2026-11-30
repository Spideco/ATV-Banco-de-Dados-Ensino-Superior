-- 03 - Chaves estrangeiras e regras de domínio (CHECK)

USE ensino_superior;

-- Referenciação das FKs nas tabelas criadas, adição de regras de domínio

ALTER TABLE departamento
  ADD CONSTRAINT fk_departamento_instituicao
  FOREIGN KEY (id_instituicao) REFERENCES instituicao (id_instituicao)
  ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE aluno
  ADD CONSTRAINT fk_aluno_pessoa
  FOREIGN KEY (id_pessoa) REFERENCES pessoa (id_pessoa)
  ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE professor
  ADD CONSTRAINT fk_professor_pessoa
  FOREIGN KEY (id_pessoa) REFERENCES pessoa (id_pessoa)
  ON UPDATE CASCADE ON DELETE RESTRICT,
  ADD CONSTRAINT fk_professor_departamento
  FOREIGN KEY (id_departamento) REFERENCES departamento (id_departamento)
  ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE programa_pos
  ADD CONSTRAINT fk_programa_departamento
  FOREIGN KEY (id_departamento) REFERENCES departamento (id_departamento)
  ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE curso
  ADD CONSTRAINT fk_curso_departamento
  FOREIGN KEY (id_departamento) REFERENCES departamento (id_departamento)
  ON UPDATE CASCADE ON DELETE RESTRICT,
  ADD CONSTRAINT fk_curso_programa
  FOREIGN KEY (id_programa) REFERENCES programa_pos (id_programa)
  ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE disciplina
  ADD CONSTRAINT fk_disciplina_curso
  FOREIGN KEY (id_curso) REFERENCES curso (id_curso)
  ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE turma
  ADD CONSTRAINT fk_turma_disciplina
  FOREIGN KEY (id_disciplina) REFERENCES disciplina (id_disciplina)
  ON UPDATE CASCADE ON DELETE RESTRICT,
  ADD CONSTRAINT fk_turma_professor
  FOREIGN KEY (id_professor) REFERENCES professor (id_professor)
  ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE aluno_turma
  ADD CONSTRAINT fk_alunoturma_aluno
  FOREIGN KEY (ra) REFERENCES aluno (ra)
  ON UPDATE CASCADE ON DELETE RESTRICT,
  ADD CONSTRAINT fk_alunoturma_turma
  FOREIGN KEY (id_turma) REFERENCES turma (id_turma)
  ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE orientacao
  ADD CONSTRAINT fk_orientacao_aluno
  FOREIGN KEY (ra) REFERENCES aluno (ra)
  ON UPDATE CASCADE ON DELETE RESTRICT,
  ADD CONSTRAINT fk_orientacao_professor
  FOREIGN KEY (id_professor) REFERENCES professor (id_professor)
  ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE aluno
  ADD CONSTRAINT ck_aluno_situacao
  CHECK (situacao IN ('ativo', 'trancado', 'formado', 'desligado'));

ALTER TABLE professor
  ADD CONSTRAINT ck_professor_titulacao
  CHECK (titulacao IN ('especialista', 'mestre', 'doutor'));

ALTER TABLE curso
  ADD CONSTRAINT ck_curso_nivel
  CHECK (nivel IN ('graduacao', 'especializacao', 'mestrado', 'doutorado')),
  ADD CONSTRAINT ck_curso_carga
  CHECK (carga_horaria > 0);

ALTER TABLE disciplina
  ADD CONSTRAINT ck_disciplina_carga
  CHECK (carga_horaria > 0);

ALTER TABLE turma
  ADD CONSTRAINT ck_turma_semestre
  CHECK (semestre REGEXP '^[0-9]{4}/[12]$');

ALTER TABLE aluno_turma
  ADD CONSTRAINT ck_alunoturma_nota
  CHECK (nota_final IS NULL OR nota_final BETWEEN 0 AND 10),
  ADD CONSTRAINT ck_alunoturma_freq
  CHECK (frequencia BETWEEN 0 AND 100);
