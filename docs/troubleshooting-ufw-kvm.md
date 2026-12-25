# Diagnóstico de fallos reales en KVM + UFW sobre Arch Linux

Al levantar el laboratorio aparecieron dos problemas que bloqueaban por completo el arranque y la red de las máquinas virtuales. Dejo aquí el proceso de diagnóstico paso a paso porque es un buen ejemplo de cómo correlacionar logs del sistema, tráfico de red y reglas de firewall.

---

## Caso 1: Las VMs no recibían IP por DHCP en `virbr1`

### Síntoma
Metasploitable 2 arrancaba sin dirección IP en `eth0`, a pesar de que la red `red-ciberlab` estaba activa y `dnsmasq` escuchaba en `10.10.10.1:67`.

### Evidencia recolectada
1. Dentro de la VM, `/var/log/syslog` mostraba peticiones salientes continuas:
   `DHCPDISCOVER on eth0 to 255.255.255.255 port 67`
2. Desde el host, `tshark -i virbr1 -Y "bootp"` confirmó que los paquetes broadcast sí llegaban al puente virtual, pero `dnsmasq` no emitía ningún `DHCPOFFER`.
3. Al revisar los logs del kernel en el host:
   ```bash
   journalctl -k | grep -i UFW
   ```
   apareció el bloqueo exacto:
   ```text
   [UFW BLOCK] IN=virbr1 OUT= SRC=0.0.0.0 DST=255.255.255.255 PROTO=UDP SPT=68 DPT=67
   ```

### Causa raíz
`libvirt` crea sus propias reglas en una tabla dedicada de `nftables` (`table ip libvirt_network`), pero en Netfilter un paquete entrante debe superar **todas** las tablas conectadas al hook `INPUT`. Con `ufw` activo y política por defecto `DROP`, las reglas base de UFW permiten DHCP cliente (`SPT=67 -> DPT=68`) pero bloquean peticiones hacia un servidor DHCP local (`SPT=68 -> DPT=67`). El paquete moría antes de llegar al socket de `dnsmasq`.

### Solución aplicada
Permitir explícitamente el tráfico sobre la interfaz aislada `virbr1` (y la interfaz NAT `virbr0` cuando Kali necesita actualizar paquetes):

```bash
sudo ufw allow in on virbr1
sudo ufw allow out on virbr1
sudo ufw route allow in on virbr1 out on virbr1
```

Tras recargar UFW, ambas VMs obtuvieron sus reservas estáticas (`10.10.10.10` y `10.10.10.50`) en el primer ciclo DORA.

---

## Caso 2: Kali Linux congelada en `paused (I/O error)` y permisos en `$HOME`

### Síntoma
Al almacenar las imágenes `kali.qcow2` (16 GB) y `metasploitable2.qcow2` (1.8 GB) dentro de `/var/lib/libvirt/images/`, la partición raíz `/` llegó al 100 % de uso (0 bytes libres). Al iniciar Kali, QEMU recibía `ENOSPC` al escribir y pausaba la máquina.

Al mover los discos a `$HOME/ciberlab/`, `libvirt` arrojó `Permission denied` para el usuario del hipervisor (`libvirt-qemu`).

### Causa raíz
En Arch Linux el directorio personal tiene permisos `700` (`drwx------`), lo que impide que `libvirt-qemu` atraviese la ruta hasta el subdirectorio de discos.

### Solución aplicada (privilegio mínimo)
En vez de relajar los permisos globales de `$HOME` con `chmod 755`, se concedió únicamente permiso de travesía (`x`, sin listado ni lectura de archivos personales) al usuario `libvirt-qemu`:

```bash
setfacl -m u:libvirt-qemu:x "$HOME"
```

Con esto se migraron los discos `.qcow2` fuera de `/` recuperando unos 17 GB libres en la partición raíz y manteniendo el aislamiento de permisos del usuario.
