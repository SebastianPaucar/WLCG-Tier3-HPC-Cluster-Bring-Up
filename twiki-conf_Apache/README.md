# TWiki Configuration Migration

In Apache, the main config `/etc/httpd/conf/httpd.conf` usually contains the line `IncludeOptional conf.d/*.conf`. The file `/etc/httpd/conf.d/twiki.conf` is automatically merged into the **Global Environment** section in `httpd.conf`. At runtime, Apache reads `httpd.conf` to then load `ssl.conf`, `twiki.conf`, `php.conf`, and more configuration files after it sees `IncludeOptional conf.d/*.conf`. All of them become one big `httpd` master configuration file, so `twiki.conf` become part of the server configuration tree.

> `twiki.conf` registers rules inside Apache's internal configuration engine. `twiki.conf` teaches Apache how to handle TWiki requests. `twiki.conf` does not run when loaded, instead it registers rules that Apache uses during request processing. 

Think of Apache like this:

```bash
httpd.conf
   ├── global settings
   ├── includes (*.conf)
   │     ├── ssl.conf
   │     ├── php.conf
   │     └── twiki.conf  (TWiki app wiring)
```

Which corresponds to the **TWiki-Apache** architecture diagram:

![TWiki Conf Architecture](../images/twiki-conf_Apache.png)

So `twiki.conf` acts as a **plug-in** configuration for one application (the TWiki). When loaded via `IncludeOptional conf.d/*.conf`, `twiki.conf` does not execute logic directly but registers configuration directives within Apache’s request processing engine, which participate in multiple phases of the HTTP request lifecycle: URL translation (`ScriptAlias`), environment variable assignment (`BrowserMatchNoCase`, `SetEnvIf`), access control (`Require`), and handler selection (`SetHandler`). During request handling, Apache evaluates these rules sequentially to route incoming requests to TWiki CGI scripts, enforce security policies, and generate dynamic responses.

## `/etc/httpd/conf.d/twiki.conf` Migration

Apache processes requests in two separate layers: **URL space** (what the client requests), and **Filesystem** (where the content actually lives). `twiki.conf` defines URL-to-filesystem mappings using `ScriptAlias` and `Alias`, and enforces access control and execution behavior through `<Directory>` blocks. Let's see it:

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

> `twiki.conf` directly participates in the HTTP request lifecycle by defining how TWiki-related requests are routed, secured, and handled. From the `sed` output we can verify that `<Directory>` controls **security** (`Allow`/`Deny`), **authentication** (`AuthUserFile`, `AuthName`, `AuthType`) and **execution** (`SetHandler cgi-script`, `Options ExecCGI`). `<Directory>` is where real behavior is enforced.

During request processing, Apache first resolves the requested URL to a filesystem path, then applies the corresponding `<Directory>` directives to determine permissions, authentication requirements, and whether the resource should be executed (e.g., as a CGI script). Note that the `thuner-gw`'s TWiki configuration uses legacy Apache `2.2.15` authorization directives. It uses `Order`, `Allow`, `Deny`, relies on `mod_access_compat`, contains environment-based restrictions (`env=blockAccess`) and PHP directives irrelevant to CGI context, lacks explicit authentication enforcement (`Require valid-user`), and includes redundant path separators (`//`). Let's focus on the last one:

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

From `ScriptAlias /do "/home/Downloads/TWiki/twiki//bin"` we identify that `twiki.conf` tells Apache that if request URL starts with `/do`, a mapping to `/home/Downloads/TWiki/twiki//bin` is done. `<Directory>` always works with absolute filesystem paths, never URLs. Note that `<Directory "/home/Downloads/TWiki/twiki//bin">` tells Apache to for files located in it, apply specific rules (`Allow*`, `Deny`, `Auth*` and related permissions).

> `ScriptAlias` answers where is the file, while `<Directory>` answers what is user is allowed to do with it. Both `Script Alias` and `Directory` are needed because Apache separates **Routing** from **Security/Execution**. Without `<Directory>`, Apache would know where the file is but not if it can execute it, if authentication is required, or if access should be denied. Without `ScriptAlias`, Apache would not know how maps to disk.

To perform the Apache syntax migrations to `httpd 2.4.620` (from the `thuner-gw07` machine), the following commands are applied:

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

