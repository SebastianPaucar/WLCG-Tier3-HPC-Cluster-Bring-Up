# `/etc/httpd/conf/httpd.conf` Configuration Architecture (Apache)

The `httpd.conf` file is the **main configuration entry point** of the Apache web server. It defines the global behavior of the web server and orchestrates how incoming HTTP/HTTPS requests are processed. `httpd` is written is **Apache configuration syntax** (not Perl nor Bash). Since the `thuner-gw`SL6 machine has an older `httpd` version (`2.2.15`) than the `thuner-gw07` AL9 machine (`2.4.620`), `httpd,conf` acts primarily as:

* A *core configuration layer*
* An orchestrator of `includes` (e.g., `conf.d/*.conf`, `conf.d.modules/*.conf`)
* A place for **global directives** (networking, logging, security, document roots)

This is the overall low-level system HTTP architecture:

![httpd-conf Architecture](../images/httpd-conf_Architecture.png)
