# Filesystem Twiki-Apache Permissions and Ownership Configuration

After restoring the backup, file ownership and permissions must be adjusted to ensure proper operation of Apache and the TWiki application. The diagram below provides the filesystem structure and identify the key directories that require permission and ownership configuration.

![Fix Permissions Architecture](../images/Fix_Permissions_Architecture.png)

* `/home/Downloads/TWiki/twiki`: Full TWiki application stack.
  * `bin/`: CGI scripts (Perl executables used by Apache)
  * `data/`: TWiki content
  * `pub/`: static assets (images, attachments)
  * `working/`: temporary files, cache, sessions
  * `lib/`:  Perl libraries required by TWiki
* `/etc/pki/tls`: TLS/SSL cryptographic material.
  * `private/`: private keys (`.key`)
  * `certs/`: public certificates (`.crt`)

The TWiki directory requires precise permission tuning to allow Apache to execute scripts and manage dynamic content, while the `/etc/pki/tls` directory must be strictly secured to protect sensitive cryptographic material essential for HTTPS communication.

## TLS Certificates and Private Key Ownership

The directory `/etc/pki/tls/` is the standard location on RHEL-based systems (RHEL, CentOS, AlmaLinux) for storing TLS/SSL cryptographic material used by services such as Apache.

* `/etc/pki/tls` is essential because it enables HTTPS (secure communication), without it Apache cannot enable SSL/TLS and serve HTTPS traffic and users would see insecure HTTP connections and browser warnings or failures.
* `/etc/pki/tls/private/` contains `thuner-gw.cpp.ualberta.ca.key` which is the (legacy) `thuner-gw` server’s private cryptographic key. It is used to decrypt HTTPS traffic and prove server identity during TLS handshake. Must be strictly protected. If compromised, attackers can impersonate the server and HTTPS security is completely broken.
* `/etc/pki/tls/certs/` contains the server certificate (`thuner-gw.cpp.ualberta.ca.crt`) and intermediate CA certificates (`intermediate_thuner-gw.cpp.ualberta.ca.crt`). It is used by Apache to present identity to clients (browsers) and establish trusted HTTPS connections. 

The following commands ensure that TLS/SSL certificate files and the associated private key have the correct ownership and permissions:

```bash
[root@thuner-gw07 ~]# chown root:root /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
[root@thuner-gw07 ~]# chown root:root /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
[root@thuner-gw07 ~]# chown root:root /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
[root@thuner-gw07 ~]# chmod 600 /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
[root@thuner-gw07 ~]# chmod 644 /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
[root@thuner-gw07 ~]# chmod 644 /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
```
These settings enforce strict security controls over sensitive cryptographic material used by Apache. Let's verify it:

```bash
[root@thuner-gw07 ~]# ls -l /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
-rw-------. 1 root root 1834 Jul  1  2025 /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
[root@thuner-gw07 ~]# ls -l /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
-rw-r--r--. 1 root root 1688 Jul  1  2025 /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
[root@thuner-gw07 ~]# ls -l /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
-rw-r--r--. 1 root root 2358 Jul  1  2025 /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
```

* The private key `/etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key` is owned by `root` and accesible only by `root` (`600`)
* Certificates `thuner-gw.cpp.ualberta.ca.crt` and `intermediate_thuner-gw.cpp.ualberta.ca.crt` are owned by `root` an readable by all users (`644`)
* Certificates are public by design and contain the public key and the issuer information (CA chain). There is no security risk in being world-readable.

> `root:root` ownership ensures that only privileged users can modify these files, and prevents accidental or malicious changes by non-root users. This aligns with standard Linux security practices for `/etc/pki/tls`

Even though Apache runs as the `apache` user:

* It does not require direct ownership of the private key
* Access is controlled via:
  * File permissions
  * SELinux policies (if enabled)

## TWiki Filesystem Permissions and Ownership

After restoring the TWiki application, it is necessary to properly configure ownership and permissions to ensure that Apache can safely execute CGI scripts and manage application data.

