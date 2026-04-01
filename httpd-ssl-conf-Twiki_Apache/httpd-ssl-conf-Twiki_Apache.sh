#!/bin/bash

set -euo pipefail

CONF="/etc/httpd/conf.d/ssl.conf"

echo "backup ssl.conf"
cp -p "$CONF" "${CONF}.bak.$(date +%F_%T)"

echo "comment SSLMutex"
sed -i '/^SSLMutex/s/^/#/' "$CONF"

echo "update private key to nopass"
sed -i 's|^SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key|#&|' "$CONF"

grep -q 'SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass' "$CONF" || \
sed -i '/^#SSLCertificateKeyFile /a SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass' "$CONF"

echo "update ServerName"
sed -i 's|^ServerName thuner-gw.cpp.ualberta.ca:443|#&|' "$CONF"

grep -q '^ServerName thuner-gw07.cpp.ualberta.ca:443' "$CONF" || \
sed -i '/^#ServerName /a ServerName thuner-gw07.cpp.ualberta.ca:443' "$CONF"

echo "configtest"
apachectl configtest

echo "restart httpd"
systemctl restart httpd

echo "done"


