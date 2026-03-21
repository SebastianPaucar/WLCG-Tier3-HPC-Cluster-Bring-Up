# SELinux Context Fix for TWiki Deployment (Apache + CGI)

This document describes the diagnosis and resolution of a TWiki failure caused by incorrect SELinux contexts when deploying under a non-standard directory (`/home/Downloads/TWiki`).

The issue resulted in Apache being unable to execute TWiki CGI scripts despite correct UNIX permissions. The diagram below shows the required SELinux context architecture:

![Fix Permissions Architecture](../images/SELinux_Context_Architecture.png)

* `/home/Downloads/TWiki/`: 
  * `twiki/`: Defines the TWiki root as readable content for Apache; enables directory traversal and read access required for CGI execution context resolution (`httpd_sys_content_t`).
  * `twiki/{data,pub,working,lib}`: Grants Apache read/write access; required for runtime state (sessions, cache, attachments, logs). Allows write, create, unlink, and attribute changes under HTTPD domains (`httpd_sys_rw_content_t`).
  * `twiki/bin/*`: Labels CGI executables; permits execution by Apache (`httpd_sys_script_t`) and transition into script domain. Required for Perl CGI invocation.
* `/etc/pki/tls/`: 
  * `private/`: Restricts access to private key material; readable by confined services under policy rules. Prevents unauthorized domain access (`cert_t`).
  * `certs/`: Labels public certificates and chain files; allows read access by services like Apache without exposing sensitive key material (`cert_t`).

So the **execution flow** is:

* `httpd_t` then traverses `httpd_sys_content_t`
* executes `httpd_sys_script_exec_t` then transitions to `httpd_sys_script_t`
* writes to `httpd_sys_rw_content_t`
* reads TLS material labeled `cert_t`

```bash
[root@thuner-gw07 ~]# semanage fcontext -a -t cert_t "/etc/pki/tls/private/thuner-gw.cpp.ualberta.ca.key"
[root@thuner-gw07 ~]# semanage fcontext -a -t cert_t "/etc/pki/tls/certs/thuner-gw.cpp.ualberta.ca.crt"
[root@thuner-gw07 ~]# semanage fcontext -a -t cert_t "/etc/pki/tls/certs/intermediate_thuner-gw.cpp.ualberta.ca.crt"
```

```bash
[root@thuner-gw07 ~]# semanage fcontext -a -t httpd_sys_script_exec_t "/home/Downloads/TWiki/twiki/bin(/.*)?"
[root@thuner-gw07 ~]# semanage fcontext -a -t httpd_sys_content_t "/home/Downloads/TWiki/twiki(/.*)?"
[root@thuner-gw07 ~]# semanage fcontext -a -t httpd_sys_rw_content_t "/home/Downloads/TWiki/twiki/{data,pub,working,lib}(/.*)?"
[root@thuner-gw07 ~]# restorecon -Rv /home/
[root@thuner-gw07 ~]# restorecon -Rv /home/Downloads/
```

```bash
[root@thuner-gw07 ~]# sudo -u apache /home/Downloads/TWiki/twiki/bin/view
Cant locate setlib.cfg:   ./setlib.cfg: Permission denied at /home/Downloads/TWiki/twiki/bin/view line 38.
 at /home/Downloads/TWiki/twiki/bin/view line 38.
	main::BEGIN() called at /home/Downloads/TWiki/twiki/bin/view line 39
	eval {...} called at /home/Downloads/TWiki/twiki/bin/view line 39
BEGIN failed--compilation aborted at /home/Downloads/TWiki/twiki/bin/view line 39.
 at /home/Downloads/TWiki/twiki/bin/view line 39.
```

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

```bash
[root@thuner-gw07 ~]# semanage fcontext -a -t httpd_sys_content_t "/home/Downloads/TWiki"
[root@thuner-gw07 ~]# restorecon -v /home/Downloads/TWiki
[root@thuner-gw07 ~]# ls -ldZ /home/Downloads/TWiki
drwxr-xr-x. 3 root root unconfined_u:object_r:httpd_sys_content_t:s0 19 Dec  9 23:42 /home/Downloads/TWiki
```