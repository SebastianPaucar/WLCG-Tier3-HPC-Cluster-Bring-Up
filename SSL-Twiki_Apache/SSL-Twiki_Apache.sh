#!/bin/bash

KEY_IN="/etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key"
KEY_OUT="/etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass"

echo "Removing passphrase from private key"
openssl rsa -in "$KEY_IN" -out "$KEY_OUT"

echo "Setting restrictive permissions"
chmod 600 "$KEY_OUT"
chown root:root "$KEY_OUT"

echo "Restoring SELinux context"
restorecon -v "$KEY_OUT"

echo "Verifying file context and permissions"
ls -lZ "$KEY_OUT"

echo "Restarting Apache"
systemctl restart httpd

echo "Done"
