#!/bin/bash

TWIKI_PATH="/home/Downloads/TWiki"
TLS_PRIVATE="/etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key"
TLS_CERT="/etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt"
TLS_INTERMEDIATE="/etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt"

echo "Configuring SELinux contexts for SSL certificates"

semanage fcontext -a -t cert_t "$TLS_PRIVATE"
semanage fcontext -a -t cert_t "$TLS_CERT"
semanage fcontext -a -t cert_t "$TLS_INTERMEDIATE"

echo "Applying contexts to SSL certificate files"

restorecon -v "$TLS_PRIVATE"
restorecon -v "$TLS_CERT"
restorecon -v "$TLS_INTERMEDIATE"

echo "Configuring SELinux contexts for TWiki"

semanage fcontext -a -t httpd_sys_script_exec_t "$TWIKI_PATH/twiki/bin(/.*)?"
semanage fcontext -a -t httpd_sys_content_t "$TWIKI_PATH/twiki(/.*)?"
semanage fcontext -a -t httpd_sys_rw_content_t "$TWIKI_PATH/twiki/{data,pub,working,lib}(/.*)?"

echo "Applying contexts to TWiki directories"

restorecon -Rv /home/
restorecon -Rv /home/Downloads/

echo "Fixing TWiki root directory context"

semanage fcontext -a -t httpd_sys_content_t "$TWIKI_PATH"
restorecon -v "$TWIKI_PATH"

echo "Configuring SELinux booleans for httpd"

setsebool -P httpd_enable_homedirs on
setsebool -P httpd_enable_cgi on

echo "Verifying SELinux booleans"

getsebool httpd_enable_homedirs httpd_enable_cgi

echo "Switching SELinux to enforcing mode"

setenforce 1

echo "Current SELinux mode:"
getenforce

echo "SELinux configuration completed"
