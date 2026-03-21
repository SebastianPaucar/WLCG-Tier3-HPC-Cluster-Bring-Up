# SELinux Context Fix for TWiki Deployment (Apache + CGI)

This document describes the diagnosis and resolution of a TWiki failure caused by incorrect SELinux contexts when deploying under a non-standard directory (`/home/Downloads/TWiki`).

The issue resulted in Apache being unable to execute TWiki CGI scripts despite correct UNIX permissions. The diagram below shows the required SELinux context architecture:

![Fix Permissions Architecture](../images/SELinux_Context_Architecture.png)

* `/home/Downloads/TWiki/`: Marks the directory as HTTPD-accessible static content; allows Apache domain (`httpd_t` / `httpd_sys_script_t`) to traverse (`search`) and read files, but not modify them.
  * `twiki/`: Defines the TWiki root as readable content for Apache; enables directory traversal and read access required for CGI execution context resolution (`httpd_sys_content_t`).
  * `twiki/{data,pub,working,lib}`: Grants Apache read/write access; required for runtime state (sessions, cache, attachments, logs). Allows write, create, unlink, and attribute changes under HTTPD domains (`httpd_sys_rw_content_t`).
  * `twiki/bin/*`: Labels CGI executables; permits execution by Apache (`httpd_sys_script_t`) and transition into script domain. Required for Perl CGI invocation.
* `/etc/pki/tls/`: 
  * `private/`: Restricts access to private key material; readable by confined services under policy rules. Prevents unauthorized domain access (`cert_t`).
  * `certs/`: Labels public certificates and chain files; allows read access by services like Apache without exposing sensitive key material (`cert_t`).

So the **execution flow** is:

* `httpd_t`, then traverses `httpd_sys_content_t`
* executes `httpd_sys_script_exec_t`, then transitions to `httpd_sys_script_t`
* writes to `httpd_sys_rw_content_t`
* reads TLS material labeled `cert_t`

## SSL Certificate Contexts

A persistent SELinux file context mapping is added (`-a`) assigning the `cert_t` type (`-t`) to specific absolute paths via the SELinux policy manager (`semanage fcontext`):

```bash
[root@thuner-gw07 ~]# semanage fcontext -a -t cert_t "/etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key"
[root@thuner-gw07 ~]# semanage fcontext -a -t cert_t "/etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt"
[root@thuner-gw07 ~]# semanage fcontext -a -t cert_t "/etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt"
```

Changes are not applied until `restorecon` is executed:

```bash
[root@thuner-gw07 ~]# restorecon -v /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
[root@thuner-gw07 ~]# restorecon -v /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
[root@thuner-gw07 ~]# restorecon -v /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
```

Verifying it:

```bash
[root@thuner-gw07 ~]# ls -lZ /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
-rw-------. 1 root root system_u:object_r:cert_t:s0 1834 Jul  1  2025 /etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key
[root@thuner-gw07 ~]# ls -lZ /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
-rw-r--r--. 1 root root unconfined_u:object_r:cert_t:s0 2358 Jul  1  2025 /etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt
[root@thuner-gw07 ~]# ls -lZ /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt 
-rw-r--r--. 1 root root unconfined_u:object_r:cert_t:s0 1688 Jul  1  2025 /etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt
```

> `restorecon` walks the path, matches against fcontext regex rules, and resets the security context accordingly.

## Twiki SELinux Contexts

Assigns SELinux types to TWiki directories to enable CGI execution (`httpd_sys_script_exec_t`) and controlled read/write access (`httpd_sys_content_t`, `httpd_sys_rw_content_t`) by Apache:

```bash
[root@thuner-gw07 ~]# semanage fcontext -a -t httpd_sys_script_exec_t "/home/Downloads/TWiki/twiki/bin(/.*)?"
[root@thuner-gw07 ~]# semanage fcontext -a -t httpd_sys_content_t "/home/Downloads/TWiki/twiki(/.*)?"
[root@thuner-gw07 ~]# semanage fcontext -a -t httpd_sys_rw_content_t "/home/Downloads/TWiki/twiki/{data,pub,working,lib}(/.*)?"
```

