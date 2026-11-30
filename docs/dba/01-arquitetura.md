# 1. Diagrama de Arquitetura

Este documento mapeia os servidores, o cluster, as instâncias MySQL e a topologia de rede
do banco `ensino_superior`. Ele descreve dois ambientes:

- **Produção (proposta):** a arquitetura recomendada para a instituição usar o sistema acadêmico,
  dimensionada em [03-capacity-planning.md](03-capacity-planning.md).
- **Desenvolvimento (atual):** o ambiente em que o projeto foi construído e testado.

> Hostnames e endereços IP são fictícios e ilustrativos (faixas privadas RFC 1918).

## 1.1 Visão geral — produção

Padrão escolhido: **MySQL InnoDB Cluster** (MySQL Server 8.4 LTS + Group Replication + MySQL Router)
com 3 nós no datacenter principal e uma **réplica assíncrona** em um site secundário para
recuperação de desastres.

```mermaid
flowchart TB
    U["Usuários<br/>alunos, professores, secretaria"] -->|HTTPS 443| WAF

    subgraph DMZ["DMZ — 10.20.10.0/24"]
        WAF["Balanceador + WAF<br/>lb01"]
    end

    subgraph APP["VLAN Aplicação — 10.20.20.0/24"]
        APP1["app01<br/>Sistema acadêmico + MySQL Router"]
        APP2["app02<br/>Sistema acadêmico + MySQL Router"]
    end

    subgraph DB["VLAN Banco de Dados — 10.20.30.0/24"]
        direction LR
        DB1[("db01<br/>PRIMARY<br/>leitura e escrita")]
        DB2[("db02<br/>SECONDARY<br/>leitura + origem do backup")]
        DB3[("db03<br/>SECONDARY<br/>leitura")]
        DB1 <-->|Group Replication 33061| DB2
        DB2 <-->|Group Replication 33061| DB3
        DB1 <-->|Group Replication 33061| DB3
    end

    subgraph MGMT["VLAN Gerência — 10.20.40.0/24"]
        BAST["bastion01<br/>acesso dos DBAs via VPN"]
        BKP["bkp01<br/>servidor de backup"]
        MON["mon01<br/>monitoramento e alertas"]
    end

    subgraph DR["Site secundário DR — 10.50.30.0/24"]
        DBDR[("db-dr01<br/>réplica assíncrona<br/>somente leitura")]
    end

    NUVEM[("Armazenamento externo<br/>object storage imutável")]

    WAF -->|HTTP 8080| APP1
    WAF -->|HTTP 8080| APP2
    APP1 -->|"Router 6446 RW / 6447 RO"| DB
    APP2 -->|"Router 6446 RW / 6447 RO"| DB
    DB1 -.->|"replicação assíncrona<br/>via VPN site-a-site"| DBDR
    DB2 -->|"XtraBackup + binlogs"| BKP
    BKP -->|cópia diária criptografada| NUVEM
    MON -.->|"coleta de métricas 9104"| DB
    BAST -.->|"SSH 22 / MySQL 3306"| DB
```

### Como funciona

- **Escrita:** o sistema acadêmico se conecta ao **MySQL Router** instalado no próprio servidor
  de aplicação (porta local 6446). O Router sempre encaminha a conexão para o nó **PRIMARY** atual.
- **Leitura:** relatórios e consultas pesadas usam a porta 6447, que distribui entre os nós **SECONDARY**.
- **Alta disponibilidade:** o Group Replication confirma cada transação na maioria dos nós
  (2 de 3) antes do commit. Se o PRIMARY cair, os outros dois elegem um novo PRIMARY em segundos,
  e o Router redireciona as conexões automaticamente. Não há perda de transações confirmadas.
- **Recuperação de desastres:** `db-dr01` recebe todas as alterações por replicação assíncrona
  (atraso típico de segundos). Se o datacenter principal for perdido, ele é promovido manualmente
  ([02-backup-restore.md](02-backup-restore.md), cenário C).
- **Backup:** é feito a partir do `db02` (SECONDARY), para não carregar o PRIMARY.

## 1.2 Inventário de servidores — produção

| Host | Função | IP | vCPU | RAM | Disco | Software |
|---|---|---|---|---|---|---|
| lb01 | Balanceador + WAF | 10.20.10.10 | 2 | 4 GB | 40 GB | HAProxy / Nginx + ModSecurity |
| app01, app02 | Sistema acadêmico | 10.20.20.11–12 | 4 | 8 GB | 60 GB | Aplicação + MySQL Router 8.4 |
| **db01** | MySQL — PRIMARY | 10.20.30.11 | 4 | 8 GB | 100 GB SSD | MySQL Server 8.4 LTS |
| **db02** | MySQL — SECONDARY (origem do backup) | 10.20.30.12 | 4 | 8 GB | 100 GB SSD | MySQL Server 8.4 LTS |
| **db03** | MySQL — SECONDARY | 10.20.30.13 | 4 | 8 GB | 100 GB SSD | MySQL Server 8.4 LTS |
| db-dr01 | MySQL — réplica DR | 10.50.30.11 | 4 | 8 GB | 100 GB SSD | MySQL Server 8.4 LTS |
| bkp01 | Servidor de backup | 10.20.40.10 | 2 | 4 GB | 500 GB HDD | Percona XtraBackup 8.4, mysqlbinlog |
| mon01 | Monitoramento | 10.20.40.20 | 2 | 4 GB | 100 GB | Prometheus + mysqld_exporter + Grafana |
| bastion01 | Acesso administrativo | 10.20.40.5 | 1 | 2 GB | 20 GB | OpenSSH, cliente MySQL, VPN |

