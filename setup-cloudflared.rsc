# ==============================================================================
# MikroTik RouterOS v7 (ARM32 / E60iUGS) - Cloudflare Zero Trust (sin USB)
# ==============================================================================
# PRERREQUISITOS:
# 1. Instalar container-<version>-arm.npk (misma version que routeros) y reiniciar.
# 2. Habilitar contenedores (requiere confirmacion fisica: Reset/Mode o cold reboot):
#    /system/device-mode/update container=yes
# 3. Crear RAM disk temporal para extraer sin duplicar uso en NAND:
#    /disk/add type=tmpfs tmpfs-max-size=64M slot=ramdisk
# 4. Subir mikrotik-cloudflared-arm32v7.tar (36 MB) dentro de ramdisk/ via WinBox Files o SCP.
# 5. Reemplazar <CLOUDFLARE_TUNNEL_TOKEN> antes de ejecutar.
# Nota: Se usa 172.31.250.0/24 para evitar colisiones con docker0 (172.17.0.0/16).
# ==============================================================================

# --- 1. Interfaz VETH para el contenedor ---
/interface/veth/add name=veth-cloudflared address=172.31.250.2/24 gateway=172.31.250.1
/ip/address/add address=172.31.250.1/24 interface=veth-cloudflared comment="Gateway contenedor cloudflared"

# --- 2. NAT saliente para alcanzar Cloudflare Edge ---
/ip/firewall/nat/add chain=srcnat src-address=172.31.250.0/24 out-interface-list=WAN action=masquerade comment="NAT contenedor cloudflared"

# --- 3. Permitir gestion desde el contenedor hacia el propio router ---
/ip/firewall/filter/add chain=input in-interface=veth-cloudflared action=accept place-before=0 comment="Permitir gestion via Cloudflare Tunnel"

# --- 4. Crear contenedor en NAND extrayendo desde ramdisk ---
/container/add file=ramdisk/mikrotik-cloudflared-arm32v7.tar \
    interface=veth-cloudflared \
    root-dir=containers/cloudflared \
    logging=yes \
    start-on-boot=yes \
    cmd="tunnel --no-autoupdate run --token <CLOUDFLARE_TUNNEL_TOKEN>"

# --- 5. Post-extraccion ---
# Esperar a que /container/print muestre status=stopped y luego ejecutar:
# /container/start 0
# /disk/remove [find slot=ramdisk]
