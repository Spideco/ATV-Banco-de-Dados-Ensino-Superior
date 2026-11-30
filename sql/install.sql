-- Script mestre: recria toda a estrutura do banco "ensino_superior".
-- Execute pelo cliente mysql a partir da pasta raiz do repositório:
--   mysql -u root -p < sql/install.sql
-- Os caminhos do SOURCE são relativos à pasta de onde o cliente foi aberto.

SOURCE sql/schema/01_database.sql;
SOURCE sql/schema/02_tables.sql;
SOURCE sql/schema/03_constraints.sql;
SOURCE sql/schema/04_indexes.sql;

-- Views (adicionar aqui quando existirem, ex.: SOURCE sql/views/vw_exemplo.sql;)

-- Procedures (adicionar aqui quando existirem, ex.: SOURCE sql/procedures/sp_exemplo.sql;)
