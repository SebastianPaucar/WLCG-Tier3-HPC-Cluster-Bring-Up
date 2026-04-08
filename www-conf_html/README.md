# `/var/www/html/` Migration Configuration for TWiki + Apache

The **Web Content Layer** `/var/www/html` plays a core role within the ATLAS-Alberta Apache HTTP Server environment integrated with TWiki (CGI-based Perl application). Note that Apache serves content from two main sources:

* **Static Content (`DocumentRoot`):** Defined in `/etc/httpd/conf/httpd.conf`.

```bash
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf/httpd.conf | grep -E "DocumentRoot"
DocumentRoot "/var/www/html"
```

This means that any request not matched by special directives such as `ScriptAlias` is resolved relative to `/var/www/html`. Files are served **directly by Apache**, without interpretation.

* **Dynamic Content (CGI via TWiki):** Configured in `/etc/httpd/conf.d/twiki.conf`.

```bash
[root@thuner-gw07 ~]# grep -vE '^\s*#' /etc/httpd/conf.d/twiki.conf | grep -E "ScriptAlias"
ScriptAlias /do "/home/Downloads/TWiki/twiki/bin"
ScriptAlias /pub         "/home/Downloads/TWiki/twiki/bin/viewfile"
```

This means requests starting with `/do/` **are not served from** `/var/www/html/`. TWiki is invoked only when URLs match `ScriptAlias` rules. The connection between both layers is purely URL-based. They are routed to TWiki Perl CGI scripts. Here is the  **WWW + Apache + Twiki** architecture:

![www-conf_html Architecture](../images/www-conf_html_Architecture.png)

So we can verify the **role of `/var/www/html`:**

* **Entry Point Layer (Static Frontend):** Files such as `/var/www/html/index.html` acts as **initial entry points** into the system. It operates entirely at the client side (browser), Redirect users to application-specific paths and provide initial navigation into the system.
* **Navigation Layer:** Files such as `/var/www/html/cpp/home/links.htm` contain links that provides navigation into TWiki, bridges static HTML and dynamic TWiki endpoints, and encodes application entry URLs.

Even more, by cheking:

```bash
[root@thuner-gw07 ~]# grep -r "thuner-gw" /var/www/html/
/var/www/html/cpp/home/links.htm:          <td  ><p><a href="http://thuner-gw.cpp.ualberta.ca/do/view/ATLAS/ComputingInformation">University of Alberta</a></p></td>
/var/www/html/cpp/home/links.htm:      <p class="side"><!-- #BeginLibraryItem "/Library/cpptwiki.lbi" --><a href="http://thuner-gw.cpp.ualberta.ca/do/view/Main/WebHome">C\
PP Research
/var/www/html/index.html:<meta http-equiv="refresh" content="00; URL=http://thuner-gw.cpp.ualberta.ca/cpp/">
```

We see `/var/www/html/index.html` redirects user to `/cpp/`, while `/var/www/html/cpp/home/links.htm` encodes to `/do/`. Both are the only files under `/var/www/html/` that point to the source machine's hostname `thuner-gw.cpp.ualberta.ca`. `/var/www/html/cpp/` is the **static content repository** that contains static HTML pages and navigation structure, with this content served directly by Apache and it is independent from TWiki executions (not processed by CGI).

> Files in /var/www/html contain hardcoded URLs with the machine's hostname. The browser uses this hostname directly, and it must match Apache `ServerName`, Twiki `DefaultUrlHost` and the DNS configuration. `/var/www/html` is not part of TWiki (it does not execute TWiki code or read TWiki configs: it only links to TWiki endpoints). `/var/www/html` controls user entry flow (it determines how users reach TWiki and defines initial navigation paths). `/var/www/html` and TWiki are coupled through hardcoded URLs (`/do/view/...`) and shared hostname.).

> `/var/www/html` does not execute TWiki, it points to it. It acts as a launcher and navigation layer, while Apache and TWiki handle execution and content generation.

## `/var/www/html/index.html` Migration Configuration

This is a static HTML file served directly by Apache. It lives in the default `DocumentRoot` (`/var/www/html/`) and Apache serves it when user visits `http://thuner-gw.cpp.ualberta.ca/`. Let's check it:

```bash
[root@thuner-gw ~]# grep "thuner-gw" /var/www/html/index.html
<meta http-equiv="refresh" content="00; URL=http://thuner-gw.cpp.ualberta.ca/cpp/">
```

