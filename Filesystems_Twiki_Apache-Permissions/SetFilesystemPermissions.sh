#!/bin/bash

echo "Starting post-restore permissions setup..."

TWIKI_DIR="/home/Downloads/TWiki/twiki"
TLS_KEY="/etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key"

echo "Setting TLS key ownership..."
chown root:root "$TLS_KEY"

echo "Setting base TWiki ownership (root:apache)..."
chown -R root:apache "$TWIKI_DIR"

echo "Setting TWiki writable directories ownership (apache:apache)..."
chown -R apache:apache "$TWIKI_DIR"/{data,pub,working,lib}

echo "Setting execute permissions for TWiki bin scripts..."
chmod 755 "$TWIKI_DIR"/bin/*

echo "Setting secure permissions for working directory..."
chmod -R 770 "$TWIKI_DIR"/working

echo "Post-restore permissions setup completed."
