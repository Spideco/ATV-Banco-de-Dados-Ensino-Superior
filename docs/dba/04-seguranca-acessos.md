# 4. Política de Segurança e Acessos

## 4.1 Princípios

- **Menor privilégio:** cada perfil recebe só o necessário para a sua função.
- **Acesso por perfil (role), nunca direto ao usuário:** as permissões ficam nas roles, e os usuários só recebem roles.
  Para mudar o que um perfil pode fazer, basta alterar a role em `sql/security/roles.sql`. O arquivo é versionado no Git.
- **Uma pessoa, um usuário:** não existem contas compartilhadas. O `root` é reservado para emergências.
- **Rotinas como porta de entrada:** professores e secretaria alteram dados sensíveis (notas, cadastro de aluno)
  pelas procedures, que validam as regras de negócio. As procedures e views rodam com os direitos do criador
  (`SQL SECURITY DEFINER`). Por isso, esses perfis não precisam de acesso às tabelas.
- **Defesa em profundidade:** rede segmentada, TLS, criptografia em repouso, auditoria e backups criptografados.

## 4.2 Perfis (roles)

Implementados em [`sql/security/roles.sql`](../../sql/security/roles.sql).

| Role | Quem usa | Objetivo |
|---|---|---|
| `role_dba` | DBAs nomeados | Administração completa do servidor |
| `role_backup` | Conta técnica do `bkp01` | Backup físico e lógico (somente leitura) |
| `role_app` | Conta de serviço do sistema acadêmico | Operação do sistema (sem excluir dados nem alterar estrutura) |
| `role_secretaria` | Secretaria acadêmica | Cadastros, situação do aluno e matrículas |
| `role_professor` | Professores (via ferramenta interna) | Consultar turmas e lançar notas |
| `role_analista` | Equipe de BI / gestão | Relatórios agregados, sem dados pessoais de alunos |
| `role_auditoria` | Auditoria interna / Encarregado de Dados (DPO) | Leitura completa para auditoria e atendimento ao titular |

Alunos **não** acessam o banco diretamente. Eles usam o portal, que se conecta com a conta de serviço (`role_app`)
e filtra os dados pelo aluno autenticado.

## 4.3 Matriz de permissões

Legenda: **S** = SELECT · **I** = INSERT · **U** = UPDATE · **D** = DELETE · **X** = EXECUTE · **—** = sem acesso ·
**U(col)** = UPDATE só nas colunas indicadas.

### Tabelas

| Objeto | dba | backup | app | secretaria | professor | analista | auditoria |
|---|---|---|---|---|---|---|---|
| instituicao, departamento, programa_pos | tudo | S | S I U | S I U | — | — | S |
| curso, disciplina, turma | tudo | S | S I U | S I U | — | — | S |
| professor, orientacao | tudo | S | S I U | S I U | — | — | S |
| pessoa | tudo | S | S I U | S, U(nome, cpf, nascimento) | — | — | S |
| aluno | tudo | S | S I U | S, U(situacao) | — | — | S |
| aluno_turma (notas) | tudo | S | S I U | S | — | — | S |

### Views

| View | dba | backup | app | secretaria | professor | analista | auditoria |
|---|---|---|---|---|---|---|---|
| vw_alunos (contém CPF) | S | S | S | S | — | — | S |
| vw_professores | S | S | S | S | — | S | S |
| vw_boletim | S | S | S | S | S | — | S |
| vw_turmas_resumo | S | S | S | S | S | S | S |
| vw_orientacoes | S | S | S | S | S | — | S |

### Procedures e functions

| Rotina | dba | backup | app | secretaria | professor | analista | auditoria |
|---|---|---|---|---|---|---|---|
| sp_cadastrar_aluno | X | — | X | X | — | — | — |
| sp_matricular_aluno | X | — | X | X | — | — | — |
| sp_lancar_nota | X | — | X | — | X | — | — |
| sp_historico_aluno | X | — | X | X | X | — | — |
| fn_valida_cpf, fn_situacao_disciplina, fn_idade | X | — | X | — | — | — | — |

### Administração

| Permissão | dba | backup | demais |
|---|---|---|---|
| DDL (`CREATE`, `ALTER`, `DROP`) | sim | — | — |
| `DELETE` | sim | — | — |
| Criar usuários e conceder permissões | sim (`WITH GRANT OPTION`) | — | — |
| `RELOAD`, `PROCESS`, `REPLICATION CLIENT`, `BACKUP_ADMIN` | sim | sim | — |

