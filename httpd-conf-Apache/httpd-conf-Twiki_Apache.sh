#!/bin/bash

CONF="/etc/httpd/conf/httpd.conf"
SSL_CONF="/etc/httpd/conf.d/ssl.conf"
AUTOINDEX_CONF="/etc/httpd/conf.d/autoindex.conf"

TS=$(date +%F_%H%M%S)

echo "Creating backups"

cp "$CONF" "${CONF}.bak.$TS"
cp "$SSL_CONF" "${SSL_CONF}.bak.$TS"
cp "$AUTOINDEX_CONF" "${AUTOINDEX_CONF}.bak.$TS"

echo "Setting KeepAlive On"
sed -i 's/^\s*KeepAlive\s\+Off/KeepAlive On/' "$CONF"

echo "Removing prefork and worker blocks"
sed -i '/<IfModule \(prefork\|worker\)\.c>/,/<\/IfModule>/d' "$CONF"

echo "Removing LoadModule lines"
sed -i '/^\s*LoadModule/d' "$CONF"

echo "Adding IncludeOptional for modules"
sed -i '/Include conf.d\/\*\.conf/i IncludeOptional conf.modules.d/*.conf' "$CONF"

echo "Commenting ssl_module in ssl.conf"
sed -i '/^\s*LoadModule ssl_module/s/^/#/' "$SSL_CONF"

echo "Commenting Alias /icons in autoindex.conf"
sed -i '/^\s*Alias \/icons\//s/^/#/' "$AUTOINDEX_CONF"

echo "Commenting old ServerName"
sed -i 's|^ServerName thuner-gw.cpp.ualberta.ca:80|#&|' "$CONF"

echo "Adding new ServerName"
sed -i '/^#ServerName /a ServerName thuner-gw07.cpp.ualberta.ca:80' "$CONF"

echo "Migrating access control to Apache 2.4 syntax"
sed -i -E '
  /Order allow,deny/ {
    N
    /Allow from all/ {
      s/Order allow,deny\n\s*Allow from all/Require all granted/
      b
    }
    /Deny from all/ {
      s/Order allow,deny\n\s*Deny from all/Require all denied/
      b
    }
  }
  /Order deny,allow/ {
    N
    /Deny from all/ {
      s/Order deny,allow\n\s*Deny from all/Require all denied/
      b
    }
  }
' "$CONF"

echo "Commenting DefaultType"
sed -i '/^\s*DefaultType/s/^/#/' "$CONF"

echo "Done"
echo "Backups saved with suffix .bak.$TS"
