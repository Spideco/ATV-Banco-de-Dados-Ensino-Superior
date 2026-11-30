# Banco de Dados `ensino_superior`

Modelagem de um banco de dados para gestão de ensino superior (instituições, departamentos,
cursos de graduação e pós-graduação, disciplinas, turmas, alunos, professores e orientações).

SGBD alvo: **MySQL 8.0.16+** (usa `CHECK` e `DEFAULT (CURRENT_DATE)`). Testado no MySQL 8.4.

## Documentação

**Modelagem e regras**
- `MODELO CONCEITUAL.png` e `MODELO LÓGICO.png`: modelos conceitual e lógico
- `DICIONÁRIO DE DADOS.xlsx`: dicionário de dados
- [Regras de negócio](docs/regras-de-negocio.md): validações aplicadas no banco e na aplicação
- [Objetos programáveis](docs/objetos-programaveis.md): functions, views, procedures e triggers, com parâmetros e objetivo

**Infraestrutura e operações (documentação do DBA)**
1. [Diagrama de arquitetura](docs/dba/01-arquitetura.md): servidores, cluster, instâncias e topologia de rede
2. [Backup e restore](docs/dba/02-backup-restore.md): frequência, retenção e passo a passo de recuperação de desastres
3. [Planejamento de capacidade](docs/dba/03-capacity-planning.md): disco, memória, CPU e concorrência
4. [Segurança e acessos](docs/dba/04-seguranca-acessos.md): matriz de permissões por role, senhas e LGPD/GDPR
5. [SLA](docs/dba/05-sla.md): criticidade, disponibilidade, tempos de resposta e janelas de manutenção

## Estrutura do repositório

```
├── MODELO CONCEITUAL.png
├── MODELO LÓGICO.png
├── MODELO FÍSICO.sql            # script físico completo (somente estrutura) em um único arquivo
├── DICIONÁRIO DE DADOS.xlsx
├── docs/
│   ├── regras-de-negocio.md
│   ├── objetos-programaveis.md
│   └── dba/                     # infraestrutura e operações (5 documentos)
├── ops/
│   └── backup/
│       └── Backup-EnsinoSuperior.ps1   # backup lógico + teste de restore + retenção
└── sql/
    ├── install.sql              # cria tudo do zero: schema + objetos
    ├── objects.sql              # cria/recria só os objetos programáveis
    ├── schema/
    │   ├── 01_database.sql      # CREATE DATABASE
    │   ├── 02_tables.sql        # CREATE TABLE (11 tabelas)
    │   ├── 03_constraints.sql   # FOREIGN KEY e CHECK
    │   └── 04_indexes.sql       # CREATE INDEX
    ├── functions/               # fn_*.sql
    ├── views/                   # vw_*.sql
    ├── procedures/              # sp_*.sql
    ├── triggers/                # trg_<tabela>.sql
    ├── security/
    │   └── roles.sql            # perfis de acesso (roles) e permissões
    ├── migrations/              # alterações para bancos já criados (NNN_descricao.sql)
    └── tests/
        └── test_objetos.sql     # testes automatizados das regras e objetos
```

## Como usar

Todos os comandos são executados na pasta raiz do repositório (os `SOURCE` usam caminhos relativos).
O parâmetro `--default-character-set=utf8mb4` garante a acentuação correta nas mensagens.

Criar o banco do zero:

```bash
mysql -u root -p --default-character-set=utf8mb4 -e "source sql/install.sql"
```

Recriar só as functions, views, procedures e triggers (depois de alterar algum deles):

```bash
mysql -u root -p --default-character-set=utf8mb4 -e "source sql/objects.sql"
```

Rodar os testes (os dados de teste são apagados no final):

```bash
mysql -u root -p --default-character-set=utf8mb4 -e "source sql/tests/test_objetos.sql"
```

Criar/atualizar os perfis de acesso (roles):

```bash
mysql -u root -p --default-character-set=utf8mb4 -e "source sql/security/roles.sql"
```

Fazer backup com teste de restore (PowerShell; a senha é pedida de forma oculta):

```powershell
.\ops\backup\Backup-EnsinoSuperior.ps1 -TestarRestore
```

## Convenções de versionamento

- Toda alteração de estrutura é feita nos arquivos `.sql` e registrada em um commit com mensagem descritiva.
- Os arquivos de `schema/` são numerados na ordem em que precisam ser executados e descrevem o banco **atual**.
- Mudanças de estrutura em um banco que já existe ganham também um arquivo em `migrations/`
  (numerado e executado uma única vez). Instalações novas não precisam das migrations.
- Cada function, view, procedure ou trigger fica em seu próprio arquivo, que remove o objeto
  antes de criá-lo (`DROP ... IF EXISTS` / `CREATE OR REPLACE`). Por isso, `objects.sql` pode
  ser executado quantas vezes for preciso.
