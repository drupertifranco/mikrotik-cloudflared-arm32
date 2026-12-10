# mikrotik-cloudflared-arm32

Imagen OCI minimalista (`FROM scratch`, ~36 MB) y script de aprovisionamiento para ejecutar **Cloudflare Tunnel (`cloudflared`)** dentro de routers **MikroTik RouterOS v7** con arquitectura **ARM 32-bit** (como el **hEX S `E60iUGS`** o **hEX refresh `E50UG`**), incluso **sin almacenamiento USB externo**.

## Por qué existe este repo

- La imagen oficial `cloudflare/cloudflared:latest` en Docker Hub publica `amd64` y `arm64`, pero no `linux/arm/v7`.
- Cloudflare sí publica el binario oficial `cloudflared-linux-arm` en GitHub Releases.
- Al empaquetarlo en una imagen `FROM scratch` (solo `cloudflared-linux-arm` + `ca-certificates.crt`), el archivo `.tar` pesa **~36 MB** y en ejecución consume **~7 MB de RAM**, cabiendo directo en la NAND interna de 128 MB del `E60iUGS`.

## Requisitos

- RouterOS v7.x con soporte de contenedores (probado en **MikroTik `E60iUGS` / RouterOS `7.24.8` LongTerm**).
- Paquete `container-<version>-arm.npk` instalado (misma versión exacta que `routeros`).
- Contenedores habilitados en `device-mode`:
  ```text
  /system/device-mode/update container=yes
  ```
  *(Requiere confirmación física mediante botón Reset/Mode o corte de energía).*
- Cuenta gratuita de **Cloudflare Zero Trust** (Cloudflare One).

## 1. Compilar la imagen `.tar` (sin QEMU)

El `Dockerfile` usa build multi-stage: descarga el binario y los certificados en `$BUILDPLATFORM` y los copia a `scratch` para `linux/arm/v7`, sin ejecutar binarios ARM durante el build:

```bash
docker buildx build --platform linux/arm/v7 -t mikrotik-cloudflared:arm32v7 --load .
docker save -o mikrotik-cloudflared-arm32v7.tar mikrotik-cloudflared:arm32v7
```

## 2. Configurar Cloudflare Zero Trust

1. En **Networks → Tunnels**, crea un túnel de tipo **Cloudflared** y copia el **Token**.
2. En la pestaña **Private Networks** del túnel, agrega `172.31.250.1/32` (o la subred de gestión que quieras alcanzar).
3. En **Settings → WARP Client → Split Tunnels** (modo `Exclude`), asegúrate de que `172.31.250.1/32` no quede bloqueado por la regla por defecto `172.16.0.0/12` (divide el bloque `172.16.0.0/12` excluyendo todo excepto `172.31.250.1/32`).

## 3. Desplegar en el MikroTik (sin USB, usando `tmpfs`)

Para no duplicar espacio en la NAND durante la extracción del `.tar`, se usa un disco temporal en RAM (`tmpfs`):

1. Crea el `ramdisk` en RouterOS:
   ```text
   /disk/add type=tmpfs tmpfs-max-size=64M slot=ramdisk
   ```
2. Sube `mikrotik-cloudflared-arm32v7.tar` dentro de `ramdisk/` vía WinBox (**Files**) o `scp`.
3. Ejecuta el contenido de `setup-cloudflared.rsc` reemplazando `<CLOUDFLARE_TUNNEL_TOKEN>`.
4. Verifica con `/container/print` hasta que pase de `extracting` a `stopped`, arranca el contenedor y libera la RAM:
   ```text
   /container/start 0
   /disk/remove [find slot=ramdisk]
   ```

## Notas operativas importantes

- **ICMP / Ping:** El runtime de contenedores de RouterOS restringe `ping_group_range` para GID 0, por lo que `cloudflared` deshabilita el proxy ICMP. La conectividad hacia el router funciona sobre **TCP/UDP** (WinBox `8291`, SSH `22`, Webfig `80/443`).
- **Evitar `172.17.0.0/16`:** El script usa `172.31.250.0/24` para no colisionar con el bridge por defecto de Docker (`docker0` = `172.17.0.0/16`) si te conectas desde máquinas con Docker/WSL.
- **Conectividad:** El túnel es 100% saliente vía QUIC/HTTPS. Funciona detrás de CGNAT sin IP pública ni apertura de puertos.
