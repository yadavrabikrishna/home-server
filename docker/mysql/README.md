# MySQL and phpMyAdmin

Self-hosted MySQL database server with phpMyAdmin for web-based database administration.

This deployment uses Docker Compose to manage two services:

- **MySQL:** Relational database management system for storing and managing application data.
- **phpMyAdmin:** Web-based interface for managing MySQL databases, tables, users, and queries.

Both services run in Docker and communicate through the external `database` network. phpMyAdmin is additionally connected to the `proxy` network to support access through Cloudflare Tunnel.

---

## 1. Architecture

### Services

| Service | Purpose | Docker image |
|---|---|---|
| `mysql` | Database server | `mysql:9.7` |
| `phpmyadmin` | Web-based MySQL administration | `phpmyadmin:latest` |

### Access and networking

| Component | Address | Access |
|---|---|---|
| MySQL | `mysql:3306` | Internal Docker network |
| phpMyAdmin | `https://mysql.vidsikmultipurpose.com.np` | External access through Cloudflare Tunnel |

Network configuration:

- MySQL connects to the external Docker network `database`.
- phpMyAdmin connects to both `database` and `proxy`.
- phpMyAdmin connects to MySQL using the internal hostname `mysql`.
- MySQL does not publish port `3306` on the host.
- phpMyAdmin does not publish port `80` on the host.
- Cloudflare Tunnel provides the external access path to phpMyAdmin.

### Architecture diagram

```text
                       Internet
                          |
                          |
                   Cloudflare Tunnel
                          |
                          |
                    Docker Network
                        proxy
                          |
                          |
                      phpMyAdmin
                          |
                          |
                   Docker Network
                      database
                          |
                          |
                        MySQL
                       :3306
                          |
                          |
                   Persistent Storage
                       ./data
```

### Container names

| Service | Container name |
|---|---|
| MySQL | `mysql-server` |
| phpMyAdmin | `phpmyadmin` |

---

## 2. Directory Structure

### GitHub repository

```text
docker/
└── mysql/
    ├── README.md
    ├── docker-compose.yml
    └── .env.example
```

### Server deployment

```text
/home/rabikryadav/docker/mysql/
├── docker-compose.yml
├── .env
└── data/
```

### Persistent storage

| Directory | Purpose |
|---|---|
| `data/` | MySQL database files |
| `.env` | Actual MySQL root password |

The `data/` directory is bind-mounted to `/var/lib/mysql` inside the MySQL container.

This ensures database files remain available when containers are recreated or restarted.

**Important:** Never commit the actual `.env` file or the `data/` directory to GitHub.

---

## 3. Prerequisites

Before deploying, ensure the following are available:

- Ubuntu Server.
- Docker Engine.
- Docker Compose.
- External Docker network named `database`.
- External Docker network named `proxy`.
- Cloudflare Tunnel connected to the `proxy` network.
- Actual `.env` file containing the MySQL root password.

Check Docker installation:

```bash
docker --version
docker compose version
```

Check existing Docker networks:

```bash
docker network ls
```

Create the external networks only if they do not already exist:

```bash
docker network create database
docker network create proxy
```

Do not recreate networks that already exist.

---

## 4. Docker Compose Configuration

File: `docker/mysql/docker-compose.yml`

This Compose file manages MySQL and phpMyAdmin together.

```yaml
services:
  mysql:
    image: mysql:9.7
    container_name: mysql-server
    restart: unless-stopped
    environment:
      - MYSQL_ROOT_PASSWORD=${MYSQL_ROOT_PASSWORD}
      - TZ=Asia/Kathmandu
    command: >
      --character-set-server=utf8mb4
      --collation-server=utf8mb4_unicode_ci
      --innodb-buffer-pool-size=256M
      --performance-schema=OFF
      --max-connections=50
    volumes:
      - ./data:/var/lib/mysql
    networks: [database]
    healthcheck:
      test: ["CMD-SHELL", "mysqladmin ping -h localhost -uroot -p$$MYSQL_ROOT_PASSWORD --silent"]
      interval: 15s
      timeout: 5s
      retries: 20
      start_period: 60s
    mem_limit: 768m

  phpmyadmin:
    image: phpmyadmin:latest
    container_name: phpmyadmin
    restart: unless-stopped
    depends_on:
      mysql:
        condition: service_healthy
    environment:
      - PMA_HOST=mysql
      - PMA_ABSOLUTE_URI=https://mysql.vidsikmultipurpose.com.np/
      - UPLOAD_LIMIT=64M
    networks: [database, proxy]
    mem_limit: 256m

networks:
  database:
    external: true
    name: database

  proxy:
    external: true
    name: proxy
```