Applies the previously defined SELinux file context mappings to the filesystem, relabeling files according to policy:

```bash
[root@thuner-gw07 ~]# restorecon -Rv /home/
[root@thuner-gw07 ~]# restorecon -Rv /home/Downloads/
```

This reconciles on-disk labels with SELinux policy (`fcontext` rules) and is required after `semanage fcontext`; otherwise mappings remain unapplied. Verifying it:

```bash
[root@thuner-gw07 ~]# ls -lZ /home/Downloads/TWiki/twiki/bin/* | head
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0  1837 Apr 25  2018 /home/Downloads/TWiki/twiki/bin/LocalLib.cfg
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0  1832 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/LocalLib.cfg.txt
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0  1383 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/attach
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0  2050 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/backuprestore
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0  1384 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/changes
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0 30808 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/configure
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0  1381 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/copy
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0  1381 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/edit
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0 22164 Apr 25  2018 /home/Downloads/TWiki/twiki/bin/log_yumsearch
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0  1382 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/login
[root@thuner-gw07 ~]# ls -ldZ /home/Downloads/TWiki/twiki/* | head
-r--r--r-x. 1 root   apache unconfined_u:object_r:httpd_sys_content_t:s0     13632 Nov 29  2015 /home/Downloads/TWiki/twiki/AUTHORS
-r--r--r-x. 1 root   apache unconfined_u:object_r:httpd_sys_content_t:s0       331 Nov 29  2015 /home/Downloads/TWiki/twiki/COPYING
-r--r--r-x. 1 root   apache unconfined_u:object_r:httpd_sys_content_t:s0       354 Nov 29  2015 /home/Downloads/TWiki/twiki/COPYRIGHT
-r--r--r-x. 1 root   apache unconfined_u:object_r:httpd_sys_content_t:s0     19157 Nov 29  2015 /home/Downloads/TWiki/twiki/LICENSE
-r--r--r-x. 1 root   apache unconfined_u:object_r:httpd_sys_content_t:s0      3350 Nov 29  2015 /home/Downloads/TWiki/twiki/README.txt
drwxr-xr-x. 3 root   apache unconfined_u:object_r:httpd_sys_script_exec_t:s0  4096 Apr 25  2018 /home/Downloads/TWiki/twiki/bin
drwxr-xr-x. 9 apache apache unconfined_u:object_r:httpd_sys_rw_content_t:s0   4096 Mar 20 17:20 /home/Downloads/TWiki/twiki/data
-r--r--r-x. 1 root   apache unconfined_u:object_r:httpd_sys_content_t:s0      2159 Nov 29  2015 /home/Downloads/TWiki/twiki/index.html
drwxr-xr-x. 5 apache apache unconfined_u:object_r:httpd_sys_rw_content_t:s0   4096 Mar 19 12:48 /home/Downloads/TWiki/twiki/lib
drwxr-xr-x. 2 root   apache unconfined_u:object_r:httpd_sys_content_t:s0      4096 Nov 29  2015 /home/Downloads/TWiki/twiki/locale
[root@thuner-gw07 ~]# ls -ldZ /home/Downloads/TWiki/twiki/{data,pub,working,lib}
drwxr-xr-x. 9 apache apache unconfined_u:object_r:httpd_sys_rw_content_t:s0 4096 Mar 20 17:20 /home/Downloads/TWiki/twiki/data
drwxr-xr-x. 5 apache apache unconfined_u:object_r:httpd_sys_rw_content_t:s0 4096 Mar 19 12:48 /home/Downloads/TWiki/twiki/lib
drwxr-xr-x. 8 apache apache unconfined_u:object_r:httpd_sys_rw_content_t:s0   88 Apr 25  2018 /home/Downloads/TWiki/twiki/pub
drwxrwxr-x. 5 apache apache unconfined_u:object_r:httpd_sys_rw_content_t:s0   96 Nov 29  2015 /home/Downloads/TWiki/twiki/working
```

> `-R` applies relabeling recursively to all files and directories under the specified path.

