#!/usr/bin/env bash
# Instala el gemelo digital (SWI-Prolog) en Ubuntu 24.04 y lo deja como servicio systemd en el puerto 8081.
# Uso:  git clone <repo> && cd <repo> && bash deploy/instalar.sh
set -euo pipefail
cd "$(dirname "$0")/.."
DEST=/opt/gemelo
PUERTO=8081

echo "==[1/4] Instalando SWI-Prolog con apt =="
sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y swi-prolog-nox git curl
swipl --version

echo "==[2/4] Pruebas plunit (una o mas por situacion) =="
swipl -g run_tests -t halt tests/reglas_tests.pl

echo "==[3/4] Instalando archivos en $DEST =="
sudo systemctl stop gemelo 2>/dev/null || true
id gemelo >/dev/null 2>&1 || sudo useradd --system --home "$DEST" --shell /usr/sbin/nologin gemelo
sudo rm -rf "$DEST" && sudo mkdir -p "$DEST"
sudo cp -r hechos.pl reglas.pl servidor.pl web tests "$DEST/"
sudo chown -R gemelo:gemelo "$DEST"

echo "==[4/4] Servicio systemd =="
sudo tee /etc/systemd/system/gemelo.service >/dev/null <<UNIT
[Unit]
Description=Gemelo digital de la linea de produccion (#32, SWI-Prolog)
After=network.target

[Service]
User=gemelo
Environment=HOME=$DEST
WorkingDirectory=$DEST
ExecStart=/usr/bin/swipl $DEST/servidor.pl $PUERTO
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now gemelo
sleep 3

TOKEN=$(curl -s -m 2 -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' || true)
IP=$(curl -s -m 2 -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/public-ipv4 || echo "TU_IP_PUBLICA")
echo
echo "LISTO. Abre en tu navegador: http://$IP:$PUERTO"
