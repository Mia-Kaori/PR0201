#!/bin/bash
# Práctica 0201 - Instalación y configuración automática de vsftpd
# Uso: sudo ./ftp-install.sh

# Si un comando falla, el script se detiene
set -e

# ---------- 1. Comprobaciones previas ----------

# Hacen falta permisos de administración
if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: ejecuta el script con sudo."
    exit 1
fi

# Carpeta donde está este script, para encontrar el .env
DIR_SCRIPT="$(cd "$(dirname "$0")" && pwd)"

if [ ! -f "$DIR_SCRIPT/.env" ]; then
    echo "ERROR: falta el archivo .env. Cópialo de .env.example y rellénalo."
    exit 1
fi

# Cargar las variables
source "$DIR_SCRIPT/.env"

# Ninguna variable puede estar vacía
for VARIABLE in FTP_BANNER PASV_MIN_PORT PASV_MAX_PORT \
    GRUPO_ADMINS GRUPO_EDITORES GRUPO_INVITADOS \
    USUARIO_ADMIN PASS_ADMIN USUARIO_EDITOR PASS_EDITOR \
    USUARIO_INVITADO PASS_INVITADO DIR_ADMIN DIR_EDITOR DIR_INVITADO; do
    if [ -z "${!VARIABLE}" ]; then
        echo "ERROR: la variable $VARIABLE está vacía en el .env."
        exit 1
    fi
done

# ---------- 2. Instalación ----------

echo ">>> Instalando vsftpd..."
apt update
apt install vsftpd -y

# ---------- 3. Grupos y usuarios ----------

# Crea el grupo y el usuario si no existen y le asigna la contraseña
# Parámetros: usuario, grupo, contraseña
crear_usuario() {
    # -f: no da error si el grupo ya existe
    groupadd -f "$2"

    if id "$1" > /dev/null 2>&1; then
        usermod -g "$2" "$1"
    else
        useradd -m -s /bin/bash -g "$2" "$1"
    fi

    echo "$1:$3" | chpasswd
}

echo ">>> Creando grupos y usuarios..."
crear_usuario "$USUARIO_ADMIN" "$GRUPO_ADMINS" "$PASS_ADMIN"
crear_usuario "$USUARIO_EDITOR" "$GRUPO_EDITORES" "$PASS_EDITOR"
crear_usuario "$USUARIO_INVITADO" "$GRUPO_INVITADOS" "$PASS_INVITADO"

# ---------- 4. Directorios y permisos ----------

echo ">>> Creando directorios y asignando permisos..."
mkdir -p "$DIR_ADMIN" "$DIR_EDITOR" "$DIR_INVITADO"

# Archivo de prueba para que el invitado tenga algo que descargar
echo "Archivo publico de prueba" > "$DIR_INVITADO/leeme.txt"

chown -R "$USUARIO_ADMIN:$GRUPO_ADMINS" "$DIR_ADMIN"
chmod 775 "$DIR_ADMIN"

chown "$USUARIO_EDITOR:$GRUPO_EDITORES" "$DIR_EDITOR"
chmod 750 "$DIR_EDITOR"

# El propietario es root: el invitado solo puede leer
chown -R "root:$GRUPO_INVITADOS" "$DIR_INVITADO"
chmod 750 "$DIR_INVITADO"

# ---------- 5. Configuración de vsftpd ----------

echo ">>> Configurando vsftpd..."

# Copia del original, solo la primera vez
if [ ! -f /etc/vsftpd.conf.bak ]; then
    cp /etc/vsftpd.conf /etc/vsftpd.conf.bak
fi

cat > /etc/vsftpd.conf <<FIN
# General
listen=NO
listen_ipv6=YES
use_localtime=YES
xferlog_enable=YES
connect_from_port_20=YES
secure_chroot_dir=/var/run/vsftpd/empty
pam_service_name=vsftpd

# Banner
ftpd_banner=$FTP_BANNER

# Acceso
anonymous_enable=NO
local_enable=YES
write_enable=YES
local_umask=022

# Modo texto y binario
ascii_upload_enable=YES
ascii_download_enable=YES

# Jaula: todos enjaulados salvo los de la lista
chroot_local_user=YES
chroot_list_enable=YES
chroot_list_file=/etc/vsftpd.chroot_list
allow_writeable_chroot=YES

# Modo pasivo
pasv_enable=YES
pasv_min_port=$PASV_MIN_PORT
pasv_max_port=$PASV_MAX_PORT

# Configuración por usuario
user_config_dir=/etc/vsftpd/user_conf
FIN

# Excepción de la jaula: solo el administrador
echo "$USUARIO_ADMIN" > /etc/vsftpd.chroot_list

# Directorio inicial de cada usuario
mkdir -p /etc/vsftpd/user_conf
echo "local_root=$DIR_ADMIN" > "/etc/vsftpd/user_conf/$USUARIO_ADMIN"
echo "local_root=$DIR_EDITOR" > "/etc/vsftpd/user_conf/$USUARIO_EDITOR"
echo "local_root=$DIR_INVITADO" > "/etc/vsftpd/user_conf/$USUARIO_INVITADO"
echo "write_enable=NO" >> "/etc/vsftpd/user_conf/$USUARIO_INVITADO"

# ---------- 6. Firewall ----------

echo ">>> Configurando el firewall..."
# El 22 se abre para no perder la conexión SSH al activar ufw
ufw allow 22/tcp
ufw allow 20:21/tcp
ufw allow "$PASV_MIN_PORT:$PASV_MAX_PORT/tcp"
ufw --force enable

# ---------- 7. Reinicio ----------

echo ">>> Reiniciando vsftpd..."
service vsftpd restart
service vsftpd status --no-pager

echo ">>> Servidor FTP listo."
