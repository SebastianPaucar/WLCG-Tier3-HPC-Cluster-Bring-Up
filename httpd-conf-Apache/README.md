# `/etc/httpd/conf/httpd.conf` Configuration Architecture (Apache)

The `httpd.conf` file is the **main configuration entry point** of the Apache web server. It defines the global behavior of the web server and orchestrates how incoming HTTP/HTTPS requests are processed. `httpd` is written is **Apache configuration syntax** (not Perl nor Bash). Since the `thuner-gw`SL6 machine has an older `httpd` version (`2.2.15`) than the `thuner-gw07` AL9 machine (`2.4.620`), `httpd.conf` acts primarily as:

* A **core configuration layer**
* An orchestrator of `includes` (e.g., `conf.d/*.conf`, `conf.d.modules/*.conf`)
* A place for **global directives** (networking, logging, security, document roots)

This is the overall low-level system HTTP architecture of the ATLAS-Alberta web server:

![httpd-conf Architecture](../images/httpd-conf_Architecture.png)

When a client sends a request:

```bash
Client - TCP (port 80/443) - Apache - Response
```

`httpd` participates in this workflow by:

* **Connection Handling:** `Listen 80`. It defines which ports Apache binds to.
* **Module System Initialization:** `IncludeOptional` and `Include` lines load runtime capabiities (SSL, rewrite, proxy, twiki, etc.).
* **Request Routing (URL-Filesystem):** `DocumentRoot` defines the base filesystem mapping. `Alias` and `ScriptAlias` override specific URL paths. `Alias` overrides `DocumentRoot` mapping and `ScriptAlias` (executable routing) marks content as executable (CGI). `RewriteEngine` modifies the request **before final mapping** (HTTP redireectos to HTTPS).
* **Access Control:** `<Directory>` blocks enforce access control and execution policies. It also controls features (indexes and symlinks) and whether `.htaccess` is allowed.
* **Request Processing Features:** `mod_rewrite` rules (HTTP to HTTPS). MIME types, handlers, CGI execution. It can modify incoming requests before final resolution.
* **Logging:** `ErrorLog`, `CustomLog`, `LogFormat`.

> In general, `httpd.conf` has 3 sections: Global Environment, Main Server, Virtual Hosts

## Global Environment

The Global Environment defines process-level behavior such as module loading, threading model (MPM), and network bindings (`Listen`). It is the process-level configuration (pre-request phase). It defines how Apache **starts, runs and listens** before any request exists. **This section is evaluated once at startup, not per request**. It also defines:

* How many processes/threads exist
* What ports are open
* What modules are available (e.g., `mod_rewrite`, `mod_ssl`)

Verifying the Multi-Processing Module (MPM):

```bash
[root@thuner-gw07 ~]# apachectl -V | grep MPM
[Fri Apr 03 13:43:34.421060 2026] [so:warn] [pid 357729:tid 357729] AH01574: module ssl_module is already loaded, skipping
Server MPM:     event
```

This confirms thata Apache is running with the `event` MPM concurrency model (the `AH01574` warning just means Apache tried to load `mod_ssl` more than once, so it detected a duplication), which provides an asynchronous, non-blocking and event-driven architecture optimized for handling persistent connections efficiently. This is desgined to handle keep-alive connections efficiently. The `thuner-gw`'s `httpd.conf` file currently sets:

```bash
[root@thuner-gw ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E "KeepAlive"
KeepAlive Off
MaxKeepAliveRequests 100
KeepAliveTimeout 15
```

But modern Apache expects it `On` (old systems disbled `KeepAlive`). `event MPM` is optimized for keep-alive. So let's do: 

```bash
[root@thuner-gw07 ~]# sed -i 's/^\s*KeepAlive\s\+Off/KeepAlive On/' /etc/httpd/conf/httpd.conf
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E "KeepAlive"
KeepAlive On
MaxKeepAliveRequests 100
KeepAliveTimeout 15
```

