```bash
[root@thuner-gw ~]# grep "thuner-gw" /var/www/html/cpp/home/links.htm
          <td  ><p><a href="http://thuner-gw.cpp.ualberta.ca/do/view/ATLAS/ComputingInformation">University of Alberta</a></p></td>
      <p class="side"><!-- #BeginLibraryItem "/Library/cpptwiki.lbi" --><a href="http://thuner-gw.cpp.ualberta.ca/do/view/Main/WebHome">CPP Research
```
```bash
[root@thuner-gw ~]# grep "thuner-gw" /var/www/html/index.html
<meta http-equiv="refresh" content="00; URL=http://thuner-gw.cpp.ualberta.ca/cpp/">
```


```bash
[root@thuner-gw07 ~]# sed -i 's/thuner-gw\.cpp\.ualberta\.ca/thuner-gw07.cpp.ualberta.ca/g' /var/www/html/cpp/home/links.htm
[root@thuner-gw07 ~]# grep "thuner-gw07" /var/www/html/cpp/home/links.htm
          <td  ><p><a href="http://thuner-gw07.cpp.ualberta.ca/do/view/ATLAS/ComputingInformation">University of Alberta</a></p></td>
      <p class="side"><!-- #BeginLibraryItem "/Library/cpptwiki.lbi" --><a href="http://thuner-gw07.cpp.ualberta.ca/do/view/Main/WebHome">CPP Research
```

```bash
[root@thuner-gw07 ~]# sed -i 's/thuner-gw\.cpp\.ualberta\.ca/thuner-gw07.cpp.ualberta.ca/g' /var/www/html/index.html
[root@thuner-gw07 ~]# grep "thuner-gw07" /var/www/html/index.html
<meta http-equiv="refresh" content="00; URL=http://thuner-gw07.cpp.ualberta.ca/cpp/">
```
