# `/etc/httpd/conf.d/ssl.conf` Configuration Architecture (Apache + `mod_ssl`)

This document describes the SSL/TLS configuration structure of the `thuner-gw`'s ATLAS-Alberta Apache server, including recent modifications applied during the migration. The configuration is defined in `/etc/httpd/conf.d/ssl.conf`. The `ssl.conf` file is logically divided into two main contexts:

![httpd-ssl-conf Architecture](../images/httpd-ssl-conf_Architecture.png)

> `ssl.conf` acts as the central control point for TLS encryption in the Apache server. `ssl.conf` defines the TLS/SSL configuration for Apache via `mod_ssl`, including global cryptographic parameters and per-VirtualHost endpoint identity. `ssl.conf` is the central `mod_ssl` configuration file that defines how TLS is implemented and applied to HTTPS endpoints in Apache.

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

A new `SSLCertificateKeyFile` directive is inserted, pointing to the decrypted (`nopass`) key previously generated (`thuner-gw.cpp.ualberta.ca.key.nopass`). This change is scoped within the `VirtualHost` context, meaning it only affects the TLS configuration for that specific HTTPS endpoint (`:443`):

```bash
[root@thuner-gw07 ~] sed -i 's|^SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key|#&|' /etc/httpd/conf.d/ssl.conf
[root@thuner-gw07 ~] sed -i '/^#SSLCertificateKeyFile /a SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass' /etc/httpd/conf.d/ssl.conf
[root@thuner-gw07 ~] grep "SSLCertificateKeyFile" /etc/httpd/conf.d/ssl.conf
#SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
```

That non-passphrase version of the key (`.key.nopass`) was generated to allow:

* Fully automated Apache (`httpd`) startup
* Compatibility with `systemd`-managed services
* Reliable recovery after reboots or failures

> Removing the passphrase shifts protection responsibility to filesystem controls (FS protection `600`, `root:root` ownership, `cert_t` SELinux context enforced)
> TLS functionality remains unchanged, as the key material itself is identical

Note that:

```bash
[root@thuner-gw07 ~]# grep "thuner-gw" /etc/httpd/conf.d/ssl.conf
ServerName thuner-gw.cpp.ualberta.ca:443
SSLCertificateFile /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
SSLCertificateChainFile /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
```

And since the certificate was issued for `thuner-gw.cpp.ualberta.ca`, `ServerName` must match that certificate identity. Clients validate this during TLS handshake:

* CN / SAN must match the requested hostname
* Otherwise: certificate validation error

> `thuner-gw.cpp.ualberta.ca` is the *DNS name exposed to clients*, the identity embedded in the certificate. TLS validation is based on DNS name, not system hostname.

One may modify the ServerName directive to match the system hostname:

```bash
[root@thuner-gw07 ~]# hostname
thuner-gw07.cpp.ualberta.ca
[root@thuner-gw07 ~] sed -i 's|^ServerName thuner-gw.cpp.ualberta.ca:443|#&|' /etc/httpd/conf.d/ssl.conf
[root@thuner-gw07 ~] sed -i '/^#ServerName /a ServerName thuner-gw07.cpp.ualberta.ca:443' /etc/httpd/conf.d/ssl.conf
[root@thuner-gw07 ~] grep "ServerName" /etc/httpd/conf.d/ssl.conf
#ServerName thuner-gw.cpp.ualberta.ca:443
ServerName thuner-gw07.cpp.ualberta.ca:443
```

> Each `<VirtualHost>` defines a TLS endpoint, while `ServerName` is used to match incoming requests (via SNI/Host header) to the appropriate `VirtualHost`. In Apache, a TLS endpoint is instantiated per `<VirtualHost>` bound to an `IP:port`, while `ServerName` acts as a routing discriminator (via SNI) rather than an endpoint definition.

However, this introduces a TLS hostname mismatch (the configured `ServerName` no longer matches the certificate's subject CN/SAN `thuner-gw.cpp.ualberta.ca`). This results in a certificate validation error (certificate not trusted). This modification is only suitable for:

* Temporary testing
* Scenarios where certificate validation is intentionally bypassed (`curl -k`)

> Changing `ServerName` without issuing a matching certificate breaks X.509 hostname validation, resulting in TLS endpoint identity mismatch.

> In production environments, you should change `ServerName` only if the certificate also changes.


## Migration Model

During the migration:

```bash
[ Client ]
     |
     | HTTPS (SNI: thuner-gw.cpp.ualberta.ca)
     v
[ thuner-gw07 (new server) ]
     |
     └── Apache VirtualHost (:443)
            ├── ServerName = thuner-gw.cpp.ualberta.ca
            ├── Certificate = thuner-gw.cpp.ualberta.ca.crt
            └── Private Key = matching key
```

* The service is moved, not the identity
* `thuner-gw07`'s IP and DNS should be changed later to remove the mismatch issues

## Set up the configuration

To run this `README.md`, execute as **root**:

```bash
[root@thuner-gw07 httpd-ssl-conf-Twiki_Apache] bash httpd-ssl-conf-Twiki_Apache.sh
```