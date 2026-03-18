# Filesystem Twiki-Apache Permissions and Ownership Configuration

After restoring the backup, file ownership and permissions must be adjusted to ensure proper operation of Apache and the TWiki application.

![Fix Permissions Architecture](../images/Fix_Permissions_Architecture.png)

## Set up permissions

Run the script as **root**:

```bash
[root@thuner-gw07 Filesystems_Twiki_Apache-Permissions]$ bash SetFilesystemPermissions.sh
```

This step is mandatory after extraction and must be executed before starting Apache. Incorrect permissions may result in:

* HTTP 403 errors
* TWiki write failures
* CGI execution issues