This allows **multiple HTTP requests over a single TCP connection** (`KeepAlive = Off` induces new TCP connection per request, what means higer latency and more CPU usage for TCP + TLS), which is worse for browsers and HTTPS). `KeepAlive = On` reuses connection, loads page faster, lowers CPU usage per request, which is essential for HTTPS and modern browsers (parallel asset loading). Since we are forcing HTTP to HTTPS redirection for every client and TLS handshake is expensive, with `KeepAlive = Off` we were forcing multiple TLS handshakes per page. Set it up `On` is critical for performance, scalability and proper use of event MPM.

> Older systems (`thuner-gw`, prefork MPM) think each connection = one process, which would mean `KeepAlive` is a wasted process, so they disabled it. Modern systems (`thuner-gw07`) think: event MPM - async handling - no problem.

> `KeepAlive` was enabled to align with the event MPM architecture. Unlike legacy prefork configurations where persistent connections could exhaust process resources, the event MPM efficiently handles idle connections. Enabling `KeepAlive` significantly reduces TCP and TLS handshake overhead, improving performance for HTTPS traffic and modern browser workloads.

There are still some legacy MPM (`prefork` and `worker`) blocks in `httpd.conf:`

```bash
[root@thuner-gw ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E -A7 '<IfModule (prefork|worker)\.c>'
<IfModule prefork.c>
StartServers       8
MinSpareServers    5
MaxSpareServers   20
ServerLimit      256
MaxClients       256
MaxRequestsPerChild  4000
</IfModule>
--
<IfModule worker.c>
StartServers         2
MaxClients         150
MinSpareThreads     25
MaxSpareThreads     75
ThreadsPerChild     25
MaxRequestsPerChild  0
</IfModule>
```

Even though of that, Apache is actually running with event MPM, as defined in the module configuration directory. Those legacy configuration are not active at runtime. The system is already operating with a modern event-driven architecture (event MPM), meaning that performance improvements can be achieved primarily through configuration cleanup and alignment. So we can remove these `prefork` and `worker` legacy directives:

```bash
[root@thuner-gw07 ~]# sed -i '/<IfModule \(prefork\|worker\)\.c>/,/<\/IfModule>/d' /etc/httpd/conf/httpd.conf
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E -A7 '<IfModule (prefork|worker)\.c>'
```

On another note, the `thuner-gw`'s `httpd.conf` used `LoadModule` directives to load a large number of Apache modules. This reflects a legacy configuration practice for SL and CentOS Apache systems:

```bash
[root@thuner-gw ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E 'LoadModule'
LoadModule auth_basic_module modules/mod_auth_basic.so
LoadModule auth_digest_module modules/mod_auth_digest.so
LoadModule authn_file_module modules/mod_authn_file.so
LoadModule authn_alias_module modules/mod_authn_alias.so
LoadModule authn_anon_module modules/mod_authn_anon.so
LoadModule authn_dbm_module modules/mod_authn_dbm.so
LoadModule authn_default_module modules/mod_authn_default.so
LoadModule authz_host_module modules/mod_authz_host.so
LoadModule authz_user_module modules/mod_authz_user.so
LoadModule authz_owner_module modules/mod_authz_owner.so
LoadModule authz_groupfile_module modules/mod_authz_groupfile.so
LoadModule authz_dbm_module modules/mod_authz_dbm.so
LoadModule authz_default_module modules/mod_authz_default.so
LoadModule ldap_module modules/mod_ldap.so
LoadModule authnz_ldap_module modules/mod_authnz_ldap.so
LoadModule include_module modules/mod_include.so
LoadModule log_config_module modules/mod_log_config.so
LoadModule logio_module modules/mod_logio.so
LoadModule env_module modules/mod_env.so
LoadModule ext_filter_module modules/mod_ext_filter.so
LoadModule mime_magic_module modules/mod_mime_magic.so
LoadModule expires_module modules/mod_expires.so
LoadModule deflate_module modules/mod_deflate.so
LoadModule headers_module modules/mod_headers.so
LoadModule usertrack_module modules/mod_usertrack.so
LoadModule setenvif_module modules/mod_setenvif.so
LoadModule mime_module modules/mod_mime.so
LoadModule dav_module modules/mod_dav.so
LoadModule status_module modules/mod_status.so
LoadModule autoindex_module modules/mod_autoindex.so
LoadModule info_module modules/mod_info.so
LoadModule dav_fs_module modules/mod_dav_fs.so
LoadModule vhost_alias_module modules/mod_vhost_alias.so
LoadModule negotiation_module modules/mod_negotiation.so
LoadModule dir_module modules/mod_dir.so
LoadModule actions_module modules/mod_actions.so
LoadModule speling_module modules/mod_speling.so
LoadModule userdir_module modules/mod_userdir.so
LoadModule alias_module modules/mod_alias.so
LoadModule substitute_module modules/mod_substitute.so
LoadModule rewrite_module modules/mod_rewrite.so
LoadModule proxy_module modules/mod_proxy.so
LoadModule proxy_balancer_module modules/mod_proxy_balancer.so
LoadModule proxy_ftp_module modules/mod_proxy_ftp.so
LoadModule proxy_http_module modules/mod_proxy_http.so
LoadModule proxy_ajp_module modules/mod_proxy_ajp.so
LoadModule proxy_connect_module modules/mod_proxy_connect.so
LoadModule cache_module modules/mod_cache.so
LoadModule suexec_module modules/mod_suexec.so
LoadModule disk_cache_module modules/mod_disk_cache.so
LoadModule cgi_module modules/mod_cgi.so
LoadModule version_module modules/mod_version.so
```