To verify the upgraded authorization syntax (`Required`-based), path normalizations (`//` to `/`) and access control logic (`Deny from env=blockAccess` to the modern `Require expr %{ENV:blockAccess} != 1`), along with the legacy PHP directive (`php_admin_flag engine`) removed and the enforced authentication directive (`1Require valid-user`) added, let's try the `sed` command again:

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

Now `twiki.conf` is fully `httpd 2.4.620` compliant,  with no `mod_access_compat` dependency, explicit authentication and proper environment-based access control, ready for `thuner-gw07` modern HTTP standards.


## `/TWiki/twiki/lib/LocalSite.cfg` Migration

`LocalSite.cfg` is a Perl configuration file generated by TWiki itself. It contains runtime configuration variables used internally by TWiki. We can think the **Apache-Twiki** system as a two-layer system:

* Apache (HTTP layer):
  * Reads `/etc/httpd/conf/httpd.conf` + `/etc/httpd/conf.d/twiki.conf`
  * Handles HTTTP requests, URL routing (`ScriptAlias`, `Alias`), authentication, and environment variables. 
* TWiki (application layer)
  * Execute via `SetHandler cgi-script` (from `/etc/httpd/conf.d/twiki.conf`)
  * Runs Perl script located in `/home/Downloads/TWiki/twiki/bin`. Inside those scripts `use TWiki;` loads the TWiki configuration, including `require 'LocalSite.cfg';`. This is where `LocalSite.cfg` comes into play.

> `LocalSite.cfg` provides runtime settings: URL generation, paths, authentication settings (application-level), plugins and localizations. The end-to-end workflow is: Client request + Apache receives request and matches a disk path via `ScriptAlias` + Apache applies `<Directory>` rules + Apache excutes TWiki CGI scripts + TWiki Perl scripts start + `LocalSite.cfg` is loaded and provide runtime settings + TWiki generates HTML response + Apache sends response back to client.

> `httpd.conf` = Main Apache Config. `twiki.conf` = Apache Routing + Access. `LocalSite.cfg` = TWiki Application Behavior. `LocalSite.cfg` is a TWiki runtime configuration file. It is loaded by TWiki Perl scripts, not Apache. It affects URL generation, behavior, and logic. It is not part of Apache’s Include/merge system. It becomes active only after Apache hands off execution to TWiki CGI scripts.

`$TWiki::cfg{DefaultUrlHost}` defines the canonical base URL that TWiki uses when it needs to generate absolute URLs. It is used as the authoritative source to build full URLs, since TWiki does not always rely on the incoming HTTP request for this. We can verify `thuner` is attached on it:

```bash
[root@thuner-gw ~]# grep -r "thuner"  /home/Downloads/TWiki/twiki/lib/LocalSite.cfg
$TWiki::cfg{DefaultUrlHost} = 'https://thuner-gw.cpp.ualberta.ca';
```

When migrating to `thuner-gw07` machine, change it to this modern machine hostname is useful for temporary web-testing of the Twiki application before IP and hostname migration:

```bash
[root@thuner-gw07 ~]# sed -i "s/thuner-gw\.cpp\.ualberta\.ca/thuner-gw07.cpp.ualberta.ca/g" /home/Downloads/TWiki/twiki/lib/LocalSite.cfg
[root@thuner-gw07 ~]# grep -r "thuner"  /home/Downloads/TWiki/twiki/lib/LocalSite.cfg
$TWiki::cfg{DefaultUrlHost} = 'https://thuner-gw07.cpp.ualberta.ca';
```

If this update is not done, Twiki would generate wrong URLs. Among all variables in `LocalSite.cfg`, `DefaultUrlHost` is the **Global URL Authority**. It affects every absolute link TWiki generates, redirect targets, and canonical URLs. If misconfigured, users may be redirected to the wrong host, cookies may mismatch domains, potential confusion in authentication flows. It should match the hostname users use in the browser, the DNS name pointing to your server, and the Apache `ServerName`. `DefaultUrlHost` is the only hostname-dependent variable in `LocalSite.cfg`. This one directly controls external identity.

> `DefaultUrlHost` defines how TWiki presents itself to the outside world. `DefaultUrlHost` is the canonical base URL for TWiki. It is used to generate absolute URLs, redirects, and links. That’s why updating it was necessary and correct.

## Set up the configuration

To run this `README.md`, execute as **root**:

```bash
[root@thuner-gw07 twiki-conf_Apache] bash twiki-conf_Apache.sh
```