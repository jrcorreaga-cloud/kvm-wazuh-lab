# Notas de análisis de red en `virbr1`

Comandos básicos que uso en el laboratorio para observar tráfico desde el host Arch Linux sin necesidad de instalar sniffers dentro de las VMs. Como todo el tráfico de `10.10.10.0/24` cruza el puente L2 `virbr1`, el host puede capturarlo directamente.

## 1. Verificar conectividad y concesiones DHCP

```bash
virsh -c qemu:///system list --all
virsh -c qemu:///system net-dhcp-leases red-ciberlab
```

## 2. Captura de tráfico para análisis posterior en Wireshark

Guardar una captura corta en `.pcap` mientras se corre un escaneo o una prueba desde Kali (`10.10.10.10`) hacia Metasploitable 2 (`10.10.10.50`):

```bash
sudo tshark -i virbr1 -w captura_lab.pcap
```

Resumen rápido de la captura sin abrir la interfaz gráfica:

```bash
capinfos captura_lab.pcap
tshark -r captura_lab.pcap -q -z io,phs
```

## 3. Filtros útiles en `tshark` / Wireshark

- **Verificar proceso DHCP (DORA):**
  ```bash
  tshark -i virbr1 -Y "bootp || dhcp"
  ```
- **Detectar escaneos SYN de Nmap (`nmap -sS` / `nmap -sV 10.10.10.50`):**
  ```bash
  tshark -r captura_lab.pcap -Y "tcp.flags.syn==1 && tcp.flags.ack==0" \
    -T fields -e ip.src -e ip.dst -e tcp.dstport | head -n 30
  ```
- **Observar tráfico en texto plano dentro del laboratorio (HTTP, FTP, Telnet):**
  ```bash
  tshark -i virbr1 -Y "http.request || ftp || telnet"
  ```

## 4. Comprobar alertas y logs del stack Wazuh

```bash
# Estado de los contenedores del SIEM
docker ps --filter "name=wazuh"

# Verificar que los puertos administrativos escuchen solo en 127.0.0.1
ss -tulpn | grep -E ":(443|9200|55000|1514|514)\b"
```
