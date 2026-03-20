# Filesystem Twiki-Apache Permissions and Ownership Configuration

After restoring the backup, file ownership and permissions must be adjusted to ensure proper operation of Apache and the TWiki application. The diagram below provides the filesystem struture and identify the key directories that require permission and ownership configuration.

![Fix Permissions Architecture](../images/Fix_Permissions_Architecture.png)

* `/home/Downloads/TWiki/twiki`: Full TWiki application stack.
  * `bin/`: CGI scripts (Perl executables used by Apache)
  * `data/`: TWiki content
  * `pub/`: static assets (images, attachments)
  * `working/`: temporary files, cache, sessions
  * `lib/`:  Perl libraries required by TWiki
* 

```bash
[root@thuner-gw07 ~]# chown root:root /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
[root@thuner-gw07 ~]# chown root:root /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
[root@thuner-gw07 ~]# chown root:root /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
[root@thuner-gw07 ~]# ls -l /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
-rw-------. 1 root root 1834 Jul  1  2025 /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
[root@thuner-gw07 ~]# ls -l /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
-rw-r--r--. 1 root root 1688 Jul  1  2025 /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
[root@thuner-gw07 ~]# ls -l /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
-rw-r--r--. 1 root root 2358 Jul  1  2025 /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
```

```bash
[root@thuner-gw07 ~]# chown -R root:apache /home/Downloads/TWiki/twiki
[root@thuner-gw07 ~]# ls -ld /home/Downloads/TWiki/twiki/
drwxr-xr-x. 11 root apache 4096 Nov 29  2015 /home/Downloads/TWiki/twiki/
```

```bash
[root@thuner-gw07 ~]# chown -R apache:apache /home/Downloads/TWiki/twiki/{data,pub,working,lib}
[root@thuner-gw07 ~]# chmod -R 770 /home/Downloads/TWiki/twiki/working
[root@thuner-gw07 ~]# ls -ld /home/Downloads/TWiki/twiki/{data,pub,working,lib}
drwxr-xr-x. 9 apache apache 4096 Mar 14 12:49 /home/Downloads/TWiki/twiki/data
drwxr-xr-x. 5 apache apache 4096 Mar 15 15:36 /home/Downloads/TWiki/twiki/lib
drwxr-xr-x. 8 apache apache   88 Apr 25  2018 /home/Downloads/TWiki/twiki/pub
drwxrwx---. 5 apache apache   96 Nov 29  2015 /home/Downloads/TWiki/twiki/working
```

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

## Set up permissions

Run the script as **root**:

```bash
[root@thuner-gw07 Filesystems_Twiki_Apache-Permissions]$ bash SetFilesystemPermissions.sh
```

This step is mandatory after extraction and must be executed before starting Apache. Incorrect permissions may result in:

* HTTP 403 errors
* TWiki write failures
* CGI execution issues

