# Sprung-Container für Docker Desktop (nur compose.desktop.yml, nicht Teil des Laborplatzes)
# Basis ist das Image des Test-Clients (dig, curl, lftp, smbclient). Fehlt es: docker compose --profile test build client
FROM lf9-lab/client:1

RUN apt-get update \
 && apt-get install -y --no-install-recommends openssh-server \
 && rm -rf /var/lib/apt/lists/* \
 && rm -f /etc/ssh/ssh_host_*_key* \
 && mkdir -p /run/sshd \
 && useradd -m -s /bin/bash labor \
 && printf 'PermitRootLogin no\nPasswordAuthentication yes\nAllowUsers labor\nAllowTcpForwarding no\nX11Forwarding no\nPermitTunnel no\n' > /etc/ssh/sshd_config.d/labor.conf

EXPOSE 22
# Host-Schlüssel und Kennwort entstehen erst beim Start, nichts davon liegt im Image
# Der Vorlagenwert CHANGE_ME steht im öffentlichen Repo und wird nicht als Kennwort angenommen
CMD ["sh", "-c", "[ \"$SSH_LABOR_PASSWORD\" != CHANGE_ME ] || { echo 'FEHLER: SSH_LABOR_PASSWORD in .env steht noch auf CHANGE_ME'; exit 1; }; ssh-keygen -A && printf 'labor:%s\n' \"$SSH_LABOR_PASSWORD\" | chpasswd && exec /usr/sbin/sshd -D -e"]