**Observações:**
- Nenhum perfil de negócio pode excluir registros (`DELETE`). Isso protege o histórico acadêmico,
  junto com as FKs `ON DELETE RESTRICT`. Exclusões passam por chamado ao DBA.
- O MySQL não tem segurança por linha. A regra "o professor só vê as próprias turmas" é aplicada pela
  ferramenta que o professor usa. O banco garante que o professor só chegue aos dados pelas views e procedures.

### Modelo de criação de usuário

As senhas nunca vão para o repositório. Elas são geradas e guardadas no cofre de senhas.

```sql
-- usuário de pessoa (ex.: secretaria) — política de senha da seção 4.4
CREATE USER 'maria.souza'@'10.20.40.%'
  IDENTIFIED BY '<senha gerada no cofre>'
  REQUIRE SSL
  PASSWORD EXPIRE INTERVAL 90 DAY
  PASSWORD HISTORY 5
  PASSWORD REUSE INTERVAL 365 DAY
  PASSWORD REQUIRE CURRENT
  FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;
GRANT 'role_secretaria' TO 'maria.souza'@'10.20.40.%';
SET DEFAULT ROLE 'role_secretaria' TO 'maria.souza'@'10.20.40.%';

-- conta de serviço da aplicação (só a partir dos servidores de aplicação)
CREATE USER 'app_academico'@'10.20.20.%'
  IDENTIFIED BY '<senha gerada no cofre>'
  REQUIRE SSL
  PASSWORD EXPIRE INTERVAL 180 DAY
  FAILED_LOGIN_ATTEMPTS 10 PASSWORD_LOCK_TIME 1;
GRANT 'role_app' TO 'app_academico'@'10.20.20.%';
SET DEFAULT ROLE 'role_app' TO 'app_academico'@'10.20.20.%';
```

## 4.4 Senhas e rotatividade

| Tipo de conta | Expiração | Regras |
|---|---|---|
| Pessoas (DBA, secretaria, professor, analista, auditoria) | **90 dias** | Mínimo 12 caracteres com maiúscula, minúscula, número e símbolo; não reutilizar as últimas 5 nem senhas usadas no último ano; bloqueio por 1 dia após 5 tentativas erradas; MFA na VPN/bastion |
| Contas de serviço (`app_academico`, backup) | **180 dias**, rotação automática pelo cofre | Senha aleatória de 32 caracteres; nunca usada por pessoas; login só a partir dos IPs dos servidores da função |
| `root` | Troca a cada uso emergencial e a cada 180 dias | Só login local; senha dividida (*break-glass*) no cofre, com abertura registrada |

**Força da senha** no servidor, pelo componente `validate_password`:

```sql
INSTALL COMPONENT 'file://component_validate_password';
SET PERSIST validate_password.policy = 'STRONG';
SET PERSIST validate_password.length = 12;
```

**Rotação sem indisponibilidade:** a conta de serviço usa a senha dupla do MySQL 8. A senha nova e a antiga
funcionam ao mesmo tempo enquanto as aplicações são atualizadas.

```sql
ALTER USER 'app_academico'@'10.20.20.%' IDENTIFIED BY '<nova>' RETAIN CURRENT PASSWORD;
-- atualiza a senha nos servidores de aplicação, confirma que conectam, e então:
ALTER USER 'app_academico'@'10.20.20.%' DISCARD OLD PASSWORD;
```

**Revisão de acessos:** a cada semestre, o DBA e os gestores revisam a lista de usuários e roles.
Usuários de pessoas desligadas são bloqueados no mesmo dia (`ALTER USER ... ACCOUNT LOCK`) e removidos após 30 dias.

## 4.5 Proteção dos dados