Let's migrate from that monotholic module loading to a modular package-managed loading. All `LoadModule` directives must be removed from `httpd.conf`:

```bash
[root@thuner-gw07 ~]# sed -i '/^\s*LoadModule/d' /etc/httpd/conf/httpd.conf
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E 'LoadModule'
```

This transtions to a structured, distribution-aligned mechanism. We can see what is already done in this regard:

```bash
[root@thuner-gw ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep 'Include' | grep 'conf'
Include conf.d/*.conf
```

Modern Apache deployments (e.g., Almalinux/RHEL-based systems) manage modules through discrete configuration files under `conf.modules.d/`. This modular approach separates concerns between core configuration and module loading, prevents duplication and conflicts by avoiding multiple `LoadModule` lines, and aligns with package-managed defaults and system updated. Let's add it:

```bash
[root@thuner-gw07 ~]# sed -i '/Include conf.d\/\*\.conf/i IncludeOptional conf.modules.d/*.conf' /etc/httpd/conf/httpd.conf
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep 'Include' | grep 'conf'
IncludeOptional conf.modules.d/*.conf
Include conf.d/*.conf
```

Module loading was migrated from a legacy monolithic model in `httpd.conf` to the standard modular mechanism (`conf.modules.d`), improving maintainability without altering runtime behavior. Checking the Apache syntax:

```bash
[root@thuner-gw07 ~]# apachectl -t
[Fri Apr 03 13:56:28.409882 2026] [so:warn] [pid 357807:tid 357807] AH01574: module ssl_module is already loaded, skipping
[Fri Apr 03 13:56:28.415447 2026] [core:warn] [pid 357807:tid 357807] AH00117: Ignoring deprecated use of DefaultType in line 456 of /etc/httpd/conf/httpd.conf.
[Fri Apr 03 13:56:28.415478 2026] [alias:warn] [pid 357807:tid 357807] AH00671: The Alias directive in /etc/httpd/conf/httpd.conf at line 571 will probably never match because it overlaps an earlier Alias.
Syntax OK
```

`Syntax OK` means the configuration is valid and Apache can start. There is still the duplicate SSL module warning. Let's confirm it:

```bash
[root@thuner-gw07 ~]# grep -R "ssl_module" /etc/httpd
/etc/httpd/conf.d/ssl.conf:LoadModule ssl_module modules/mod_ssl.so
/etc/httpd/conf.modules.d/00-ssl.conf:LoadModule ssl_module modules/mod_ssl.so
```

`mod_ssl` was being loaded twice. Disable the duplicate load in `ssl.conf` and keep the canonical one in `conf.modules.d/00-ssl.conf` is enough to mitigate the warning:

```bash
[root@thuner-gw07 ~]# sed -i '/^\s*LoadModule ssl_module/s/^/#/' /etc/httpd/conf.d/ssl.conf
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf.d/ssl.conf | grep -E 'LoadModule ssl_module'
```