## Twiki Perl CGI SELinux Fix (AVC Denial Blocking)

Let's imulates Apache execution context to validate permissions and SELinux behavior by running the CGI script as `httpd` user to reproduce runtime access conditions via `sudo -u apache`:

```bash
[root@thuner-gw07 ~]# sudo -u apache /home/Downloads/TWiki/twiki/bin/view
Cant locate setlib.cfg:   ./setlib.cfg: Permission denied at /home/Downloads/TWiki/twiki/bin/view line 38.
 at /home/Downloads/TWiki/twiki/bin/view line 38.
	main::BEGIN() called at /home/Downloads/TWiki/twiki/bin/view line 39
	eval {...} called at /home/Downloads/TWiki/twiki/bin/view line 39
BEGIN failed--compilation aborted at /home/Downloads/TWiki/twiki/bin/view line 39.
 at /home/Downloads/TWiki/twiki/bin/view line 39.
```

> This Uses `apache` UID/GID but NOT the full SELinux domain (`httpd_t`), so it is a partial simulation, but it is useful to identfy UNIX permission and SELinux context errors without HTTP.
> `sudo -u apache /home/Downloads/TWiki/twiki/bin/view` executes the TWiki CGI script as the apache user instead of root.

This debug mode for Apache execution shows `Can't locate setlib.cfg: Permission denied`. Perl failed to read a required configuration file due to access denial (not missing file), so access is denied at filesystem or SELinux level. Apache (`httpd_sys_script_t` domain) cannot `search` under `/home/Downloads/TWiki`. This is an access control failure!

To read `./setlib.cfg`, the process needs:

* `search` in:
  * /home
  * /home/Downloads
  * /home/Downloads/TWiki
  * /home/Downloads/TWiki/twiki
  * /home/Downloads/TWiki/twiki/bin
* `read` in:
  * `setlib.cfg`

But it fails due directory transversal is blocked by SELinux (SELinux blocks at directory level, not just file read), so `BEGIN` fails and the compilation is aborted. Perl cannot load dependencies and read `setlib.cfg`, so CGI aborts. Let's audit it via a **SELinux AVC Denial Analysis**:

```bash
[root@thuner-gw07 ~]# ausearch -m AVC -ts recent
----
time->Thu Mar 19 13:47:25 2026
type=PROCTITLE msg=audit(1773949645.039:1017): proctitle=2F7573722F62696E2F7065726C002D7754002F686F6D652F446F776E6C6F6164732F5457696B692F7477696B692F62696E2F76696577
type=PATH msg=audit(1773949645.039:1017): item=0 name="/home/Downloads/TWiki/twiki/bin/view" inode=201327679 dev=fd:02 mode=0100755 ouid=0 ogid=48 rdev=00:00 obj=unconfined_u:object_r:httpd_sys_script_exec_t:s0 nametype=NORMAL cap_fp=0 cap_fi=0 cap_fe=0 cap_fver=0 cap_frootid=0
type=CWD msg=audit(1773949645.039:1017): cwd="/home/Downloads/TWiki/twiki/bin"
type=SYSCALL msg=audit(1773949645.039:1017): arch=c000003e syscall=257 success=yes exit=3 a0=ffffff9c a1=563039977bf0 a2=80000 a3=0 items=1 ppid=2687 pid=3134 auid=4294967295 uid=48 gid=48 euid=48 suid=48 fsuid=48 egid=48 sgid=48 fsgid=48 tty=(none) ses=4294967295 comm="view" exe="/usr/bin/perl" subj=system_u:system_r:httpd_sys_script_t:s0 key=(null)
type=AVC msg=audit(1773949645.039:1017): avc:  denied  { search } for  pid=3134 comm="view" name="TWiki" dev="dm-2" ino=67108992 scontext=system_u:system_r:httpd_sys_script_t:s0 tcontext=unconfined_u:object_r:user_home_t:s0 tclass=dir permissive=1
```

Focus on:

```bash
avc: denied { search } for name="TWiki"
scontext=system_u:system_r:httpd_sys_script_t:s0
tcontext=unconfined_u:object_r:user_home_t:s0
tclass=dir
```

