-- Criação da base de dados "ensino_superior" para uso
CREATE DATABASE IF NOT EXISTS ensino_superior
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE ensino_superior;

-- Criação das tabelas com suas estruturas

-- Instituição de ensino (ex.: universidade)
CREATE TABLE instituicao (
  id_instituicao  INT AUTO_INCREMENT,
  nm_instituicao  VARCHAR(150) NOT NULL,
  CONSTRAINT pk_instituicao PRIMARY KEY (id_instituicao)
);

-- Departamento, faculdade ou instituto de uma instituição
CREATE TABLE departamento (
  id_departamento  INT AUTO_INCREMENT,
  id_instituicao   INT NOT NULL,
  nm_departamento  VARCHAR(100) NOT NULL,
  CONSTRAINT pk_departamento PRIMARY KEY (id_departamento)
);

-- Dados pessoais comuns a alunos e professores
CREATE TABLE pessoa (
  id_pessoa      INT AUTO_INCREMENT,
  nm_pessoa      VARCHAR(100) NOT NULL,
  cpf            CHAR(11) NOT NULL,
  dt_nascimento  DATE NOT NULL,
  CONSTRAINT pk_pessoa PRIMARY KEY (id_pessoa),
  CONSTRAINT uq_pessoa_cpf UNIQUE (cpf)
);

-- Aluno: identificado pelo RA (Registro Acadêmico)
CREATE TABLE aluno (
  ra           VARCHAR(15) NOT NULL,
  id_pessoa    INT NOT NULL,
  dt_ingresso  DATE NOT NULL DEFAULT (CURRENT_DATE),
  situacao     VARCHAR(15) NOT NULL DEFAULT 'ativo',
  CONSTRAINT pk_aluno PRIMARY KEY (ra),
  CONSTRAINT uq_aluno_pessoa UNIQUE (id_pessoa)
);

-- Professor, vinculado a um departamento
CREATE TABLE professor (
  id_professor     INT AUTO_INCREMENT,
  id_pessoa        INT NOT NULL,
  id_departamento  INT NOT NULL,
  titulacao        VARCHAR(20) NOT NULL,
  CONSTRAINT pk_professor PRIMARY KEY (id_professor),
  CONSTRAINT uq_professor_pessoa UNIQUE (id_pessoa)
);

-- Programa de pós-graduação (agrupa mestrado e doutorado)
CREATE TABLE programa_pos (
  id_programa      INT AUTO_INCREMENT,
  id_departamento  INT NOT NULL,
  nm_programa      VARCHAR(100) NOT NULL,
  CONSTRAINT pk_programa_pos PRIMARY KEY (id_programa)
);

-- Curso de graduação ou pós-graduação (diferenciado pela coluna nivel)
CREATE TABLE curso (
  id_curso         INT AUTO_INCREMENT,
  id_departamento  INT NOT NULL,
  id_programa      INT NULL,
  nm_curso         VARCHAR(100) NOT NULL,
  nivel            VARCHAR(20) NOT NULL,
  carga_horaria    INT NOT NULL,
  CONSTRAINT pk_curso PRIMARY KEY (id_curso)
);

-- Disciplina de um curso
CREATE TABLE disciplina (
  id_disciplina  INT AUTO_INCREMENT,
  id_curso       INT NOT NULL,
  nm_disciplina  VARCHAR(100) NOT NULL,
  carga_horaria  INT NOT NULL,
  CONSTRAINT pk_disciplina PRIMARY KEY (id_disciplina)
);

-- Turma: oferta de uma disciplina em um semestre, com um professor
CREATE TABLE turma (
  id_turma       INT AUTO_INCREMENT,
  id_disciplina  INT NOT NULL,
  id_professor   INT NOT NULL,
  semestre       CHAR(6) NOT NULL,
  CONSTRAINT pk_turma PRIMARY KEY (id_turma)
);

-- Inscrição do aluno em uma turma (relação N:N), com nota e frequência
CREATE TABLE aluno_turma (
  ra          VARCHAR(15) NOT NULL,
  id_turma    INT NOT NULL,
  nota_final  DECIMAL(4,2) NULL,
  frequencia  DECIMAL(5,2) NOT NULL DEFAULT 0,
  CONSTRAINT pk_aluno_turma PRIMARY KEY (ra, id_turma)
);

-- Orientação de um aluno de pós por um professor
CREATE TABLE orientacao (
  id_orientacao  INT AUTO_INCREMENT,
  ra             VARCHAR(15) NOT NULL,
  id_professor   INT NOT NULL,
  dt_inicio      DATE NOT NULL DEFAULT (CURRENT_DATE),
  CONSTRAINT pk_orientacao PRIMARY KEY (id_orientacao)
);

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

-- Criação de indíces para aceleração de busca e filtros

CREATE INDEX idx_pessoa_nome    ON pessoa (nm_pessoa);
CREATE INDEX idx_aluno_situacao ON aluno (situacao);
CREATE INDEX idx_curso_nivel    ON curso (nivel);
CREATE INDEX idx_turma_semestre ON turma (semestre);