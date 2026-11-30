# 2. Estratégia de Backup e Restore

## 2.1 Objetivos de recuperação

| Indicador | Meta | Como é atingida |
|---|---|---|
| **RPO** (perda máxima de dados) — falha de servidor | **0** | Group Replication: transação só confirma com a maioria dos nós |
| **RPO** — perda do datacenter / erro lógico | **≤ 5 minutos** | Binlogs copiados continuamente para o `bkp01` + réplica DR |
| **RTO** (tempo para voltar) — falha de 1 nó | **≤ 1 minuto** | Failover automático do cluster |
| **RTO** — erro lógico (dados apagados/alterados) | **≤ 4 horas** | Restore point-in-time em servidor separado |
| **RTO** — perda do datacenter principal | **≤ 2 horas** | Promoção da réplica `db-dr01` |
| **RTO** — perda total (ex.: ransomware) | **≤ 8 horas** | Restore da cópia externa imutável |

## 2.2 Tipos de backup e frequência

Ferramentas: **Percona XtraBackup 8.4** (backup físico, a quente, sem bloquear o banco),
**mysqlbinlog** (cópia contínua do log binário) e **mysqldump** (backup lógico, portátil).

| Tipo | Ferramenta | Frequência | Horário | Origem |
|---|---|---|---|---|
| **Completo (full)** físico | XtraBackup | Semanal | Domingo 01:00 | db02 |
| **Diferencial** físico | XtraBackup `--incremental-basedir=<último full>` | Diária | Seg a sáb 01:00 | db02 |
| **Incremental contínuo** (binlog) | `mysqlbinlog --read-from-remote-server --raw --stop-never` | Contínuo | 24 h | db02 |
| **Lógico completo** | mysqldump `--single-transaction --routines --triggers --events` | Diária | 23:30 | db02 |
| **Estrutura** (schema) | Scripts em `sql/` | A cada alteração | — | Git/GitHub |

**Por que diferencial e não incremental encadeado:** no XtraBackup, o diferencial é um incremental
calculado sempre a partir do último **full**. Assim, o restore precisa de no máximo 2 peças
(full + último diferencial) mais os binlogs, o que é mais rápido e tem menos risco do que
aplicar uma cadeia de vários incrementais.

**Papel de cada backup:**
- **Full + diferencial:** base rápida de restore (cópia física dos arquivos do InnoDB).
- **Binlogs:** cobrem o intervalo entre o último backup e o momento da falha (*point-in-time recovery*).
- **Lógico (mysqldump):** permite restaurar uma única tabela, migrar para outra versão e conferir
  a integridade do dump de forma independente do backup físico.

### Agendamento (cron do `bkp01`)

```cron
# full semanal (domingo)
0 1 * * 0    /opt/backup/xtrabackup_full.sh
# diferencial (segunda a sábado)
0 1 * * 1-6  /opt/backup/xtrabackup_diferencial.sh
# lógico diário
30 23 * * *  /opt/backup/mysqldump_diario.sh
# restore de teste automático (1º domingo do mês)
0 6 1-7 * 0  /opt/backup/teste_restore.sh
# a cópia contínua de binlogs roda como serviço do systemd (mysqlbinlog --stop-never)
```

Comandos principais dos scripts:

```bash
# Full (semanal)
xtrabackup --backup --login-path=backup \
  --target-dir=/backup/full/$(date +%F) \
  --compress --encrypt=AES256 --encrypt-key-file=/etc/backup/chave.key

# Diferencial (diário) — sempre contra o último full
xtrabackup --backup --login-path=backup \
  --target-dir=/backup/dif/$(date +%F) \
  --incremental-basedir=/backup/full/<data-do-último-full> \
  --compress --encrypt=AES256 --encrypt-key-file=/etc/backup/chave.key

# Cópia contínua dos binlogs (serviço)
mysqlbinlog --login-path=backup --read-from-remote-server --host=db02 \
  --raw --stop-never --result-file=/backup/binlog/ binlog.000001
```

## 2.3 Retenção

Regra **3-2-1**: 3 cópias dos dados, em 2 tipos de mídia diferentes, sendo 1 fora do datacenter.