* `scontext` (source): `httpd_sys_script_t`, domain of the process (Apache executing CGI)
* `tcontext` (target): `user_home_t`, context of the directory `/home/Downloads/TWiki`
* `tclass=dir`: The object is a directory
* `{search}`: Permissions is blocked for traversal (`cd`/`lookup`)

Apache (`httpd_sys_script_t`) is not allowed to traverse a directory labeled `user_home_t`. Directory traversal blocked (TWiki files unreachable and Perl denies permissions), so cannot reach underlying files, then application fails.

> SELinux denied directory traversal (`user_home_t`) to `httpd`, so CGI execution fails. Any parent directory labeled `user_home_t` will block `httpd` traversal unless explicitly relabeled.

This AVC denial can be resolved by properly relabeling `/home/Downloads/TWiki` using `semanage` and `restorecon`:

```bash
[root@thuner-gw07 ~]# semanage fcontext -a -t httpd_sys_content_t "/home/Downloads/TWiki"
[root@thuner-gw07 ~]# restorecon -v /home/Downloads/TWiki
[root@thuner-gw07 ~]# ls -ldZ /home/Downloads/TWiki
drwxr-xr-x. 3 root root unconfined_u:object_r:httpd_sys_content_t:s0 19 Dec  9 23:42 /home/Downloads/TWiki
```

So now:

```bash
[root@thuner-gw07 ~]# ausearch -m AVC -ts recent
<no matches>
[root@thuner-gw07 ~]# ls -lZd /home/
drwxr-xr-x. 3 root root system_u:object_r:home_root_t:s0 23 Dec  9 23:42 /home/
[root@thuner-gw07 ~]# ls -lZd /home/Downloads/
drwxr-xr-x. 3 root root unconfined_u:object_r:user_home_dir_t:s0 19 Dec  9 23:42 /home/Downloads/
[root@thuner-gw07 ~]# ls -lZd /home/Downloads/TWiki/
drwxr-xr-x. 3 root root unconfined_u:object_r:httpd_sys_content_t:s0 19 Dec  9 23:42 /home/Downloads/TWiki/
```

No issue with `/home` or `/home/Downloads`. The only blocking point was TWiki directory labeling:

* `/home`: `home_root_t` is OK (allowed for transversal)
* `/home/Downloads`: `user_home_t` is OK (no block here)
* `/home/Downloads/TWiki`:
  * `user_home_t`: blocked
  * `httpd_sys_content_t`: OK

Traversal chain is no longer broken. SELinux does not care where the app lives, only that the context chain is valid.

> Running web apps under `/home` is unconventional but valid with correct labeling.

## SELinux booleans

Runtime policy switches that enable/disable predefined access rules. SELinux booleans modify policy behavior, not file labeling.

```bash
[root@thuner-gw07 ~]# setsebool -P httpd_enable_homedirs on
[root@thuner-gw07 ~]# setsebool -P httpd_enable_cgi on
```

* TWiki is on `/home/`. `httpd_enable_homedirs` allows Apache (`httpd`) to access user home directories (`/home/*`).
* `bin/view` is CGI Perl, needed for TWiki. `httpd_enable_cgi` allows execution of CGI scripts by Apache.
* `-P` make this persistent after reboot.

Let's verify it:

```bash
[root@thuner-gw07 ~]# getsebool httpd_enable_homedirs
httpd_enable_homedirs --> on
[root@thuner-gw07 ~]# getsebool httpd_enable_homedirs
httpd_enable_homedirs --> on
```

## Fixing SELinux Contexts

Run as *root*. Note that the script contains `setenforce 1` to set the `enforcing` SELinux status, but this only affects runtime mode (temporary):

```bash
[root@thuner-gw07 SELinux-TWiki_Apache]$ bash SELinux-TWiki_Apache.sh
```

To make persistent the `enforcing` mode, the best practice is to add:

```bash
[root@thuner-gw07 SELinux-TWiki_Apache]$ sed -i 's/^SELINUX=.*/SELINUX=enforcing/' /etc/selinux/config
```

And reboot the system.