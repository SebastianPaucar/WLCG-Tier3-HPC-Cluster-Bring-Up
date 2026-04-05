```bash
[root@thuner-gw ~]# sed -n '/<Directory/,/<\/Directory>/p' /etc/httpd/conf.d/twiki.conf | grep -vE '^\s*(#|$)'
<Directory "/home/Downloads/TWiki/twiki//bin">
    AllowOverride None
    Order Allow,Deny
    Allow from all
    Deny from env=blockAccess
    Options ExecCGI FollowSymLinks
    SetHandler cgi-script
    AuthUserFile /home/Downloads/TWiki/twiki//data/.htpasswd
    AuthName 'Enter your WikiName: (First name and last name, no space, no dots, capitalized, e.g. JohnSmith)'
    AuthType Basic
    ErrorDocument 401 /do/view/TWiki/TWikiRegistration
</Directory>
<Directory "/home/Downloads/TWiki/twiki//pub">
    Options None
    AllowOverride None
    Order Allow,Deny
    Allow from all
    Deny from env=blockAccess
    php_admin_flag engine off
    AddType text/plain .shtml .php .php3 .phtml .phtm .pl .py .cgi
</Directory>
<Directory "/home/Downloads/TWiki/twiki//pub/Trash">
   deny from all
</Directory>
```

```bash
[root@thuner-gw ~]# grep -r "//" /etc/httpd/conf.d/twiki.conf | grep -vE '^\s*(#|$)'
ScriptAlias /do "/home/Downloads/TWiki/twiki//bin"
Alias       /pub/TWiki   "/home/Downloads/TWiki/twiki//pub/TWiki"
Alias       /pub/Sandbox "/home/Downloads/TWiki/twiki//pub/Sandbox"
ScriptAlias /pub         "/home/Downloads/TWiki/twiki//bin/viewfile"
<Directory "/home/Downloads/TWiki/twiki//bin">
    AuthUserFile /home/Downloads/TWiki/twiki//data/.htpasswd
<Directory "/home/Downloads/TWiki/twiki//pub">
<Directory "/home/Downloads/TWiki/twiki//pub/Trash">
```

```bash
[root@thuner-gw07 ~]# sed -i -E '
  /Order Allow,Deny/ {
    N
    /Allow from all/ {
      s/Order Allow,Deny\n\s*Allow from all/Require all granted/
      b
    }
  }
' /etc/httpd/conf.d/twiki.conf
[root@thuner-gw07 ~]# sed -i -E 's/^(\s*)deny from all/\1Require all denied/I' twiki_sl6.conf
[root@thuner-gw07 ~]# sed -i -E '/\/home\/.*\/\// s#//+#/#g' /etc/httpd/conf.d/twiki.conf
[root@thuner-gw07 ~]# sed -i -E 's/^(\s*)Deny from env=blockAccess/\1Require expr %{ENV:blockAccess} != 1/' /etc/httpd/conf.d/twiki.conf
[root@thuner-gw07 ~]# sed -i '/^\s*php_admin_flag engine off/d' /etc/httpd/conf.d/twiki.conf
[root@thuner-gw07 ~]# sed -i -E '/(^\s*)ErrorDocument 401 \/do\/view\/TWiki\/TWikiRegistration/i \1Require valid-user' /etc/httpd/conf.d/twiki.conf
```

```bash
[root@thuner-gw07 ~]# sed -n '/<Directory/,/<\/Directory>/p' /etc/httpd/conf.d/twiki.conf | grep -vE '^\s*(#|$)'
<Directory "/home/Downloads/TWiki/twiki/bin">
    AllowOverride None
    Require all granted
    Require expr %{ENV:blockAccess} != 1
    Options ExecCGI FollowSymLinks
    SetHandler cgi-script
    AuthUserFile /home/Downloads/TWiki/twiki/data/.htpasswd
    AuthName 'Enter your WikiName: (First name and last name, no space, no dots, capitalized, e.g. JohnSmith)'
    AuthType Basic
    Require valid-user
    ErrorDocument 401 /do/view/TWiki/TWikiRegistration
</Directory>
<Directory "/home/Downloads/TWiki/twiki/pub">
    Options None
    AllowOverride None
    Require all granted
    Require expr %{ENV:blockAccess} != 1
    AddType text/plain .shtml .php .php3 .phtml .phtm .pl .py .cgi
</Directory>
<Directory "/home/Downloads/TWiki/twiki/pub/Trash">
    Require all denied
</Directory>
```



```bash
[root@thuner-gw ~]# grep -r "thuner"  /home/Downloads/TWiki/twiki/lib/LocalSite.cfg
$TWiki::cfg{DefaultUrlHost} = 'https://thuner-gw.cpp.ualberta.ca';
```

```bash
[root@thuner-gw ~]# sed -i "s/thuner-gw\.cpp\.ualberta\.ca/thuner-gw07.cpp.ualberta.ca/g" /home/Downloads/TWiki/twiki/lib/LocalSite.cfg
[root@thuner-gw ~]# grep -r "thuner"  /home/Downloads/TWiki/twiki/lib/LocalSite.cfg
$TWiki::cfg{DefaultUrlHost} = 'https://thuner-gw07.cpp.ualberta.ca';
```