Now a single source of truth for module loading is enforced. Now let's focus on the `AH00671: The Alias directive in /etc/httpd/conf/httpd.conf at line 571 will probably never match because it overlaps an earlier Alias` warning:

```bash
[root@thuner-gw07 ~]# sed -n '571p' /etc/httpd/conf/httpd.conf
Alias /icons/ "/var/www/icons/"
[root@thuner-gw07 ~]# grep -R "Alias /icons/" /etc/httpd/
/etc/httpd/conf.d/autoindex.conf:Alias /icons/ "/usr/share/httpd/icons/"
/etc/httpd/conf/httpd.conf:Alias /icons/ "/var/www/icons/"
```

This `Alias` overlap warning means there are two `Alias` directives and one shadows the other, so one mapping is effectively dead/unreachable. We see multiple `Alias /icons/` definitions existed. Apache uses the first match and the later one is ignored. Let's remove the conflicting `Alias`, ensuring only one mapping reamins active:

```bash
[root@thuner-gw07 ~]# sed -i '/^\s*Alias \/icons\//s/^/#/' /etc/httpd/conf.d/autoindex.conf
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf.d/autoindex.conf | grep -E 'Alias /icons/'
```

Check Apache syntax again:

```bash
[root@thuner-gw07 ~]# apachectl -t
[Fri Apr 03 13:56:28.415447 2026] [core:warn] [pid 357807:tid 357807] AH00117: Ignoring deprecated use of DefaultType in line 456 of /etc/httpd/conf/httpd.conf.
Syntax OK
```

The configuration is syntactically valid, but validation exposed legacy artifacts and redundancy, which were systematically cleaned to achieve a consistent and modern Apache setup. Adressing this issues improves configuration clarity, eliminates ambiguity, and aligns the system with modern `httpd 2.4` best practices without altering runtime behavior.

> Global Environment = Apache Kernel or runtime layer

## Main Server (Default Server)

The Main Server configuration defines the default request-processing behavior for unmatched requests and provides inherited defaults for all virtual hosts. It is the fallback HTTP server configuration. This is **the base request-processing context** use when no `<VirtualHost>` matches or as **default values inherited by all `VirtualHost`**. **This section defines the default request processing pipeline** and acts as a template inherited by all `VirutalHost` blocks.

> The Main Server (port `80`) is not longer the Web Server, it is just an **entry point and redirect layer**. HTTP (`80`) = redirect only. HTTPS (`443`) = real application.

The `thuner-gw`'s `httpd.conf` file points to its own canonical server hostname (`thuner-gw.cpp.ualberta.ca`):

```bash
[root@thuner-gw ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E 'ServerName'
ServerName thuner-gw.cpp.ualberta.ca:80
```

Before IP and hostname migration on `thuner-gw07`, we can effectively disable the old hostname and introduce a new canonical identity that references `thuner-gw07`:

```bash
[root@thuner-gw07 ~]# sed -i 's|^ServerName thuner-gw.cpp.ualberta.ca:80|#&|' /etc/httpd/conf/httpd.conf
[root@thuner-gw07 ~]# sed -i '/^#ServerName /a ServerName thuner-gw07.cpp.ualberta.ca:80' /etc/httpd/conf/httpd.conf
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E 'ServerName'
ServerName thuner-gw07.cpp.ualberta.ca:80
```

This modification is just temporary. `<Directory>` and `<Files>` blocks are part of the **filesystem authorization + behavior layer**.

> Inside `<Directory>` you define access control (`Require`), `.htaccess` behavior `AllowOverride`, features (`Options`) and execution permissions. `<Directory>` works on **real disk paths, not URLs**.

> `<Files>` applies rules to specific files (by name or regex). `<Files>` is filename-based filtering on top of directory rules.

> `<Directory>` and `<Files>` refine behavior. Think of it like: **Main Server = Start Apache + Listen here + Load Modules**. `<Directory>/<Files>` is what is allowed to happen on the filesystem.

Let's modify this authorization layer of Apache's request pipeline. It is good to note that:

```bash
[root@thuner-gw ~]# sed -n -E '/<(Directory|Files)/,/<\/(Directory|Files)>/p' /etc/httpd/conf/httpd.conf | grep -vE '^\s*#'
<Directory />
    Options FollowSymLinks
    AllowOverride None
</Directory>
<Directory "/var/www/html">

    Options Indexes FollowSymLinks

    AllowOverride All

    Order allow,deny
    Allow from all

</Directory>
<Directory /hepusers/*/public_html>
    AllowOverride FileInfo AuthConfig Limit
    Options MultiViews Indexes SymLinksIfOwnerMatch IncludesNoExec
    <Limit GET POST OPTIONS>
        Order allow,deny
        Allow from all
    </Limit>
    <LimitExcept GET POST OPTIONS>
        Order deny,allow
        Deny from all
    </LimitExcept>
</Directory>
<Files ~ "^\.ht">
    Order allow,deny
    Deny from all
</Files>
<Directory "/var/www/icons">
    Options Indexes MultiViews
    AllowOverride None
    Order allow,deny
    Allow from all
</Directory>
<Directory "/var/www/cgi-bin">
    AllowOverride None
    Options None
    Order allow,deny
    Allow from all
</Directory>
    <Directory "/var/www/error">
        AllowOverride None
        Options IncludesNoExec
        AddOutputFilter Includes html
        AddHandler type-map var
        Order allow,deny
        Allow from all
        LanguagePriority en es de fr
        ForceLanguagePriority Prefer Fallback
    </Directory>
```

We need to convert the `thuner-gw`'s native `httpd 2.2.15` Apache syntax into the proper `2.4.620` `thuner-gw07`'s Apache syntax. Let's do it:

```bash
[root@thuner-gw07 ~]# sed -i -E '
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
' /etc/httpd/conf/httpd.conf
```

This is exactly the required migration from `mod_access_compat` to `mod_authz_core`.

```bash
[root@thuner-gw07 ~]# sed -n -E '/<(Directory|Files)/,/<\/(Directory|Files)>/p' /etc/httpd/conf/httpd.conf | grep -vE '^\s*#'
<Directory />
    Options FollowSymLinks
    AllowOverride None
</Directory>
<Directory "/var/www/html">

    Options Indexes FollowSymLinks

    AllowOverride All

    Require all granted

</Directory>
<Directory /hepusers/*/public_html>
    AllowOverride FileInfo AuthConfig Limit
    Options MultiViews Indexes SymLinksIfOwnerMatch IncludesNoExec
    <Limit GET POST OPTIONS>
        Require all granted
    </Limit>
    <LimitExcept GET POST OPTIONS>
        Require all denied
    </LimitExcept>
</Directory>
<Files ~ "^\.ht">
   Require all denied
</Files>
<Directory "/var/www/icons">
    Options Indexes MultiViews
    AllowOverride None
    Require all granted
</Directory>
<Directory "/var/www/cgi-bin">
    AllowOverride None
    Options None
    Require all granted
</Directory>
    <Directory "/var/www/error">
        AllowOverride None
        Options IncludesNoExec
        AddOutputFilter Includes html
        AddHandler type-map var
        Require all granted
        LanguagePriority en es de fr
        ForceLanguagePriority Prefer Fallback
    </Directory>
```

Legacy access control directives based on `Order`, `Allow`, and `Deny` were migrated to the modern `Require`-based syntax provided by `mod_authz_core`. This ensures compatibility with Apache `2.4` and removes reliance on the deprecated `mod_access_compat` module. Let's validate it:

```bash
[root@thuner-gw07 ~]# apachectl -t
[Fri Apr 03 13:56:28.415447 2026] [core:warn] [pid 357807:tid 357807] AH00117: Ignoring deprecated use of DefaultType in line 456 of /etc/httpd/conf/httpd.conf.
Syntax OK
```

Although the syntax check passed, this indicates the presence of a deprecated directive (`AH00117` warning). Let's see it in line 456:

```bash
[root@thuner-gw ~]# grep -vE '^\s*#'  /etc/httpd/conf/httpd.conf | grep -E "DefaultType"
DefaultType text/plain
```

`DefaultType text/plain` was used to define a fallback MIME type for responses when no explicit `Content-Type` was set. From Apache `2.4`, `DefaultType` have been deprecated, Modern Apache relies on `mod_mime`, explicit `Content-Type` headers and proper handler configuration. This should be disabled safely:

```bash
[root@thuner-gw07 ~]# sed -i '/^\s*DefaultType/s/^/#/' /etc/httpd/conf/httpd.conf
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E "DefaultType"
```

Validating again:

```bash
[root@thuner-gw07 ~]# apachectl -t
Syntax OK
```

The deprecation warning is no longer present. The `DefaultType` directive was removed as part of the transition to Apache `2.4`, where implicit MIME fallback behavior is no longer supported.

> If a request comes in Client - Port `80` - No `VirtualHost` match, Apache uses the Main Server configuration.

> Main Server = Default HTTP behavior + inheritance base

## Virtual Hosts

Contains per-endpoint / per-domain request routing contexts. Each `<VirtualHost>` defines an independent request-processing context. A `<VirtualHost>` is a fully isolated request context. It overrides:

* `ServerName`
* `DocumentRoot`
* Logs, TLS settings, rewrite rules

`VirtualHost` blocks define isolated endpoint-specific configurations (e.g., HTTPS on port `443`), overriding main server directives and enabling features such as TLS, per-domain routing, and dedicated logging. At runtime, Apache selects the appropriate `VirtualHost` based on the incoming connection’s IP/port and hostname, falling back to the Main Server configuration if no match is found.

> When HTTPS request (Client - port `443`), Apache matches `Listen 443`, selects `<VirtualHost *:443>`, and then applies TLS + routing 

> `VirtualHost` = isolated endpoint (HTTP or HTTPS)

> The TLS configuration is defined in `ssl.conf`, which is included into the main Apache configuration via Include `conf.d/*.conf`. During runtime, Apache applies this configuration when handling HTTPS connections through the `mod_ssl` module.

Apache loads all configs at startup and merges everything into one global configuration (there is no `.conf` module triggered later). The `.conf` files are embedded as plugin configs, so Apache builds one big config tree. After startup and loading configs, Apache now has two endpoints:

* **Endpoint 1**: `Listen 80` from `htttpd.conf`. HTTP endpoint.
  * When Apache matches `80` from the client request during runtime, it uses `httpd.conf` and rewrites to redirect the URL to HTTPS, via `RewriteRule` directives in `httpd.conf`.
* **Endpoint 2**: `Listen 443` and `<VirtualHost *:443> blocks with `SSLEngine on`. HTTPS endpoints.
  * When Apache sees `443` from the client, it uses `ssl.conf` and selects a `<VirtualHost *:443>` HTTPS endpoint. Becuase `SSLEngine on`, Apache uses certificate and establishes encrypted connection. 

All configuration files (`conf.d.module/*.conf` and `conf.d/*.conf`) are loaded at startup via `Include` directives, forming a unified configuration tree. The HTTPS endpoint (port `443`) is defined in `ssl.conf` through a `<VirtualHost *:443>` block with `SSLEngine on`. At runtime, Apache selects the appropriate configuration based on the incoming connection’s port: port `80` is handled by the base configuration, while port `443` is handled by the SSL virtual host, where TLS negotiation occurs before standard HTTP request processing.

```bash
                 Apache STARTS
                       │
        ┌──────────────┴─────────────────┐
        │                                │
   httpd.conf                         ssl.conf
        │                                │
        └───────────────┬────────────────┘
                        │
               Unified Configuration
                        │
        ┌───────────────┴─────────────────┐
        │                                 │
   Listen 80                         Listen 443
   (HTTP)                            (HTTPS + TLS)
        │                                 │
        │                                 │
   Request comes in                 Request comes in
   on port 80                        on port 443
        │                                 │
   Rewrite → HTTPS                  TLS Handshake
        │                                 │
        └───────────── Routing ───────────┘
                         │
                File / Script / Response
```

> `httpd.conf` includes `ssl.conf` at **startup**, and Apache builds a full configuration that already contains the `443` endpoint before any request happens.

> Apache selects the correct endpoint based on the incoming port (`80` vs `443`)

## Set up the configuration

To run this `README.md`, execute as **root**:

```bash
[root@thuner-gw07 httpd-conf-Apache] bash httpd-conf-Twiki_Apache.sh
```