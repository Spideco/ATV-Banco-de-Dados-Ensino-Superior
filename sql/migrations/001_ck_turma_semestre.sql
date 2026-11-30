-- Migration 001 - Formato do semestre da turma (AAAA/S)
-- Aplica em um banco já criado a regra que o dicionário de dados descreve
-- e que passou a fazer parte de sql/schema/03_constraints.sql.
-- Instalações novas (sql/install.sql) já recebem a regra e NÃO precisam deste arquivo.

USE ensino_superior;

ALTER TABLE turma
  ADD CONSTRAINT ck_turma_semestre
  CHECK (semestre REGEXP '^[0-9]{4}/[12]$');