### Configuration explanation

**MySQL**

- Uses the MySQL 9.7 Docker image.
- Container name: `mysql-server`.
- Uses the environment variable `MYSQL_ROOT_PASSWORD` for the root account password.
- Uses Kathmandu timezone.
- Uses `utf8mb4` character encoding.
- Uses `utf8mb4_unicode_ci` collation.
- Sets the InnoDB buffer pool to 256 MB.
- Disables Performance Schema.
- Limits maximum connections to 50.
- Stores database files in `./data`.
- Uses a health check before phpMyAdmin starts.
- Has a memory limit of 768 MB.
- Does not publish MySQL port `3306` on the host.

**phpMyAdmin**

- Uses the official phpMyAdmin Docker image.
- Container name: `phpmyadmin`.
- Connects to MySQL using `PMA_HOST=mysql`.
- Uses the public URL configured in `PMA_ABSOLUTE_URI`.
- Sets the upload limit to 64 MB.
- Connects to both `database` and `proxy` networks.
- Has a memory limit of 256 MB.
- Starts after MySQL becomes healthy.

**Important:** `PMA_ABSOLUTE_URI` configures the canonical phpMyAdmin URL. It does not create a Cloudflare Tunnel route or DNS record. Those must be configured separately.

---

## 5. Environment Variables

File: `docker/mysql/.env`

The actual deployment `.env` file must contain:

```dotenv
MYSQL_ROOT_PASSWORD=your_strong_mysql_root_password
```

The GitHub repository should contain only `.env.example`:

```dotenv
MYSQL_ROOT_PASSWORD=replace_with_a_strong_mysql_root_password
```

### Security requirements

- Never commit the actual `.env` file.
- Use a strong and unique MySQL root password.
- Do not share the root password in documentation, screenshots, or GitHub.
- Restrict access to the actual `.env` file.
- Keep a secure backup of the password.
- Do not replace an existing production `.env` with `.env.example`.

Set file permissions:

```bash
chmod 600 /home/rabikryadav/docker/mysql/.env
```

**Important:** Changing `MYSQL_ROOT_PASSWORD` in `.env` does not automatically change the password of an already initialized MySQL database. The environment variable is used during initial database initialization.

---

## 6. MySQL Configuration

### Character encoding

The deployment uses:

```text
Character set: utf8mb4
Collation: utf8mb4_unicode_ci
```

`utf8mb4` supports Unicode characters, including Nepali text and other multilingual content.

### InnoDB buffer pool

```text
innodb-buffer-pool-size=256M
```

The buffer pool is the primary memory cache used by the InnoDB storage engine.

### Performance Schema

```text
performance-schema=OFF
```

Performance Schema is disabled to reduce monitoring overhead on the limited server hardware.

### Maximum connections

```text
max-connections=50
```

MySQL accepts up to 50 simultaneous client connections under this configuration.

### Timezone

```text
TZ=Asia/Kathmandu
```

The container uses Nepal's timezone.

---

## 7. phpMyAdmin

phpMyAdmin provides a browser-based interface for administering the MySQL server.

### Public URL

```text
https://mysql.vidsikmultipurpose.com.np
```

### Connection configuration

The Compose environment variable:

```text
PMA_HOST=mysql
```

tells phpMyAdmin to connect to the MySQL container using its internal Docker hostname.

The database connection uses:

```text
Host: mysql
Port: 3306
```

Do not use `localhost` as the MySQL host inside phpMyAdmin.

### Login

Open the phpMyAdmin URL and log in using a MySQL account.

For the root account:

```text
Username: root
Password: Value of MYSQL_ROOT_PASSWORD
```

Use the root account only for administration. For applications, create separate MySQL users with permissions limited to their required databases.

### Upload limit

The current configuration uses:

```text
UPLOAD_LIMIT=64M
```

This sets phpMyAdmin's configured upload limit to 64 MB.

Actual import limits can also depend on PHP settings, web server configuration, available memory, and database processing limits.

### Cloudflare security

phpMyAdmin is an administrative interface and should not be publicly accessible without protection.

Recommended security measures:

- Enable Cloudflare Access for the phpMyAdmin hostname.
- Restrict access to authorized users.
- Use strong MySQL passwords.
- Avoid using the root account for routine application access.
- Do not publish phpMyAdmin port `80` directly to the internet.
- Keep MySQL port `3306` internal.

---

## 8. Deployment

Run deployment commands on the Ubuntu server.

### 8.1 Navigate to the MySQL directory

```bash
cd /home/rabikryadav/docker/mysql
```

### 8.2 Validate the Compose configuration

```bash
docker compose config --quiet
```

Resolve any configuration errors before proceeding.

### 8.3 Start the services

```bash
docker compose up -d
```

Docker Compose will:

1. Start the MySQL container.
2. Initialize MySQL if the database directory is new.
3. Run the MySQL health check.
4. Start phpMyAdmin after MySQL becomes healthy.

### 8.4 Check container status

```bash
docker compose ps
```

### 8.5 View logs

```bash
docker compose logs --tail=100
```

Follow logs continuously:

```bash
docker compose logs -f
```

Press `Ctrl+C` to stop following logs. The containers continue running.

---

## 9. Verification

Run these checks after deployment.

### 9.1 Check container status

```bash
docker compose ps
```

Confirm:

- MySQL is running and healthy.
- phpMyAdmin is running.

### 9.2 Check MySQL health

```bash
docker compose exec mysql mysqladmin ping -h localhost -uroot -p
```

Enter the MySQL root password when prompted.

Expected response:

```text
mysqld is alive
```

### 9.3 Check MySQL version

```bash
docker compose exec mysql mysql -uroot -p -e "SELECT VERSION();"
```

### 9.4 Check character encoding

```bash
docker compose exec mysql mysql -uroot -p -e "SHOW VARIABLES LIKE 'character_set_server';"
```

Expected value:

```text
utf8mb4
```

Check the collation:

```bash
docker compose exec mysql mysql -uroot -p -e "SHOW VARIABLES LIKE 'collation_server';"
```

Expected value:

```text
utf8mb4_unicode_ci
```

### 9.5 Check databases

```bash
docker compose exec mysql mysql -uroot -p -e "SHOW DATABASES;"
```

### 9.6 Check phpMyAdmin

Open:

https://mysql.vidsikmultipurpose.com.np

Confirm that:

- The phpMyAdmin login page loads.
- You can authenticate with a valid MySQL account.
- The expected databases are visible.

---

## 10. Database Management

### List databases

```bash
docker compose exec mysql mysql -uroot -p -e "SHOW DATABASES;"
```

### List tables

Replace `database_name` with the actual database name:

```bash
docker compose exec mysql mysql -uroot -p -D database_name -e "SHOW TABLES;"
```

### Check MySQL users

```bash
docker compose exec mysql mysql -uroot -p -e "SELECT User, Host FROM mysql.user;"
```

### Create a database

Replace `database_name` with the required database name:

```sql
CREATE DATABASE database_name
CHARACTER SET utf8mb4
COLLATE utf8mb4_unicode_ci;
```

### Create an application user

Use a unique password and restrict the user to the required database:

```sql
CREATE USER 'app_user'@'%' IDENTIFIED BY 'replace_with_a_strong_password';

GRANT ALL PRIVILEGES ON database_name.*
TO 'app_user'@'%';

FLUSH PRIVILEGES;
```

Execute SQL commands through phpMyAdmin or the MySQL command-line client.

Avoid using the root account in application configurations.

---

## 11. Maintenance

Run maintenance commands from:

```bash
cd /home/rabikryadav/docker/mysql
```

### Check service status

```bash
docker compose ps
```

### View logs

```bash
docker compose logs --tail=100
```

### Follow MySQL logs

```bash
docker compose logs -f mysql
```

### Follow phpMyAdmin logs

```bash
docker compose logs -f phpmyadmin
```

### Restart all services

