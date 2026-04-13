#!/bin/bash
set -e

PGUSER_NAME="host"
PGUSER_PASS="host"
PGDB_NAME="host"

echo "==> Actualizando repositorios..."
sudo apt update

echo "==> Instalando PostgreSQL..."
sudo apt install -y postgresql postgresql-contrib

echo "==> Habilitando e iniciando servicio..."
sudo systemctl enable postgresql
sudo systemctl start postgresql

PG_VERSION=$(ls /etc/postgresql | sort -V | tail -n1)
PG_DIR="/etc/postgresql/$PG_VERSION/main"
PG_HBA="$PG_DIR/pg_hba.conf"
PG_CONF="$PG_DIR/postgresql.conf"

echo "==> PostgreSQL detectado en version: $PG_VERSION"
echo "==> Directorio de configuracion: $PG_DIR"

echo "==> Respaldando archivos de configuracion..."
sudo cp "$PG_HBA" "$PG_HBA.bak"
sudo cp "$PG_CONF" "$PG_CONF.bak"

echo "==> Dejando PostgreSQL solo local..."
sudo sed -i "s/^#\?listen_addresses.*/listen_addresses = 'localhost'/" "$PG_CONF"

echo "==> Configurando autenticacion local con clave..."
sudo sed -i "s/^local\s\+all\s\+postgres\s\+peer/local all postgres peer/" "$PG_HBA"
sudo sed -i "s/^local\s\+all\s\+all\s\+peer/local all all scram-sha-256/" "$PG_HBA"
sudo sed -i "s/^local\s\+all\s\+all\s\+md5/local all all scram-sha-256/" "$PG_HBA"

echo "==> Asegurando autenticacion por clave en localhost..."
sudo sed -i "s/^host\s\+all\s\+all\s\+127\.0\.0\.1\/32\s\+md5/host all all 127.0.0.1\/32 scram-sha-256/" "$PG_HBA"
sudo sed -i "s/^host\s\+all\s\+all\s\+127\.0\.0\.1\/32\s\+scram-sha-256/host all all 127.0.0.1\/32 scram-sha-256/" "$PG_HBA"
sudo sed -i "s/^host\s\+all\s\+all\s\+::1\/128\s\+md5/host all all ::1\/128 scram-sha-256/" "$PG_HBA"
sudo sed -i "s/^host\s\+all\s\+all\s\+::1\/128\s\+scram-sha-256/host all all ::1\/128 scram-sha-256/" "$PG_HBA"

echo "==> Reiniciando PostgreSQL..."
sudo systemctl restart postgresql

echo "==> Creando o actualizando rol SUPERUSER..."
sudo -u postgres psql <<EOF
DO \$\$
BEGIN
   IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '${PGUSER_NAME}') THEN
      CREATE ROLE ${PGUSER_NAME} WITH LOGIN SUPERUSER PASSWORD '${PGUSER_PASS}';
   ELSE
      ALTER ROLE ${PGUSER_NAME} WITH LOGIN SUPERUSER PASSWORD '${PGUSER_PASS}';
   END IF;
END
\$\$;
EOF

echo "==> Creando base de datos si no existe..."
if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='${PGDB_NAME}'" | grep -q 1; then
    sudo -u postgres createdb -O "${PGUSER_NAME}" "${PGDB_NAME}"
fi

echo "==> Verificando servicio..."
sudo systemctl status postgresql --no-pager

echo
echo "=========================================="
echo "INSTALACION TERMINADA"
echo "Usuario : ${PGUSER_NAME}"
echo "Clave   : ${PGUSER_PASS}"
echo "Base    : ${PGDB_NAME}"
echo
echo "Prueba de conexion:"
echo "psql -h localhost -U ${PGUSER_NAME} -d ${PGDB_NAME} -W"
echo "=========================================="