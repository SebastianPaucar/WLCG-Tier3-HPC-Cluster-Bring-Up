# ATLAS Apache Web Server Migration (Thuner Tier3s)

This document describes the migration of the Apache web server and TWiki application from a legacy RHEL6-based system to a modern RHEL9-based system.

---

## System Description

Let's summarize the hardware, OS, kernel, and HTTP-related software stack for both Apache web server systems.

### Source System (`thuner-gw`)

```bash
[root@thuner-gw ~]# cat /etc/redhat-release 
Scientific Linux release 6.10 (Carbon)
[root@thuner-gw ~]# uname -r
2.6.32-754.11.1.el6.x86_64
[root@thuner-gw ~]# dmidecode -t system | grep -E "Product|Manufacturer"
	Manufacturer: HP
	Product Name: ProLiant DL145 G2
[root@thuner-gw ~]# rpm -qi perl | grep "Version"
Version     : 5.10.1                            Vendor: Scientific Linux
[root@thuner-gw ~]# rpm -qi httpd | grep "Version"
Version     : 2.2.15                            Vendor: Scientific Linux
```

**Notes:**

* Legacy system (~2005–2007 hardware)
* Based on RHEL6 (End of Life)
* Limited performance and security support
* `perl`: `5.10.1`
* `httpd`: `2.2.15`


### Target System (`thuner-gw07`)

```bash
[root@thuner-gw07 ~]# cat /etc/almalinux-release 
AlmaLinux release 9.7 (Moss Jungle Cat)
[root@thuner-gw07 ~]# uname -r
5.14.0-611.9.1.el9_7.x86_64
[root@thuner-gw07 ~]# dmidecode -t system | grep -E "Product|Manufacturer"
	Manufacturer: Dell Inc.
	Product Name: PowerEdge R410
[root@thuner-gw07 ~]# rpm -qi perl | grep "Version"
Version     : 5.32.1
[root@thuner-gw07 ~]# rpm -qi httpd | grep "Version"
Version     : 2.4.620
```

**Notes:**

* Modern RHEL9-based system
* Improved security (SELinux, updated TLS)
* `perl`: `5.32.1`
* `httpd`: `2.4.620`

## Web Server Architecture

The Apache web server is structured in a layered architecture composed of configuration, content delivery, application logic, security, and logging components. Apache uses configuration files in `/etc/httpd` to map incoming requests to the appropriate content, application logic, and security settings. `/etc/httpd` acts as the brain, Apache reads it and then decides paths or serves files or executes scripts.

![Web Server Architecture](images/Web_Server_Architecture.png)

The architecture follows a traditional CGI-based model, where Apache acts as the web server and delegates dynamic content generation to Perl-based TWiki scripts.

**Components:**

* **Apache Configuration (`/etc/httpd`)**: Defines virtual hosts, CGI handling, and access control policies.
* **Web Content (`/var/www`)**: Hosts static files and CGI entry points.
* **Application Layer (TWiki) (`/home/Downloads/TWiki/twiki`)**: Perl-based web application executed via Apache CGI.
* **Security Layer (`/etc/pki/tls`)**: Stores SSL/TLS certificates and private keys.
* **Logging Layer (`/var/log/httpd`)**: Captures access and error logs for monitoring and debugging.