```bash
docker compose restart
```

### Restart MySQL

```bash
docker compose restart mysql
```

### Restart phpMyAdmin

```bash
docker compose restart phpmyadmin
```

### Stop services

```bash
docker compose down
```

This removes the containers and Compose-created resources but preserves the bind-mounted `data/` directory.

**Do not use `docker compose down -v` as a routine shutdown command.**

### Update images

```bash
docker compose pull
docker compose up -d
```

Back up databases before production updates. Review compatibility when updating major MySQL versions.

The `phpmyadmin:latest` tag can also introduce application changes. Consider pinning tested image versions for predictable production deployments.

### Check resource usage

```bash
docker stats mysql-server phpmyadmin
```

### Check disk space

```bash
df -h
```

---

## 12. Resource Allocation

Current container memory limits:

| Service | Memory limit |
|---|---:|
| MySQL | 768 MB |
| phpMyAdmin | 256 MB |
| **Total** | **1024 MB (1 GiB)** |

These are container memory ceilings, not reserved memory.

The server has 4 GB of physical RAM. Ubuntu, Docker, n8n, PostgreSQL, Media Tools, Cloudflare Tunnel, and other services also require memory.

Monitor actual memory usage before increasing container limits or deploying additional services.

Useful commands:

```bash
free -h
```

```bash
docker stats
```

```bash
docker system df
```

---

## 13. Backup

A reliable MySQL backup should include:

1. Database dumps.
2. MySQL environment configuration and root password, stored securely.
3. Docker Compose configuration.
4. Any additional database configuration files, if introduced later.

Keep database backups outside the live MySQL data directory.

Do not commit database dumps or credentials to GitHub.

### 13.1 Create the backup directory

```bash
mkdir -p /home/rabikryadav/backups/mysql
```

### 13.2 Navigate to the MySQL directory

```bash
cd /home/rabikryadav/docker/mysql
```

### 13.3 Export all databases

```bash
docker compose exec -T mysql sh -c \
  'exec mysqldump -uroot -p"$MYSQL_ROOT_PASSWORD" \
  --all-databases \
  --single-transaction \
  --routines \
  --triggers \
  --events' \
  > /home/rabikryadav/backups/mysql/mysql-all-databases.sql
```

This exports all databases, including their schema and data, along with routines, triggers, and events.

`--single-transaction` provides a consistent snapshot for transactional tables such as InnoDB. It does not guarantee a consistent backup of non-transactional tables if they are being modified during the dump.

### 13.4 Back up the environment file

```bash
cp /home/rabikryadav/docker/mysql/.env \
  /home/rabikryadav/backups/mysql/mysql.env
```

The environment backup contains the root password. Protect it carefully.

### 13.5 Restrict backup permissions

```bash
chmod 700 /home/rabikryadav/backups/mysql
chmod 600 /home/rabikryadav/backups/mysql/*
```

### 13.6 Verify backup files

```bash
ls -lh /home/rabikryadav/backups/mysql
```

Check that the database dump is non-empty:

```bash
test -s /home/rabikryadav/backups/mysql/mysql-all-databases.sql \
  && echo "MySQL database dump exists and is non-empty"
```

A non-empty file does not prove that the backup can be restored. Periodically test restoration in a separate MySQL environment.

**Important:** Do not simply copy the live `data/` directory while MySQL is running as your only backup method. Use a database-aware backup such as `mysqldump`.

---

## 14. Restore

The following procedure assumes a fresh MySQL deployment with an empty data directory.

**Do not run these steps against an existing production database without a verified backup and an explicit recovery plan.**

### 14.1 Stop services

```bash
cd /home/rabikryadav/docker/mysql
docker compose down
```

### 14.2 Restore the environment file

```bash
cp /home/rabikryadav/backups/mysql/mysql.env \
  /home/rabikryadav/docker/mysql/.env

chmod 600 /home/rabikryadav/docker/mysql/.env
```

### 14.3 Prepare an empty database directory

Only proceed if this is a fresh recovery target and the existing database data has been separately preserved.

Do not delete or overwrite an existing production `data/` directory as part of a routine restore.

### 14.4 Start MySQL

```bash
docker compose up -d mysql
```

Wait for MySQL to become healthy:

