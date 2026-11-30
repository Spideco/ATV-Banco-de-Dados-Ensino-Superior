-- 04 - Índices

USE ensino_superior;

-- Criação de indíces para aceleração de busca e filtros

CREATE INDEX idx_pessoa_nome    ON pessoa (nm_pessoa);
CREATE INDEX idx_aluno_situacao ON aluno (situacao);
CREATE INDEX idx_curso_nivel    ON curso (nivel);
CREATE INDEX idx_turma_semestre ON turma (semestre);