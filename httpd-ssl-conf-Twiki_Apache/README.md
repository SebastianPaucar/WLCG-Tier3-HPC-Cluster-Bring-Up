# `/etc/httpd/conf.d/ssl.conf` Configuration Architecture (Apache + `mod_ssl`)

This document describes the SSL/TLS configuration structure of the `thuner-gw`'s ATLAS-Alberta Apache server, including recent modifications applied during the migration. The configuration is defined in `/etc/httpd/conf.d/ssl.conf`. The `ssl.conf` file is logically divided into two main contexts:

* **Global SSL Context:** Server-wide behavior. It is defined at the main server configuration level (outside any `<VirtualHost>` block). It is processed during `httpd` startup and initializes a base OpenSSL object, which acts as a template for all SSL-enabled virtual hosts (Apache startup = global config parsing + `mod_ssl` initializes `SSL_CTX`). This context defines process-wide TLS behavior, not individual connections, so the Global SSL Context does NOT handle client connections directly, instead it defines the baseline TLS configuration inherited by all `VirtualHosts`. 

* **`VirtualHost` Context (`:443`):** HTTPS endpoint definition. Each `<VirtualHost>` block defines a TLS-enabled endpoint, bound to a specific IP:PORT (typically `:443`). For every SSL `VirtualHost`, `mod_ssl` creates a derived `SSL_CTX` instance, cloned from the global context and then overridden. The global `SSL_CTX` is the template and the `VirtualHost`'s `SSL_CTX` is the instantiated + customized one. The `VirtualHost` Context is where TLS is actually executed. It defines identity, policy, and runtime behavior per connection. It executes the TLS handshake.

So the `mod_ssl` execution level end-to-end flow is:

```bash
1. Apache startup
   └── Global SSL Context parsed
   └── Base SSL_CTX initialized

2. VirtualHost parsing
   └── SSL_CTX cloned per VirtualHost
   └── Certificates and overrides applied

3. Client connects (TCP 443)
   └── Apache accepts socket

4. mod_ssl connection hook
   └── Selects VirtualHost (SNI/IP-based)
   └── Attaches corresponding SSL_CTX

5. TLS handshake
   ├── ServerHello
   ├── Certificate + chain
   ├── Key exchange
   └── Secure session established

6. HTTPS traffic (HTTP over TLS)
```

> Global directives affect ALL `VirtualHost`s. The Global SSL Context defines how TLS works. E.g.: `SSLSesionCache` has global impact.

> `VirtualHost` directives affect ONLY that endpoint. The `VirtualHost` Context defines who the server is and how TLS is applied per connection.`SSLCertificateKeyFile` has per `VirtualHost` impact.

## Global SSL Context

On `thuner-gw`'s SL6 (`httpd 2.2.15` + `mod_ssl`), `SSLMutex` was mandatory to ensure thread-safe SSL server-wide operations, including	`SSLSesionCache` (sesion cache locking), `SSLRandomSeed` (PRNG seeding), and internal SSL resource management. On `thuner-gw07`'s Almalinux9 (`httpd 2.4.620` + `mod_ssl` with OpenSSL `3.5.1`) the `mutex` mechanism is automatically selected by `mod_ssl` and specifying it triggers startup errors.

Let's comment out the `SSLMutex` directive to ensure compatibility with the new SSL stack and modern threading models.

```bash
[root@thuner-gw07 ~]# sed -i.bak '/^SSLMutex/s/^/#/' /etc/httpd/conf.d/ssl.conf
[root@thuner-gw07 ~]# grep "SSLMutex" /etc/httpd/conf.d/ssl.conf
#SSLMutex default
```

## `VirtualHost` Context
                  
```bash
[root@thuner-gw07 ~] sed -i 's|^SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key|#&|' /etc/httpd/conf.d/ssl.conf
[root@thuner-gw07 ~] sed -i '/^#SSLCertificateKeyFile /a SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass' /etc/httpd/conf.d/ssl.conf
[root@thuner-gw07 ~] grep "SSLCertificateKeyFile" /etc/httpd/conf.d/ssl.conf
#SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
```