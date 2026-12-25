# Laboratorio Local de Ciberseguridad Defensiva (KVM + Wazuh SIEM)

Este repositorio documenta la configuración de mi laboratorio local para practicar redes, análisis de tráfico y monitoreo defensivo (Blue Team / SOC) en un solo equipo con **Arch Linux** (16 GB de RAM).

La idea fue armar un entorno reproducible y aislado donde pueda generar tráfico de reconocimiento o pruebas controladas desde Kali Linux hacia una máquina vulnerable (Metasploitable 2), inspeccionar los paquetes en el puente virtual con `tshark`/Wireshark y centralizar eventos en **Wazuh SIEM 4.9** sobre Docker sin exponer ningún servicio a mi red local.

## Topología del laboratorio

```text
+-------------------------------------------------------------------+
|  Host Arch Linux (KVM / QEMU / libvirt + Docker)                  |
|                                                                   |
|  [Wazuh SIEM 4.9 en Docker]                                       |
|   - Dashboard  : 127.0.0.1:443  (solo acceso local)               |
|   - Indexer    : 127.0.0.1:9200 (solo acceso local)               |
|   - API        : 127.0.0.1:55000                                  |
|   - Syslog/Ag. : 10.10.10.1 (514/udp, 1514/tcp, 1515/tcp)         |
|                                                                   |
|  Puente virtual L2 aislado: virbr1 (10.10.10.1/24, sin NAT)       |
+-----------------------+--------------------------+----------------+
                        |                          |
           +------------+------------+  +----------+----------------+
           | Kali Linux (VM)         |  | Metasploitable 2 (VM)     |
           | eth1: 10.10.10.10/24    |  | eth0: 10.10.10.50/24      |
           | (red aislada)           |  | (sin salida a Internet)   |
           | eth0: NAT opcional      |  |                           |
           +-------------------------+  +---------------------------+
```

## Decisiones de aislamiento y endurecimiento

- **Red L2 sin salida externa:** `network/red-ciberlab.xml` omite `<forward mode='nat'/>`, de modo que el kernel no enruta paquetes de `10.10.10.0/24` hacia la tarjeta Wi-Fi ni Ethernet del host.
- **Reservas DHCP fijas:** `dnsmasq` asigna siempre las mismas IP por dirección MAC (`10.10.10.10` a Kali y `10.10.10.50` a Metasploitable 2), lo que evita estar buscando IPs en cada reinicio.
- **Puertos de administración restringidos a localhost:** en `siem/docker-compose.hardened.yml` los puertos del Dashboard (`443`), Indexer (`9200`) y API (`55000`) se enlazan a `127.0.0.1`. Además se fijó `restart: "no"` para encender el SIEM solo cuando se usa el laboratorio.
- **Permisos mínimos en discos de VM:** para guardar los discos `.qcow2` fuera de `/` sin abrir todo el directorio personal, se usó ACL de solo travesía (`setfacl -m u:libvirt-qemu:x "$HOME"`).

## Estructura del repositorio

```text
.
├── network/
│   └── red-ciberlab.xml            # Definición de la red virtual aislada en libvirt
├── siem/
│   ├── docker-compose.hardened.yml # Stack Wazuh 4.9 single-node con puertos endurecidos
│   └── .env.example                # Plantilla de credenciales (sin secretos reales)
├── docs/
│   ├── troubleshooting-ufw-kvm.md  # Diagnóstico real de bloqueos UFW/nftables y ENOSPC
│   └── network-analysis-notes.md   # Comandos prácticos de nmap y tshark en virbr1
└── scripts/
    └── lab-status.sh               # Verificación rápida de VMs, DHCP y contenedores Wazuh
```

## Puesta en marcha básica

### 1. Crear la red aislada en libvirt

```bash
virsh -c qemu:///system net-define network/red-ciberlab.xml
virsh -c qemu:///system net-start red-ciberlab
virsh -c qemu:///system net-autostart red-ciberlab
```

*(Ajusta las direcciones MAC en `network/red-ciberlab.xml` para que coincidan con las interfaces de tus VMs).*

### 2. Levantar Wazuh SIEM 4.9 (single-node)

Este repositorio guarda únicamente el `docker-compose` modificado y la plantilla de variables. Para generar los certificados TLS iniciales se usa el repositorio oficial `wazuh/wazuh-docker` (`v4.9.0`):

```bash
cp siem/.env.example siem/.env
# Edita siem/.env con tus propias contraseñas antes de iniciar
docker compose -f siem/docker-compose.hardened.yml --env-file siem/.env up -d
```

### 3. Verificar estado del entorno

```bash
./scripts/lab-status.sh
```

## Apuntes técnicos incluidos

- [Diagnóstico de bloqueos UFW/nftables y errores ENOSPC en KVM](docs/troubleshooting-ufw-kvm.md): caso real que tuve que resolver cuando Metasploitable 2 no obtenía IP por DHCP y Kali se pausaba por falta de espacio en `/`.
- [Notas de captura y análisis de tráfico en virbr1](docs/network-analysis-notes.md): filtros útiles con `tshark`, Wireshark y `nmap` para observar escaneos y protocolos en texto plano.

## Notas y siguientes pasos

Este entorno es mi laboratorio personal de estudio mientras me preparo para **CompTIA Security+ (SY0-701)** y busco experiencia en roles junior de **SOC / Blue Team**. Lo próximo que iré sumando aquí son reglas personalizadas de detección en Wazuh y ejercicios documentados de análisis de alertas.