| Item | Local | Retenção |
|---|---|---|
| Diferenciais diários | bkp01 | 14 dias |
| Full semanais | bkp01 | 5 semanas |
| Full do 1º domingo do mês | bkp01 + object storage | 12 meses |
| Full do 1º domingo do ano | object storage (camada fria) | 5 anos |
| Binlogs | db (7 dias) + bkp01 (14 dias) | 14 dias (cobre o diferencial mais antigo) |
| Dump lógico diário | bkp01 + object storage | 30 dias |

Regras de proteção dos backups:
- **Criptografados** com AES-256. A chave fica no cofre de senhas, separada dos backups.
  Eles contêm dados pessoais (LGPD, ver [04-seguranca-acessos.md](04-seguranca-acessos.md)).
- **Cópia externa imutável** (*object lock*/WORM) durante o período de retenção. Nem um
  administrador comprometido consegue apagar ou cifrar essas cópias (proteção contra ransomware).
- **Verificação**: cada backup grava um hash SHA-256. Todo mês um backup é restaurado de verdade.
- Após o prazo de retenção, os backups são eliminados de forma automática e registrada.
  Os **registros acadêmicos** continuam no banco de produção: a guarda permanente do acervo acadêmico
  exigida pelo MEC é atendida pelo banco, e não pela retenção dos backups.

## 2.4 Testes de restore

| Teste | Frequência | Critério de sucesso |
|---|---|---|
| Restore automático do último full + diferencial em servidor de homologação | Mensal | Banco sobe; contagem de linhas e objetos igual à produção; `sql/tests/test_objetos.sql` 100% OK |
| Restore point-in-time de um horário sorteado | Trimestral | Dados no horário pedido, dentro do RTO de 4 h |
| Simulação de desastre (promoção do `db-dr01`) | Semestral, na janela de manutenção | Aplicação operando no site de DR dentro de 2 h |

Todo teste é registrado com data, duração, responsável e resultado. Teste que falhar abre um chamado P2.

## 2.5 Disaster Recovery — passo a passo

### Cenário A — falha de um nó do cluster

O failover é **automático** (RTO ≤ 1 minuto, sem perda de dados).

1. O monitoramento alerta que o nó saiu do grupo. O Router já redirecionou as conexões.
2. Confirme o estado no MySQL Shell:
   ```js
   var c = dba.getCluster('cluster_academico'); c.status()
   ```
3. Corrija a causa (reinício do serviço, disco, rede).
4. Reintegre o nó. Se ele ficou muito defasado, o cluster copia os dados automaticamente (*clone*):
   ```js
   c.rejoinInstance('db03:3306')     // ou: c.addInstance('db03:3306', {recoveryMethod: 'clone'})
   ```
5. Confirme `c.status()` com os 3 nós `ONLINE` e registre o incidente.

### Cenário B — erro lógico (DELETE/UPDATE indevido, script errado)

O erro já foi replicado para todos os nós, então é preciso voltar no tempo.

1. **Isole o problema:** suspenda a funcionalidade da aplicação que causou o erro e anote o horário aproximado.
2. **Encontre a transação exata** nos binlogs:
   ```bash
   mysqlbinlog --base64-output=DECODE-ROWS -vv --start-datetime="2026-11-30 14:00:00" \
     /backup/binlog/binlog.000245 | less
   # anote a posição (end_log_pos) imediatamente ANTERIOR ao comando indevido
   ```
3. **Restaure em um servidor separado** (nunca por cima da produção), com full + último diferencial:
   ```bash
   xtrabackup --decompress --decrypt=AES256 --encrypt-key-file=/etc/backup/chave.key --target-dir=<full>
   xtrabackup --decompress --decrypt=AES256 --encrypt-key-file=/etc/backup/chave.key --target-dir=<dif>
   xtrabackup --prepare --apply-log-only --target-dir=<full>
   xtrabackup --prepare --target-dir=<full> --incremental-dir=<dif>
   xtrabackup --copy-back --target-dir=<full> --datadir=/var/lib/mysql
   chown -R mysql:mysql /var/lib/mysql && systemctl start mysqld
   ```
4. **Aplique os binlogs até o ponto anterior ao erro.** A posição de início está em `xtrabackup_binlog_info`, dentro do backup:
   ```bash
   mysqlbinlog --start-position=<posição do backup> --stop-position=<posição anotada> \
     /backup/binlog/binlog.000244 /backup/binlog/binlog.000245 | mysql --login-path=restore
   ```
