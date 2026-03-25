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