We see this is a client-side redirect (HTML meta refresh), not Apache logic. It acts as an entry point and redirect users to `/cpp/`. Note that the hostanem `thuner-gw.cpp.ualberta.ca` is hardcoded inside HTML. This means the browser will explicitly request that hostname. It does not depend on Apache `ServerName`, TWiki configuration and DNS resolution beyond standard lookup. Before IP and hostname changes on the new machine, we can update it just for testing:

```bash
[root@thuner-gw07 ~]# sed -i 's/thuner-gw\.cpp\.ualberta\.ca/thuner-gw07.cpp.ualberta.ca/g' /var/www/html/index.html
[root@thuner-gw07 ~]# grep "thuner-gw07" /var/www/html/index.html
<meta http-equiv="refresh" content="00; URL=http://thuner-gw07.cpp.ualberta.ca/cpp/">
```

Now users can test the `thuner-gw07` temporary web by visting `http://thuner-gw07.cpp.ualberta.ca/cpp/`. 

## `/var/www/html/cpp/home/links.htm` Migration Configuration

It is a static HTML navigation page served directly by Apache from the `DocumentRoot`. It is NOT executed, NOT parsed by Perl, and NOT part of TWiki. It is purely client-side navigation glue. Let's see it:

```bash
[root@thuner-gw07 ~]# grep "thuner-gw" /var/www/html/cpp/home/links.htm
          <td  ><p><a href="http://thuner-gw.cpp.ualberta.ca/do/view/ATLAS/ComputingInformation">University of Alberta</a></p></td>
      <p class="side"><!-- #BeginLibraryItem "/Library/cpptwiki.lbi" --><a href="http://thuner-gw.cpp.ualberta.ca/do/view/Main/WebHome">CPP Research
```

When clicked, it tells to the browser go to `/do/view/Main/WebHome` on the host. `links.htm` does not call TWiki directly, it triggers an HTTP request that Apache will later route to TWiki. When Apache receives `/do/view/Main/WebHome`, `twiki.conf` becomes relevant through `ScriptAlias /do "/home/Downloads/TWiki/twiki/bin"`, so Apache rewrites internally `/do/view/Main/WebHome` to `/home/.../twiki/bin/view/Main/WebHome`. Since `SetHandler cgi-script` in `twiki.conf`, Apache runs `/home/.../twiki/bin/view` (Perl script):

```bash
[root@thuner-gw07 ~]# ls -lZ /home/Downloads/TWiki/twiki/bin/view
-rwxr-xr-x. 1 root apache unconfined_u:object_r:httpd_sys_script_exec_t:s0 1381 Nov 29  2015 /home/Downloads/TWiki/twiki/bin/view
```

With arguments `Main WebHome`. Insied the `view` script, the TWiki engine and `LocalSite.cfg` is loaded. It resolves `Web` as `Main` and `Topic` as `WebHome`. So this cycle generates HTML dynamically. The response goes back to browser (Apache sends TWiki output), so browser renders page.

> `links.htm` is a static navigation entry point into TWiki. It is a manual URL dispatcher at the HTML layer. 

The browsers trusts the URL literally. Again, we can change `thuner-gw` for `thuner-gw07` temporarily just for testing purposes. 

```bash
[root@thuner-gw07 ~]# sed -i 's/thuner-gw\.cpp\.ualberta\.ca/thuner-gw07.cpp.ualberta.ca/g' /var/www/html/cpp/home/links.htm
[root@thuner-gw07 ~]# grep "thuner-gw07" /var/www/html/cpp/home/links.htm
          <td  ><p><a href="http://thuner-gw07.cpp.ualberta.ca/do/view/ATLAS/ComputingInformation">University of Alberta</a></p></td>
      <p class="side"><!-- #BeginLibraryItem "/Library/cpptwiki.lbi" --><a href="http://thuner-gw07.cpp.ualberta.ca/do/view/Main/WebHome">CPP Research
```

So now the entry points into TWiki is updated, and users can enter in the correct (temporary) `thuner-gw07` system.

> `links.htm` is the bridge between static web content and TWiki. It does NOT execute TWiki. It does NOT interact with Perl directly. It simply generates HTTP requests that Apache routes to TWiki. Without it, users don’t reach TWiki. Without `twiki.conf`, its links don’t work. Without Perl/TWiki, nothing is rendered.

## Set up the configuration

To run this `README.md`, execute as **root**:

```bash
[root@thuner-gw07 www-conf_html] bash www-conf_html.sh
```
