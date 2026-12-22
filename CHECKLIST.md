# Checklist de Verificación - Servicio FTP (vsftpd)
 
**Alumnas:** Mia Kaori Carrera y Nataly Paulino<br>
**Fecha de realización:** 22/12/2026<br>
**IP del Servidor FTP:** 192.168.0.10
 
---
 
## 1. Estado del Servicio, Grupos y Configuración General
 
| Estado | Ítem a comprobar | Resultado esperado | Evidencia (Captura de pantalla) |
| :---: | :--- | :--- | :---: |
| [x] | **Estado del demonio `vsftpd`** | El servicio se encuentra activo (`active (running)`) mediante `systemctl status vsftpd`. | ![Estado servicio](images/01-estado-servicio.PNG) |
| [x] | **Puertos a la escucha** | El servidor escucha en el puerto 21 (y rango pasivo configurado) verificado con `ss -tulpn`. | ![Puertos](images/02-puertos.PNG) |
| [x] | **Grupos y permisos en sistema** | Los grupos `ftp_admins`, `ftp_editores` y `ftp_invitados` existen (`getent group`) y son propietarios de sus directorios correspondientes (`ls -ld`). | ![Grupos y permisos](images/03-grupos-permisos.PNG) |
| [x] | **Acceso anónimo bloqueado** | Al intentar conectar como usuario `anonymous`, el servidor rechaza el acceso (`530 Login incorrect`). | ![Bloqueo anonimo](images/04-anonimo-bloqueado.PNG) |
| [x] | **Mensaje de bienvenida (Banner)** | Al establecer conexión desde consola o cliente gráfico se muestra el mensaje personalizado configurado en `ftpd_banner`. | ![Banner](images/05-banner.PNG) |
 
---
 
## 2. Comprobación de Modos de Transferencia (Texto vs. Binario)
 
| Estado | Ítem a comprobar | Resultado esperado | Evidencia (Captura de pantalla) |
| :---: | :--- | :--- | :---: |
| [x] | **Transferencia en Modo Texto (ASCII)** | Desde cliente consola, se activa el modo texto (`ascii` / `200 Switching to ASCII mode`) y se transfiere un fichero de texto plano (`.txt` / `.html`) verificando que se lee correctamente sin caracteres extraños. | ![Modo ASCII](images/06-modo-ascii.PNG) |
| [x] | **Transferencia en Modo Binario (Binary)** | Desde cliente consola, se activa el modo binario (`binary` / `200 Switching to Binary mode`) y se transfiere una imagen o archivo comprimido (`.png` / `.zip`) verificando su integridad (ej. `md5sum` idéntico en origen y destino). | ![Modo Binario](images/07-modo-binario.PNG) |
 
---
 
## 3. Comprobación de Usuarios y Permisos por Grupo
 
### 3.1. Grupo `ftp_admins` — Usuario `admin_web` *(Prueba desde Cliente Gráfico - FileZilla)*
 
| Estado | Ítem a comprobar | Resultado esperado | Evidencia (Captura de pantalla) |
| :---: | :--- | :--- | :---: |
| [x] | **Autenticación y ruta inicial** | Inicia sesión correctamente y accede al directorio `/var/www/html`. | ![Login admin](images/08-admin-login.PNG) |
| [x] | **Permisos de escritura y subida** | Permite subir un archivo de prueba (`index_test.html`) y crear subcarpetas sin errores. | ![Subida admin](images/09-admin-subida.PNG) |
| [x] | **Permisos de modificación y borrado** | Permite renombrar y eliminar archivos existentes en `/var/www/html`. | ![Borrado admin](images/10-admin-borrado.PNG) |
 
### 3.2. Grupo `ftp_editores` — Usuario `editor_web` *(Prueba desde Cliente Consola - `ftp` / `lftp`)*
 
| Estado | Ítem a comprobar | Resultado esperado | Evidencia (Captura de pantalla) |
| :---: | :--- | :--- | :---: |
| [x] | **Autenticación y jaula (`chroot`)** | Inicia sesión en su directorio `/home/editor_web/ftp`. Al ejecutar `pwd` muestra `/` y `cd ..` no permite subir de nivel. | ![Chroot editor](images/11-editor-chroot.PNG) |
| [x] | **Permisos de lectura y escritura** | Permite subir (`put`) y descargar (`get`) archivos dentro de su directorio asignado. | ![Escritura editor](images/12-editor-escritura.PNG) |
| [x] | **Permisos de borrado** | Permite eliminar (`delete`) archivos propios dentro de su directorio. | ![Borrado editor](images/13-editor-borrado.PNG) |
 
### 3.3. Grupo `ftp_invitados` — Usuario `invitado_ftp` *(Prueba desde Consola o Cliente Gráfico)*
 
| Estado | Ítem a comprobar | Resultado esperado | Evidencia (Captura de pantalla) |
| :---: | :--- | :--- | :---: |
| [x] | **Autenticación y jaula (`chroot`)** | Inicia sesión en `/srv/ftp/publico` sin posibilidad de salir hacia otros directorios del sistema. | ![Chroot invitado](images/14-invitado-chroot.PNG) |
| [x] | **Permiso de lectura (Descarga)** | Permite listar el contenido (`ls`) y descargar archivos existentes (`get`) correctamente. | ![Lectura invitado](images/15-invitado-lectura.PNG) |
| [x] | **Restricción de escritura (Bloqueo)** | Al intentar subir un archivo o crear una carpeta, el servidor devuelve error de permiso denegado (`550 Permission denied`). | ![Bloqueo escritura](images/16-invitado-bloqueo-escritura.PNG) |
| [x] | **Restricción de borrado (Bloqueo)** | Al intentar eliminar o renombrar un archivo existente, el servidor bloquea la operación (`550 Permission denied`). | ![Bloqueo borrado](images/17-invitado-bloqueo-borrado.PNG) |
 
---
 
## 4. Observaciones e Incidencias
 
### 4.1. Nombre de usuario equivocado
 
- **Problema:** al ejecutar `useradd` escribimos `ami_web` en lugar de `admin_web`.
- **Solución:** cambiamos el nombre y el directorio personal sin borrar el usuario:
 
```bash
sudo usermod -l admin_web -d /home/admin_web -m ami_web
```
 
### 4.2. El cliente `ftp` no podía guardar las descargas
 
- **Problema:** desde `~/pruebas` la subida funcionaba, pero `get` daba `Can't open: Permission denied`. El comando `!cat` tampoco se ejecutaba.
- **Causa:** el fallo estaba en la máquina cliente, no en el servidor. Lo atribuimos a AppArmor: en las versiones recientes de Ubuntu, su perfil para `ftp` (`tnftp`) solo permite leer en el directorio personal, pero sí escribir en `/tmp`.
- **Solución:** trabajamos desde `/tmp/pruebas` y comprobamos los archivos con `cat` y `md5sum` fuera de la sesión FTP.
 
![Error al descargar](images/18-incidencia-apparmor.PNG)
 
### 4.3. El archivo del invitado estaba vacío
 
- **Problema:** `leeme.txt` se descargaba con 0 bytes, así que no demostraba la lectura.
- **Solución:** lo volvimos a crear en el servidor con contenido y repetimos la prueba:
 
```bash
echo "Archivo publico de prueba" | sudo tee /srv/ftp/publico/leeme.txt
```
 
