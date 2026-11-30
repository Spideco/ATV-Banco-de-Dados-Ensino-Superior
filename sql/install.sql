-- Script mestre: cria do zero toda a estrutura do banco "ensino_superior".
-- Execute pelo cliente mysql a partir da pasta raiz do repositório:
--   mysql -u root -p -e "source sql/install.sql"
-- Os caminhos do SOURCE são relativos à pasta de onde o cliente foi aberto.

-- Estrutura (tabelas, constraints e índices)
SOURCE sql/schema/01_database.sql;
SOURCE sql/schema/02_tables.sql;
SOURCE sql/schema/03_constraints.sql;
SOURCE sql/schema/04_indexes.sql;

-- Objetos programáveis (functions, views, procedures e triggers)
SOURCE sql/objects.sql;
