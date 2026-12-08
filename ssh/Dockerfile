# Sprung-Container für Docker Desktop (nur compose.desktop.yml, nicht Teil des Laborplatzes)
# Basis ist das Image des Test-Clients (dig, curl, lftp, smbclient). Fehlt es: docker compose --profile test build client
FROM lf9-lab/client:1

RUN apt-get update \
 && apt-get install -y --no-install-recommends openssh-server \
 && rm -rf /var/lib/apt/lists/* \
 && rm -f /etc/ssh/ssh_host_*_key* \
 && mkdir -p /run/sshd \
 && useradd -m -s /bin/bash labor \
 && printf 'PermitRootLogin no\nPasswordAuthentication yes\nAllowUsers labor\n' > /etc/ssh/sshd_config.d/labor.conf

EXPOSE 22
# Host-Schlüssel und Kennwort entstehen erst beim Start, nichts davon liegt im Image
CMD ["sh", "-c", "ssh-keygen -A && echo \"labor:$SSH_LABOR_PASSWORD\" | chpasswd && exec /usr/sbin/sshd -D -e"]
