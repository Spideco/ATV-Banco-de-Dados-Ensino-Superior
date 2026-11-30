-- 02 - Criação das tabelas

USE ensino_superior;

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
