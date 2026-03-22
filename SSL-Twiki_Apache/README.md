# SELinux-Constrained Apache SSL Deployment

This document validates that the TLS certificates and private keys from both the source (`thuner-gw`) and target (`thuner-gw07`) systems are correctly configured and operational. The following diagram illustrates the TLS architecture of the target system:

![SSL Architecture](../images/SSL_Architecture.png)

Let's validate the certificate:

```bash
[root@thuner-gw07 ~]# openssl x509 -in /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt -noout -text | grep -E "Subject|DNS|OV"
        Issuer: C=BE, O=GlobalSign nv-sa, CN=GlobalSign RSA OV SSL CA 2018
        Subject: C=CA, ST=Alberta, L=Edmonton, O=University of Alberta, CN=thuner-gw.cpp.ualberta.ca
        Subject Public Key Info:
            X509v3 Subject Alternative Name: 
                DNS:thuner-gw.cpp.ualberta.ca
            X509v3 Subject Key Identifier:
[root@thuner-gw ~]# openssl x509 -in /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt -noout -subject
subject=C=BE, O=GlobalSign nv-sa, CN=GlobalSign GCC R3 DV TLS CA 2020
```

Note that this public `GlobalSign` certificate includes only the DNS hostname (FQDN) in the SAN section. As a result, the `thuner-gw07` system reuses the TLS identity of `thuner-gw` without migrating its server identity; only the physical endpoint (IP/host) is relocated. The certificate remains valid exclusively for `thuner-gw`. The `Issuer` line means the certificate was signed by `GlobalSign RSA OV SSL CA 2018`, which is the intermediate CA (not the `GlobalSign` Root CA). `/etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt` is the intermediate certificate. So the complete chain is:

```bash
[ Cert ]
  CN = thuner-gw.cpp.ualberta.ca
  Issuer = GlobalSign RSA OV SSL CA 2018
        ↓
[ Intermediate ]
  GlobalSign RSA OV SSL CA 2018
        ↓
[ Root CA ]
  GlobalSign Root CA
        ↓
[ Client Trust store ]
```

Without the intermediate certificate, clients cannot build the full TLS chain. Certificate's `Issuer` is the `Subject` of the next certificate in the TLS chain.

> **CN (Common Name):** Subject legacy field on a `X.509` certificate. It is deprecated for modern validations. Modern browsers and clients ignores CN if SAN is present.

> **SAN (Subject Alternative Name):** `X.509` extentions that defines all the valid identities.

> Modern TLS clients validate server identity exclusively against the Subject Alternative Name (SAN) extension, ignoring the Common Name (CN) when SAN is present.

> **Global Sign:** Commercial and public Certificate Authority (CA), included in state-of-the-art OS and browsers trust stores. Trusted by default. No warning in browsers. No need to install custom CA.

Let's try with the private key:

```bash
[root@thuner-gw07 ~]# openssl rsa -in /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key -noout
Enter pass phrase for /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key:
```

When Apache is configured with a passphrase-protected private key, it requires manual password entry each time the service starts. This breaks automated restarts and reboot processes. Passphrase-free (.key.nopass) private keys are used instead, enabling:

* automatic `httpd` restarts
* unattended system boot
* seamless execution of maintenance scripts

## Creating a No-Passphrase TLS Private Key for Apache

Remove passphrase to allow non-interactive `httpd` startup:

```bash
[root@thuner-gw07 ~]# openssl rsa \
  -in /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key \
  -out /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
Enter pass phrase for /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key:
writing RSA key
```

Enforce restricted `600` permissions and `root:root` ownership on key material:

```bash
[root@thuner-gw07 ~]# chmod 600 /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
[root@thuner-gw07 ~]# chown root:root /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
```

Now only `root` can get access to the private key. Restore SELinux context:

```bash
[root@thuner-gw07 ~]# restorecon -v /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
[root@thuner-gw07 ~]# ls -lZ /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
-rw-------. 1 root root unconfined_u:object_r:cert_t:s0 1704 Mar 21 18:16 /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
```

Validate certificate and private key pairing by comparing RSA `modulus` fingerprints:

```bash
[root@thuner-gw07 ~]# openssl x509 -noout -modulus -in /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt | openssl md5
MD5(stdin)= b8fc2d1b3a4e3285e8cc727c133d761e
[root@thuner-gw07 ~]# openssl rsa -noout -modulus -in /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass | openssl md5
MD5(stdin)= b8fc2d1b3a4e3285e8cc727c133d761e
```

Comparing against the source system private key:

```bash
[root@thuner-gw ~]# openssl rsa -noout -modulus -in /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key | openssl md5
Enter pass phrase for /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key:
(stdin)= b8fc2d1b3a4e3285e8cc727c133d761e
```

Thus, TLS key integrity is confirmed by the identical modulus-derived digests. Returning to the target system, restart and validate the Apache service:

```bash
[root@thuner-gw07 ~]# systemctl restart httpd
[root@thuner-gw07 ~]# systemctl status httpd
● httpd.service - The Apache HTTP Server
     Loaded: loaded (/usr/lib/systemd/system/httpd.service; enabled; preset: disabled)
     Active: active (running) since Mon 2026-03-16 13:15:29 MDT; 5s ago
       Docs: man:httpd.service(8)
   Main PID: 2521758 (httpd)
     Status: "Started, listening on: port 443, port 80"
      Tasks: 177 (limit: 100456)
     Memory: 15.5M (peak: 16.7M)
        CPU: 159ms
     CGroup: /system.slice/httpd.service
             ├─2521758 /usr/sbin/httpd -DFOREGROUND
             ├─2521759 /usr/sbin/httpd -DFOREGROUND
             ├─2521760 /usr/sbin/httpd -DFOREGROUND
             ├─2521761 /usr/sbin/httpd -DFOREGROUND
             └─2521762 /usr/sbin/httpd -DFOREGROUND
```

The passphrase is no longer required for service startup.

## Set up the no-passphrase key

Run as **root**:

```bash
[root@thuner-gw07 SSL-Twiki_Apache] bash SSL-Twiki_Apache.bash
```