5. **Extraia só os dados afetados** do servidor restaurado e reaplique em produção
   (ex.: `mysqldump --where` ou `INSERT ... SELECT`), em transação e validado com o responsável pelo dado.
6. Rode `sql/tests/test_objetos.sql` em homologação, libere a funcionalidade e registre o incidente.

### Cenário C — perda do datacenter principal

1. **Declare o desastre:** o gestor de TI confirma que o site principal não volta dentro do RTO.
2. **Verifique o atraso da réplica** no `db-dr01`:
   ```sql
   SHOW REPLICA STATUS\G   -- Seconds_Behind_Source e Retrieved/Executed_Gtid_Set
   ```
3. **Aplique os binlogs que faltarem**, se a cópia do `bkp01` (ou da nuvem) estiver mais adiantada que a réplica.
4. **Promova a réplica:**
   ```sql
   STOP REPLICA;
   RESET REPLICA ALL;
   SET PERSIST super_read_only = OFF;
   SET PERSIST read_only = OFF;
   ```
5. **Redirecione a aplicação:** aponte o DNS `db.academico.interno` (ou a configuração dos Routers) para `db-dr01`.
6. **Valide:** login no sistema, consulta de boletim, uma matrícula de teste e `sql/tests/test_objetos.sql`.
7. **Comunique** os usuários (ver [05-sla.md](05-sla.md)).
8. **Volta ao normal:** reconstrua o cluster no site principal a partir do `db-dr01` (*clone*). Depois, programe
   a volta para o site principal em uma janela de manutenção e recrie a réplica de DR.

### Cenário D — perda total ou ransomware

1. Isole a rede afetada e preserve as evidências (equipe de segurança).
2. Prepare servidores novos e limpos, a partir de imagens confiáveis.
3. Baixe da **cópia imutável** o último full mensal, os diferenciais e os binlogs disponíveis. Confira os hashes SHA-256.
4. Restaure como no cenário B, passos 3 e 4, até o último ponto disponível.
5. Recrie o cluster (`dba.createCluster`, `addInstance`), troque **todas** as senhas e chaves e rode os testes.
6. Avalie a comunicação de incidente à ANPD e aos titulares (ver [04-seguranca-acessos.md](04-seguranca-acessos.md)).

## 2.6 Ambiente de desenvolvimento (atual)

No ambiente local, o backup é feito pelo script
[`ops/backup/Backup-EnsinoSuperior.ps1`](../../ops/backup/Backup-EnsinoSuperior.ps1), que:

1. gera um dump lógico completo com `mysqldump` (tabelas, views, procedures, functions, triggers e posição do binlog);
2. confere se o dump terminou (`-- Dump completed`) e grava o hash SHA-256;
3. com `-TestarRestore`, restaura o dump em um banco temporário, compara objetos e linhas com o original,
   testa uma função restaurada e apaga o banco temporário;
4. compacta em `.zip` e apaga os backups mais antigos que `-RetencaoDias` (padrão: 14).

```powershell
# backup com teste de restore (pede a senha de forma oculta)
.\ops\backup\Backup-EnsinoSuperior.ps1 -TestarRestore
```

Os backups ficam em `%USERPROFILE%\Backups\ensino_superior`, **fora do repositório**, porque contêm dados pessoais.

Restore manual de um backup local:

```powershell
Expand-Archive "$env:USERPROFILE\Backups\ensino_superior\ensino_superior_AAAAMMDD_HHMMSS.sql.zip" -DestinationPath $env:TEMP\restore
& 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe' -u root -p --default-character-set=utf8mb4 -e "CREATE DATABASE IF NOT EXISTS ensino_superior CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; USE ensino_superior; source C:/Users/<usuario>/AppData/Local/Temp/restore/ensino_superior_AAAAMMDD_HHMMSS.sql"
```

Para agendar o backup no Agendador de Tarefas do Windows sem digitar senha, crie um usuário de backup
com a `role_backup` e salve o login com `mysql_config_editor`. Depois, execute o script com `-LoginPath`:

```powershell
& 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql_config_editor.exe' set --login-path=backup --host=localhost --user=bkp_ensino --password
.\ops\backup\Backup-EnsinoSuperior.ps1 -LoginPath backup
```