| Camada | Controle |
|---|---|
| Rede | VLAN exclusiva do banco, firewall com liberação mínima ([01-arquitetura.md](01-arquitetura.md)), sem IP público |
| Transporte | TLS 1.2+ obrigatório (`require_secure_transport = ON`), inclusive na replicação |
| Repouso | Criptografia de tablespaces do InnoDB (`ALTER TABLE ... ENCRYPTION='Y'` + componente de keyring); discos criptografados |
| Backups | AES-256, chave no cofre, cópia externa imutável ([02-backup-restore.md](02-backup-restore.md)) |
| Auditoria | Registro de logins e alterações de dados pessoais. Na edição Community, usar o plugin de auditoria do Percona Server ou uma tabela de auditoria alimentada por triggers; na edição Enterprise, o MySQL Enterprise Audit |
| Ambientes | Homologação e desenvolvimento **não** usam dados reais: usam dados fictícios (como os de `sql/tests`) ou dados anonimizados |

## 4.6 Conformidade com a LGPD (Lei 13.709/2018) e GDPR

### Inventário de dados pessoais

| Dado | Tabela.coluna | Categoria | Finalidade | Base legal (LGPD art. 7º) |
|---|---|---|---|---|
| Nome | pessoa.nm_pessoa | Pessoal | Identificação acadêmica | Execução de contrato (V) e obrigação legal (II) |
| CPF | pessoa.cpf | Pessoal (identificador) | Identificação única, documentos oficiais | Obrigação legal/regulatória (II) |
| Data de nascimento | pessoa.dt_nascimento | Pessoal | Identificação, documentos oficiais | Obrigação legal/regulatória (II) |
| RA, ingresso, situação | aluno.* | Pessoal | Vida acadêmica | Execução de contrato (V) |
| Notas e frequência | aluno_turma.* | Pessoal | Avaliação e histórico escolar | Execução de contrato (V) e obrigação legal (II) |
| Titulação, departamento | professor.* | Pessoal | Gestão do corpo docente | Execução de contrato (V) |
| Orientações | orientacao.* | Pessoal | Gestão da pós-graduação | Execução de contrato (V) |

O modelo **não guarda dados pessoais sensíveis** (art. 5º, II: saúde, origem racial, religião, biometria etc.).
Se algum for incluído no futuro (por exemplo, para atendimento a alunos com deficiência), ele precisará de base legal
própria (art. 11), acesso ainda mais restrito e criptografia por coluna.

### Princípios aplicados (art. 6º)

- **Necessidade / minimização:** só são guardados os dados indispensáveis. O perfil de BI (`role_analista`) só vê
  dados agregados, e o professor não vê CPF.
- **Segurança e prevenção (art. 46):** controles das seções 4.2 a 4.5.
- **Qualidade dos dados:** CPF validado pelo trigger `trg_pessoa`; data de nascimento não pode ser futura.
- **Transparência e responsabilização:** esta documentação, a matriz de permissões versionada no Git e os registros de auditoria.

### Direitos do titular (art. 18)

| Direito | Como é atendido |
|---|---|
| Confirmação e acesso | Consulta de `vw_alunos`, `vw_boletim` e `vw_orientacoes` pela `role_auditoria` (Encarregado) |
| Correção | `UPDATE` de nome, CPF e nascimento pela secretaria (`role_secretaria`), com validação do trigger |
| Eliminação | Limitada: o histórico acadêmico tem guarda obrigatória pelas normas do MEC, o que permite a conservação (art. 16, I). Dados sem obrigação de guarda podem ser anonimizados |
| Portabilidade / informação | Exportação do histórico gerado por `sp_historico_aluno` (secretaria) |

Os pedidos chegam pelo canal do **Encarregado de Dados (DPO)** (art. 41). O prazo de resposta é de até 15 dias.

### Incidentes de segurança (art. 48)

1. Conter o incidente e preservar evidências (logs, binlogs, auditoria).
2. Avaliar o risco aos titulares com o Encarregado.
3. Se houver risco ou dano relevante, comunicar a **ANPD** e os **titulares afetados**. A Resolução CD/ANPD nº 15/2024
   prevê comunicação em até **3 dias úteis** do conhecimento do incidente.
4. Registrar o incidente, mesmo sem comunicação, e revisar os controles.

### GDPR (Regulamento UE 2016/679)

A GDPR se aplica quando a instituição trata dados de pessoas que estão na União Europeia em ofertas dirigidas a
elas (art. 3º), por exemplo, intercâmbio ou cursos a distância para alunos europeus. Os controles deste documento
atendem aos pontos equivalentes: base legal (art. 6º), direitos do titular (arts. 15 a 20), segurança (art. 32) e
notificação à autoridade em até **72 horas** (art. 33). Transferências internacionais exigem cláusulas contratuais padrão.
