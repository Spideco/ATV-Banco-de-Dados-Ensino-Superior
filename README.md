# Banco de Dados `ensino_superior`

Modelagem de um banco de dados para gestão de ensino superior (instituições, departamentos,
cursos de graduação e pós-graduação, disciplinas, turmas, alunos, professores e orientações).

SGBD alvo: **MySQL 8.0.16+** (usa `CHECK` e `DEFAULT (CURRENT_DATE)`).

## Estrutura do repositório

```
├── MODELO CONCEITUAL.png      # modelo conceitual (DER)
├── MODELO LÓGICO.png          # modelo lógico
├── MODELO FÍSICO.sql          # script físico original, completo em um único arquivo
├── DICIONÁRIO DE DADOS.xlsx   # dicionário de dados
└── sql/
    ├── install.sql            # script mestre: executa todos os arquivos abaixo em ordem
    ├── schema/
    │   ├── 01_database.sql    # CREATE DATABASE
    │   ├── 02_tables.sql      # CREATE TABLE (10 tabelas)
    │   ├── 03_constraints.sql # FOREIGN KEY e CHECK
    │   └── 04_indexes.sql     # CREATE INDEX
    ├── views/                 # uma view por arquivo (vw_*.sql)
    └── procedures/            # uma procedure por arquivo (sp_*.sql)
```

## Como criar o banco

Na pasta raiz do repositório:

```bash
mysql -u root -p < sql/install.sql
```

## Convenções de versionamento

- Toda alteração de estrutura é feita nos arquivos `.sql` e registrada em um commit com mensagem descritiva.
- Os arquivos de `schema/` são numerados na ordem em que precisam ser executados.
- Views e procedures ficam em um arquivo cada, usando `CREATE OR REPLACE VIEW` / `DROP PROCEDURE IF EXISTS`,
  e são incluídas no `install.sql`.
