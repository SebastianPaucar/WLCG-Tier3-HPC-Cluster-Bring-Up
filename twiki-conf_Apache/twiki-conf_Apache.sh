#!/bin/bash

TWIKI_CONF="/etc/httpd/conf.d/twiki.conf"
LOCAL_SITE_CFG="/home/Downloads/TWiki/twiki/lib/LocalSite.cfg"

TS=$(date +%F_%H%M%S)

echo "Creating backups"

cp "$TWIKI_CONF" "${TWIKI_CONF}.bak.$TS"
cp "$LOCAL_SITE_CFG" "${LOCAL_SITE_CFG}.bak.$TS"

echo "Converting Apache 2.2 access control to 2.4 (Require all granted)"
sed -i -E '
  /Order Allow,Deny/ {
    N
    /Allow from all/ {
      s/Order Allow,Deny\n\s*Allow from all/Require all granted/
      b
    }
  }
' "$TWIKI_CONF"

echo "Converting deny from all to Require all denied"
sed -i -E 's/^(\s*)deny from all/\1Require all denied/I' "$TWIKI_CONF"

echo "Normalizing double slashes in /home paths"
sed -i -E '/\/home\/.*\/\// s#//+#/#g' "$TWIKI_CONF"

echo "Converting env-based deny rule to Require expr"
sed -i -E 's/^(\s*)Deny from env=blockAccess/\1Require expr %{ENV:blockAccess} != 1/' "$TWIKI_CONF"

echo "Removing php_admin_flag engine off"
sed -i '/^\s*php_admin_flag engine off/d' "$TWIKI_CONF"

echo "Adding Require valid-user before ErrorDocument 401"
sed -i -E '/(^\s*)ErrorDocument 401 \/do\/view\/TWiki\/TWikiRegistration/i \1Require valid-user' "$TWIKI_CONF"

echo "Updating DefaultUrlHost in LocalSite.cfg"
sed -i "s/thuner-gw\.cpp\.ualberta\.ca/thuner-gw07.cpp.ualberta.ca/g" "$LOCAL_SITE_CFG"

echo "Verifying hostname update"
grep -r "thuner" "$LOCAL_SITE_CFG"

echo "Done"
echo "Backups saved with suffix .bak.$TS"