Sistema operacional de todos os servidores: Linux LTS (ex.: Ubuntu Server 24.04 ou Oracle Linux 9).
Os três nós do cluster ficam em hosts físicos diferentes (regra de anti-afinidade no virtualizador).

## 1.3 Instâncias e configuração do cluster

| Item | Valor |
|---|---|
| Nome do cluster | `cluster_academico` |
| Modo | single-primary (um nó grava, os demais leem) |
| Versão | MySQL Server 8.4 LTS (suporte de longo prazo) |
| Banco | `ensino_superior` — `utf8mb4` / `utf8mb4_unicode_ci` |
| Instâncias por servidor | 1 (porta 3306) |
| Consistência | `group_replication_consistency = BEFORE_ON_PRIMARY_FAILOVER` |
| Tolerância a falhas | 1 nó (3 nós → maioria de 2) |

Parâmetros principais do `my.cnf` (derivados do planejamento de capacidade):

```ini
[mysqld]
port                           = 3306
bind-address                   = 10.20.30.11      # IP privado do próprio nó; nunca 0.0.0.0
character-set-server           = utf8mb4
collation-server               = utf8mb4_unicode_ci
innodb_buffer_pool_size        = 5G
innodb_redo_log_capacity       = 2G
innodb_flush_log_at_trx_commit = 1                # durabilidade total
sync_binlog                    = 1
max_connections                = 300
gtid_mode                      = ON
enforce_gtid_consistency       = ON
binlog_expire_logs_seconds     = 604800           # 7 dias no servidor (cópia de 14 dias no bkp01)
require_secure_transport       = ON               # só conexões TLS
default_password_lifetime      = 0                # expiração definida por usuário (ver seção 4)
password_history               = 5
password_reuse_interval        = 365
```

## 1.4 Topologia de rede e regras de firewall

O acesso é negado por padrão. Só os fluxos abaixo são liberados.

| Origem | Destino | Porta / protocolo | Finalidade |
|---|---|---|---|
| Internet | lb01 | 443/TCP | Acesso HTTPS ao sistema |
| lb01 | app01, app02 | 8080/TCP | Encaminhamento para a aplicação |
| app01, app02 | db01–db03 | 3306/TCP | Conexões do MySQL Router aos nós |
| app01, app02 | db01–db03 | 33060/TCP | Metadados do cluster (X Protocol) usados pelo Router |
| db01–db03 | db01–db03 | 33061/TCP | Comunicação do Group Replication |
| db01 | db-dr01 | 3306/TCP (via VPN) | Replicação assíncrona para o site de DR |
| bkp01 | db02 | 3306/TCP, 22/TCP | Backup físico (XtraBackup) e cópia de binlogs |
| mon01 | db01–db03, db-dr01 | 9104/TCP | Coleta de métricas (mysqld_exporter) |
| bastion01 | db01–db03, db-dr01 | 22/TCP, 3306/TCP | Administração pelos DBAs |
| VPN corporativa | bastion01 | 22/TCP | Entrada dos DBAs (com MFA) |
| bkp01 | object storage | 443/TCP | Envio das cópias externas |

Regras complementares:
- Nenhum servidor de banco tem IP público nem rota de saída para a internet.
- O usuário `root` só aceita login local (`'root'@'localhost'`).
- Toda conexão de cliente usa TLS (`require_secure_transport = ON`).

## 1.5 Ambiente de desenvolvimento (atual)

O projeto foi desenvolvido e testado em uma única instância local:

```mermaid
flowchart LR
    DEV["Estação de desenvolvimento<br/>Windows 11"] --> CLI["Cliente mysql 8.4<br/>scripts sql/*.sql"]
    CLI -->|"localhost:3306"| SRV[("Serviço MySQL84<br/>MySQL Server 8.4.9<br/>banco ensino_superior")]
    SRV --> BK["Backups locais<br/>%USERPROFILE%\Backups\ensino_superior"]
    DEV --> GIT["GitHub<br/>versionamento dos scripts"]
```

| Item | Valor |
|---|---|
| Servidor | MySQL Community Server 8.4.9 (serviço Windows `MySQL84`, início automático) |
| Porta | 3306, somente `localhost` |
| Instalação da estrutura | `sql/install.sql` |
| Backup | `ops/backup/Backup-EnsinoSuperior.ps1` |
| Versionamento | Git + GitHub (scripts SQL, documentação e operação) |

Promoção para produção: os mesmos scripts de `sql/` são aplicados no PRIMARY do cluster.
O Group Replication propaga as alterações para os demais nós automaticamente.
