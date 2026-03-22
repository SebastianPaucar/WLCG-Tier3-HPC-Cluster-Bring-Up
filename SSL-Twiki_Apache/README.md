# SELinux-Constrained Apache SSL Deployment

![SSL Architecture](../images/SSL_Architecture.png)

```bash
[root@thuner-gw07 ~]# openssl rsa \
  -in /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key \
  -out /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
Enter pass phrase for /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key:
writing RSA key
[root@thuner-gw07 ~]# chmod 600 /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
[root@thuner-gw07 ~]# chown root:root /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
[root@thuner-gw07 ~]# restorecon -v /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
[root@thuner-gw07 ~]# ls -lZ /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
-rw-------. 1 root root unconfined_u:object_r:cert_t:s0 1704 Mar 21 18:16 /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass
[root@thuner-gw private]# systemctl restart httpd
```

```bash
[root@thuner-gw07 ~]# openssl x509 -noout -modulus -in /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt | openssl md5
MD5(stdin)= b8fc2d1b3a4e3285e8cc727c133d761e
[root@thuner-gw07 ~]# openssl rsa -noout -modulus -in /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass | openssl md5
MD5(stdin)= b8fc2d1b3a4e3285e8cc727c133d761e
```

```bash
[root@thuner-gw ~]# openssl rsa -noout -modulus -in /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key | openssl md5
Enter pass phrase for /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key:
(stdin)= b8fc2d1b3a4e3285e8cc727c133d761e
```

```bash
[root@thuner-gw07 private]# openssl rsa -noout -modulus -in /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key.nopass | openssl md5
MD5(stdin)= b8fc2d1b3a4e3285e8cc727c133d761e
```

```bash
[root@thuner-gw07 private]# grep "thuner"  /etc/httpd/conf.d/ssl.conf
ServerName thuner-gw07.cpp.ualberta.ca:443
SSLCertificateFile /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
SSLCertificateKeyFile /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
SSLCertificateChainFile /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
```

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