```bash
docker compose ps
```

### 14.5 Restore all databases

```bash
docker compose exec -T mysql sh -c \
  'exec mysql -uroot -p"$MYSQL_ROOT_PASSWORD"' \
  < /home/rabikryadav/backups/mysql/mysql-all-databases.sql
```

### 14.6 Start phpMyAdmin

```bash
docker compose up -d
```

### 14.7 Verify restoration

```bash
docker compose ps
```

Check the databases:

```bash
docker compose exec mysql mysql -uroot -p -e "SHOW DATABASES;"
```

Open phpMyAdmin and verify that the expected databases and tables are available.

---

## 15. Troubleshooting

### MySQL container is unhealthy

Check status:

```bash
docker compose ps mysql
```

Check logs:

```bash
docker compose logs --tail=100 mysql
```

Check MySQL health:

```bash
docker compose exec mysql mysqladmin ping -h localhost -uroot -p
```

Possible causes include:

- Incorrect environment configuration.
- Insufficient memory.
- Database initialization problems.
- Database file permission issues.
- An incompatible or damaged existing data directory.

Do not delete `data/` to fix a startup problem.

### MySQL access denied

Check the credentials and username.

Remember that changing `MYSQL_ROOT_PASSWORD` in `.env` does not automatically change the password of an already initialized database.

If the root password needs recovery, use a planned MySQL password-recovery procedure rather than deleting database files.

### phpMyAdmin cannot connect to MySQL

Check both services:

```bash
docker compose ps
```

Check MySQL logs:

```bash
docker compose logs --tail=100 mysql
```

Check phpMyAdmin logs:

```bash
docker compose logs --tail=100 phpmyadmin
```

Verify:

```text
PMA_HOST=mysql
```

Confirm that both containers are connected to the external `database` network.

### phpMyAdmin is unavailable through the domain

Check phpMyAdmin logs:

```bash
docker compose logs --tail=100 phpmyadmin
```

Check the Cloudflare Tunnel container and its logs from the Cloudflare deployment directory.

Verify:

- The DNS record.
- The Cloudflare Tunnel public hostname.
- The configured service destination.
- Cloudflare Access policy, if enabled.
- The `proxy` Docker network connection.

The expected phpMyAdmin service destination inside Docker is the phpMyAdmin container on port `80`.

### Database import fails

Check:

- Whether the SQL dump is valid.
- Whether the target database exists.
- Whether the MySQL account has the required permissions.
- Whether the import exceeds PHP or phpMyAdmin upload limits.
- Whether enough disk space and memory are available.

For larger database imports, use the MySQL command-line client instead of phpMyAdmin.

### Disk space is running low

```bash
df -h
```

Check Docker disk usage:

```bash
docker system df
```

Do not delete the MySQL `data/` directory or database files as a cleanup shortcut.

---

## 16. Security Checklist

- [ ] Actual `.env` is excluded from Git.
- [ ] `.env` permissions are restricted.
- [ ] MySQL root password is strong and stored securely.
- [ ] MySQL port `3306` is not published on the host.
- [ ] phpMyAdmin port `80` is not published on the host.
- [ ] phpMyAdmin is protected by Cloudflare Access or equivalent access controls.
- [ ] MySQL is accessible only through trusted Docker networks.
- [ ] Applications use dedicated database users instead of root.
- [ ] Persistent database data is stored outside containers.
- [ ] Database backups are stored outside the live deployment directory.
- [ ] Backups and credentials are never committed to GitHub.
- [ ] Container resource and disk usage are monitored.
- [ ] Database backups are periodically tested through restoration.

---

## 17. Official Documentation

- [MySQL Documentation](https://dev.mysql.com/doc/)
- [MySQL Docker Official Image](https://hub.docker.com/_/mysql)
- [phpMyAdmin Documentation](https://docs.phpmyadmin.net/)
- [phpMyAdmin Docker Image](https://hub.docker.com/_/phpmyadmin)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [Cloudflare Tunnel Documentation](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/)

---

**Repository directory:** `docker/mysql/`

**Server deployment directory:** `/home/rabikryadav/docker/mysql/`

**Database storage:** `/home/rabikryadav/docker/mysql/data/`

**Deployment method:** Docker Compose