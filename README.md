# Práctica 0201: Despliegue de un servidor FTP con vsftpd
 
**Módulo:** Despliegue de Aplicaciones Web<br>
**Curso:** 2026/2027<br>
**Alumnas:** Mia Kaori Carrera y Nataly Paulino
 
En esta práctica instalamos, configuramos y aseguramos un servidor FTP con **vsftpd** en Ubuntu Server. Creamos tres usuarios con permisos distintos y comprobamos el resultado desde un cliente de consola (`ftp`) y uno gráfico (FileZilla).
 
Las pruebas y sus capturas están en [CHECKLIST.md](CHECKLIST.md).
 
## Índice
 
1. [Arquitectura](#1-arquitectura)
2. [Instalación](#2-instalación)
3. [Grupos y usuarios](#3-grupos-y-usuarios)
4. [Directorios y permisos](#4-directorios-y-permisos)
5. [Configuración de vsftpd](#5-configuración-de-vsftpd)
6. [Configuración por usuario](#6-configuración-por-usuario)
7. [Firewall](#7-firewall)
8. [Modo texto y modo binario](#8-modo-texto-y-modo-binario)
9. [Instalación automática con el script](#9-instalación-automática-con-el-script)
10. [Estructura del repositorio](#10-estructura-del-repositorio)
 
## 1. Arquitectura
 
```mermaid
flowchart LR
    C1["Cliente Ubuntu<br>ftp (consola)"]
    C2["Cliente Windows<br>FileZilla"]
    S["Servidor Ubuntu<br>vsftpd<br>192.168.0.10"]
    C1 -->|"Control: 21<br>Datos: 40000-40100"| S
    C2 -->|"Control: 21<br>Datos: 40000-40100"| S
```
 
FTP usa dos conexiones:
 
- **Control (puerto 21):** viajan las órdenes y las respuestas del servidor.
- **Datos:** viajan los archivos y los listados. En **modo activo** la abre el servidor desde el puerto 20. En **modo pasivo** la abre el cliente hacia un puerto que le indica el servidor.
 
Como no hemos activado TLS, las contraseñas y los datos viajan en texto claro. En un servidor real habría que usar FTPS.
 
| Usuario | Grupo | Directorio | Permisos | Enjaulado |
|---|---|---|---|:---:|
| `admin_web` | `ftp_admins` | `/var/www/html` | Lectura, escritura y borrado | No |
| `editor_web` | `ftp_editores` | `/home/editor_web/ftp` | Lectura, escritura y borrado | Sí |
| `invitado_ftp` | `ftp_invitados` | `/srv/ftp/publico` | Solo lectura | Sí |
 
## 2. Instalación
 
```bash
sudo apt update
sudo apt install vsftpd ftp -y
sudo mv /etc/vsftpd.conf /etc/vsftpd.conf.bak
```
 
Con `mv` guardamos la configuración original como copia y escribimos un archivo nuevo, sin directivas repetidas.
 
![Estado del servicio](images/01-estado-servicio.PNG)
 
## 3. Grupos y usuarios
 
```bash
sudo groupadd ftp_admins
sudo groupadd ftp_editores
sudo groupadd ftp_invitados
 
sudo useradd -m -s /bin/bash -g ftp_admins admin_web
sudo useradd -m -s /bin/bash -g ftp_editores editor_web
sudo useradd -m -s /bin/bash -g ftp_invitados invitado_ftp
 
sudo passwd admin_web
sudo passwd editor_web
sudo passwd invitado_ftp
```
 
| Opción | Qué hace |
|---|---|
| `-m` | Crea el directorio personal |
| `-s /bin/bash` | Asigna la shell. Tiene que estar en `/etc/shells` o el servidor rechaza el login |
| `-g` | Asigna el grupo primario |
 
vsftpd no tiene usuarios propios: usa los del sistema. `useradd` no pide contraseña, por eso se asigna después con `passwd`.
 
## 4. Directorios y permisos
 
```bash
sudo mkdir -p /var/www/html /home/editor_web/ftp /srv/ftp/publico
echo "Archivo publico de prueba" | sudo tee /srv/ftp/publico/leeme.txt
 
sudo chown -R admin_web:ftp_admins /var/www/html
sudo chmod 775 /var/www/html
 
sudo chown editor_web:ftp_editores /home/editor_web/ftp
sudo chmod 750 /home/editor_web/ftp
 
sudo chown -R root:ftp_invitados /srv/ftp/publico
sudo chmod 750 /srv/ftp/publico
```
 
`chown` cambia el propietario y el grupo. `chmod` asigna los permisos en el orden propietario, grupo y otros (`7` = rwx, `5` = r-x, `0` = ninguno).
 
| Directorio | Propietario | Permisos | Resultado |
|---|---|:---:|---|
| `/var/www/html` | `admin_web:ftp_admins` | 775 | El administrador y su grupo escriben, el resto solo lee |
| `/home/editor_web/ftp` | `editor_web:ftp_editores` | 750 | Solo escribe el editor |
| `/srv/ftp/publico` | `root:ftp_invitados` | 750 | El invitado entra por su grupo, que no puede escribir |
 
![Grupos y permisos](images/03-grupos-permisos.PNG)
 
`getent group` no muestra a los usuarios porque es su grupo **primario**. La pertenencia se ve con `id`.
 
## 5. Configuración de vsftpd
 
Contenido de `/etc/vsftpd.conf`:
 
```ini
# General
listen=NO
listen_ipv6=YES
use_localtime=YES
xferlog_enable=YES
connect_from_port_20=YES
secure_chroot_dir=/var/run/vsftpd/empty
pam_service_name=vsftpd
 
# Banner
ftpd_banner=Bienvenida al servidor FTP de Mia y Nataly
 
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
pasv_min_port=40000
pasv_max_port=40100
 
# Configuración por usuario
user_config_dir=/etc/vsftpd/user_conf
```
 
| Directiva | Para qué sirve |
|---|---|
| `listen_ipv6=YES` | Escucha en IPv6 y también acepta conexiones IPv4 |
| `ftpd_banner` | Mensaje de bienvenida que se muestra al conectar |
| `anonymous_enable=NO` | Bloquea el acceso anónimo |
| `local_enable=YES` | Permite entrar a los usuarios del sistema |
| `write_enable=YES` | Permite subir, borrar y renombrar |
| `local_umask=022` | Los archivos subidos quedan con permisos 644 |
| `ascii_upload_enable` y `ascii_download_enable` | Activan el modo texto |
| `chroot_local_user=YES` | Enjaula a todos los usuarios locales |
| `chroot_list_enable` y `chroot_list_file` | Indican la lista de excepciones, que **no** se enjaulan |
| `allow_writeable_chroot=YES` | Permite enjaular en un directorio con escritura. Sin ella, el editor recibe un error `500 OOPS` |
| `pasv_min_port` y `pasv_max_port` | Rango de puertos del modo pasivo |
| `user_config_dir` | Carpeta con la configuración de cada usuario |
 
`admin_web` es la única excepción de la jaula:
 
```bash
echo "admin_web" | sudo tee /etc/vsftpd.chroot_list
```
 
## 6. Configuración por usuario
 
vsftpd busca en `user_config_dir` un archivo con el nombre del usuario que entra. Sus directivas sustituyen a las generales solo para él.
 
```bash
sudo mkdir -p /etc/vsftpd/user_conf
 
echo "local_root=/var/www/html" | sudo tee /etc/vsftpd/user_conf/admin_web
echo "local_root=/home/editor_web/ftp" | sudo tee /etc/vsftpd/user_conf/editor_web
echo "local_root=/srv/ftp/publico" | sudo tee /etc/vsftpd/user_conf/invitado_ftp
echo "write_enable=NO" | sudo tee -a /etc/vsftpd/user_conf/invitado_ftp
```
 
- `local_root` indica el directorio en el que empieza el usuario.
- `write_enable=NO` deja al invitado en solo lectura. Está protegido dos veces: por vsftpd y por los permisos de Linux.
 
Para aplicar los cambios:
 
```bash
sudo service vsftpd restart
```
 
![Puertos a la escucha](images/02-puertos.PNG)
 
En `ss` solo aparece el puerto 21. Los puertos pasivos se abren únicamente durante cada transferencia.
 
## 7. Firewall
 
```bash
sudo ufw allow OpenSSH
sudo ufw allow 20:21/tcp
sudo ufw allow 40000:40100/tcp
sudo ufw enable
sudo ufw status
```
 
| Puerto | Uso |
|---|---|
| 22 | SSH, para no perder la conexión al activar el firewall |
| 20 | Datos en modo activo |
| 21 | Control |
| 40000-40100 | Datos en modo pasivo |
 
![Firewall](images/ufw-status.PNG)
 
## 8. Modo texto y modo binario
 
| Modo | Qué hace | Cuándo se usa |
|---|---|---|
| **ASCII** | Convierte los saltos de línea entre sistemas | `.txt`, `.html`, `.csv` |
| **Binario** | Envía los bytes sin cambiarlos | `.png`, `.jpg`, `.zip` |
 
Lo comprobamos en las pruebas:
 
- **ASCII:** `index_test.html` ocupaba 249 bytes en Windows y 236 en el servidor. FileZilla lo envió en modo texto, y cada salto de línea de Windows (`\r\n`) pasó a ser uno de Linux (`\n`).
- **Binario:** el `md5sum` de `prueba.zip` fue idéntico antes y después de la transferencia. En modo texto, un `.zip` se podría corromper.
 
## 9. Instalación automática con el script
 
El script [ftp-install.sh](scripts/ftp-install.sh) realiza los pasos 2 a 7. Lee los datos de un archivo `.env`, que no se sube al repositorio porque contiene las contraseñas.
 
```bash
cd scripts
cp .env.example .env
nano .env
chmod +x ftp-install.sh
sudo ./ftp-install.sh
```
 
Se puede ejecutar varias veces: si los grupos o los usuarios ya existen, no da error, y solo guarda la copia de la configuración original la primera vez.

## 10. Estructura del repositorio

```
.
├── .gitignore
├── README.md
├── CHECKLIST.md
├── images/
└── scripts/
    ├── .env.example
    └── ftp-install.sh
```

| Archivo | Contenido |
|---|---|
| `README.md` | Documento técnico |
| `CHECKLIST.md` | Pruebas realizadas, con sus capturas e incidencias |
| `images/` | Capturas de pantalla |
| `scripts/ftp-install.sh` | Script de instalación automática |
| `scripts/.env.example` | Plantilla de las variables de configuración |
| `.gitignore` | Evita que se suba el archivo `.env` |

El archivo `scripts/.env` no aparece porque contiene las contraseñas y solo existe en local.
 
