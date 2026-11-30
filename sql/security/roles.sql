-- Perfis de acesso (roles) do banco ensino_superior
-- Implementa a matriz de permissões de docs/dba/04-seguranca-acessos.md.
--
-- Pode ser executado quantas vezes for preciso: cada role é criada se não existir,
-- tem as permissões zeradas e recebe de novo exatamente o que está aqui.
-- Os usuários NÃO são criados por este script (as senhas ficam no cofre de senhas);
-- veja o modelo de criação de usuário na documentação.
--
-- Execute a partir da pasta raiz do repositório:
--   mysql -u root -p -e "source sql/security/roles.sql"

SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE ROLE IF NOT EXISTS
  'role_dba', 'role_backup', 'role_app', 'role_secretaria',
  'role_professor', 'role_analista', 'role_auditoria';

-- zera as permissões para o script refletir sempre o estado desejado
REVOKE ALL PRIVILEGES, GRANT OPTION FROM
  'role_dba', 'role_backup', 'role_app', 'role_secretaria',
  'role_professor', 'role_analista', 'role_auditoria';

-- ---------------------------------------------------------------------------
-- role_dba: administração completa (somente DBAs nomeados; o root fica de reserva)
-- ---------------------------------------------------------------------------
GRANT ALL PRIVILEGES ON *.* TO 'role_dba' WITH GRANT OPTION;

-- ---------------------------------------------------------------------------
-- role_backup: conta técnica de backup (mysqldump / XtraBackup), somente leitura
-- ---------------------------------------------------------------------------
GRANT SELECT, SHOW VIEW, TRIGGER, EVENT, LOCK TABLES,
      RELOAD, PROCESS, REPLICATION CLIENT
   ON *.* TO 'role_backup';
GRANT BACKUP_ADMIN, SHOW_ROUTINE ON *.* TO 'role_backup';

-- ---------------------------------------------------------------------------
-- role_app: conta de serviço do sistema acadêmico
-- Lê e grava dados, executa as rotinas; não exclui registros nem altera estrutura.
-- ---------------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, EXECUTE ON ensino_superior.* TO 'role_app';

-- ---------------------------------------------------------------------------
-- role_secretaria: secretaria acadêmica
-- Cadastros acadêmicos, situação do aluno e matrículas. Não lança notas.
-- ---------------------------------------------------------------------------
GRANT SELECT ON ensino_superior.* TO 'role_secretaria';
GRANT INSERT, UPDATE ON ensino_superior.instituicao  TO 'role_secretaria';
GRANT INSERT, UPDATE ON ensino_superior.departamento TO 'role_secretaria';
GRANT INSERT, UPDATE ON ensino_superior.programa_pos TO 'role_secretaria';
GRANT INSERT, UPDATE ON ensino_superior.curso        TO 'role_secretaria';
GRANT INSERT, UPDATE ON ensino_superior.disciplina   TO 'role_secretaria';
GRANT INSERT, UPDATE ON ensino_superior.turma        TO 'role_secretaria';
GRANT INSERT, UPDATE ON ensino_superior.professor    TO 'role_secretaria';
GRANT INSERT, UPDATE ON ensino_superior.orientacao   TO 'role_secretaria';
-- correção de dados pessoais (o trigger continua validando o CPF)
GRANT UPDATE (nm_pessoa, cpf, dt_nascimento) ON ensino_superior.pessoa TO 'role_secretaria';
-- só a situação do aluno pode ser alterada diretamente (permissão por coluna)
GRANT UPDATE (situacao) ON ensino_superior.aluno TO 'role_secretaria';
GRANT EXECUTE ON PROCEDURE ensino_superior.sp_cadastrar_aluno  TO 'role_secretaria';
GRANT EXECUTE ON PROCEDURE ensino_superior.sp_matricular_aluno TO 'role_secretaria';
GRANT EXECUTE ON PROCEDURE ensino_superior.sp_historico_aluno  TO 'role_secretaria';

-- ---------------------------------------------------------------------------
-- role_professor: consulta das turmas e lançamento de notas, só pelas rotinas
-- As views e procedures rodam com os direitos do criador (SQL SECURITY DEFINER),
-- então o professor não precisa (nem recebe) acesso às tabelas.
-- Sem acesso ao CPF: vw_alunos não é liberada.
-- ---------------------------------------------------------------------------
GRANT SELECT ON ensino_superior.vw_boletim       TO 'role_professor';
GRANT SELECT ON ensino_superior.vw_turmas_resumo TO 'role_professor';
GRANT SELECT ON ensino_superior.vw_orientacoes   TO 'role_professor';
GRANT EXECUTE ON PROCEDURE ensino_superior.sp_lancar_nota     TO 'role_professor';
GRANT EXECUTE ON PROCEDURE ensino_superior.sp_historico_aluno TO 'role_professor';

-- ---------------------------------------------------------------------------
-- role_analista: relatórios gerenciais (BI), apenas dados agregados
-- (minimização de dados — LGPD art. 6º, III)
-- ---------------------------------------------------------------------------
GRANT SELECT ON ensino_superior.vw_turmas_resumo TO 'role_analista';
GRANT SELECT ON ensino_superior.vw_professores   TO 'role_analista';

-- ---------------------------------------------------------------------------
-- role_auditoria: leitura completa para auditoria e atendimento ao titular (LGPD art. 18)
-- ---------------------------------------------------------------------------
GRANT SELECT, SHOW VIEW ON ensino_superior.* TO 'role_auditoria';

-- ---------------------------------------------------------------------------
-- Conferência
-- ---------------------------------------------------------------------------
SHOW GRANTS FOR 'role_dba';
SHOW GRANTS FOR 'role_backup';
SHOW GRANTS FOR 'role_app';
SHOW GRANTS FOR 'role_secretaria';
SHOW GRANTS FOR 'role_professor';
SHOW GRANTS FOR 'role_analista';
SHOW GRANTS FOR 'role_auditoria';