* `/home/Downloads/TWiki/twiki/` is the root of the Twiki application tree. Contains the full runtime stack (CGI scripts, libraries, content, and state).
* ` /home/Downloads/TWiki/twiki/{data,pub,working,lib}` contains persistent content store (topics, revisions, metadata) in `data/`, static asset and attachment repository in `pub\`, runtime workspace (sessions, temp files, cache, locks) in `working/` and the Perl library path at runtime by CGI scripts in `lib/`.
* `/home/Downloads/TWiki/twiki/bin/*` contains executable CGI entry points (Perl scripts) invoked by Apache. These implement all web operations (request handling, authentication, editing, rendering)

TWiki enforces a split model: immutable application code (`root`-controlled) and mutable runtime state (`apache`-controlled). Correct permissions are required to balance execution capability, data persistence, and system security. The following commands ensure that the TWiki application directories have the correct ownership and permissions required for secure and proper interaction with the Apache web server:

**Base Directory Ownership:**

```bash
[root@thuner-gw07 ~]# chown -R root:apache /home/Downloads/TWiki/twiki
[root@thuner-gw07 ~]# ls -ld /home/Downloads/TWiki/twiki/
drwxr-xr-x. 11 root apache 4096 Nov 29  2015 /home/Downloads/TWiki/twiki/
```

This set the main TWiki directory to be owned by `root:apache`. `root` retains control over the application files and `apache` (web server user) is granted read/execute access, This prevents unauthorized modification of core application files.

**Writable Directories Configuration:**

```bash
[root@thuner-gw07 ~]# chown -R apache:apache /home/Downloads/TWiki/twiki/{data,pub,working,lib}
[root@thuner-gw07 ~]# chmod -R 770 /home/Downloads/TWiki/twiki/working
[root@thuner-gw07 ~]# ls -ld /home/Downloads/TWiki/twiki/{data,pub,working,lib}
drwxr-xr-x. 9 apache apache 4096 Mar 14 12:49 /home/Downloads/TWiki/twiki/data
drwxr-xr-x. 5 apache apache 4096 Mar 15 15:36 /home/Downloads/TWiki/twiki/lib
drwxr-xr-x. 8 apache apache   88 Apr 25  2018 /home/Downloads/TWiki/twiki/pub
drwxrwx---. 5 apache apache   96 Nov 29  2015 /home/Downloads/TWiki/twiki/working
```

This set application data directories to be owned by `apache:apache`. It allows `apache` to write Twiki content (`data/`), handle uplodas (`pub/`), use libraries (`lib/`) and manage runtime files (`working/`). The `working/` directory is restricted (`770`) to allow read/write/execute for owner and group and deny access to others (security for temp/session data).

**CGI Script Execution (`bin/`):**

```bash
[root@thuner-gw07 ~]# chmod +x /home/Downloads/TWiki/twiki/bin/*
[root@thuner-gw07 ~]# chmod 755 /home/Downloads/TWiki/twiki/bin/*
[root@thuner-gw07 ~]# ls -l /home/Downloads/TWiki/twiki/bin/* | head
-rwxr-xr-x. 1 root apache  1837 Apr 25  2018 /home/Downloads/TWiki/twiki/bin/LocalLib.cfg
-rwxr-xr-x. 1 root apache  1832 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/LocalLib.cfg.txt
-rwxr-xr-x. 1 root apache  1383 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/attach
-rwxr-xr-x. 1 root apache  2050 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/backuprestore
-rwxr-xr-x. 1 root apache  1384 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/changes
-rwxr-xr-x. 1 root apache 30808 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/configure
-rwxr-xr-x. 1 root apache  1381 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/copy
-rwxr-xr-x. 1 root apache  1381 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/edit
-rwxr-xr-x. 1 root apache 22164 Apr 25  2018 /home/Downloads/TWiki/twiki/bin/log_yumsearch
-rwxr-xr-x. 1 root apache  1382 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/login
```

This ensures all Twiki CGI scripts are executable enabling Apache to execute Perl CGI scripts. It is required for all Twiki web operations (login, edit, attach, configure). `755` ensures owner can modify, apache can execute and other can read.

> The TWiki directory requires a split ownership model: core files are protected under root ownership, while application data directories are owned by the Apache user to allow runtime modifications. Executable permissions on CGI scripts are essential for enabling dynamic web functionality.

## Set up permissions

Run the script as **root**:

```bash
[root@thuner-gw07 Filesystems-Permissions-Twiki_Apache]$ bash Filesystems_Permissions-Twiki_Apache.sh
```

This step is mandatory after extraction and must be executed before starting Apache. Incorrect permissions may result in:

* HTTP 403 errors
* TWiki write failures
* CGI execution issues

