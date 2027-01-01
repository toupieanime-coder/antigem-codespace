
#!/usr/bin/env bash
set -e

sudo apt-get update
sudo apt-get install -y openssh-server supervisor curl

sudo curl -fsSL \
  https://github.com/vi/websocat/releases/latest/download/websocat.x86_64-unknown-linux-musl \
  -o /usr/local/bin/websocat

sudo chmod +x /usr/local/bin/websocat

sudo mkdir -p /run/sshd
sudo ssh-keygen -A

sudo mkdir -p /home/codespace/.ssh

curl -fsSL \
  https://raw.githubusercontent.com/toupieanime-coder/antigem-cloud/main/antigem-public-key.txt \
  -o /tmp/antigem-public-key.txt

sudo install -m 600 -o codespace -g codespace \
  /tmp/antigem-public-key.txt \
  /home/codespace/.ssh/authorized_keys

sudo chown codespace:codespace /home/codespace/.ssh
sudo chmod 700 /home/codespace/.ssh

sudo tee /etc/supervisor/conf.d/antigem.conf >/dev/null <<'EOF'
[program:antigem-ssh]
command=/usr/sbin/sshd -D -e
autostart=true
autorestart=true
priority=10

[program:antigem-websocket]
command=/usr/local/bin/websocat -b -E ws-l:0.0.0.0:8080 tcp:127.0.0.1:2222
autostart=true
autorestart=true
priority=20
EOF

sudo service supervisor start
sudo supervisorctl reread
sudo supervisorctl update
