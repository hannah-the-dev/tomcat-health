# Check Tomcat

A single-file Windows tool that checks whether a Tomcat application URL returns the HTTP status you expect. Use it after starting Tomcat or deploying an application. The default check uses Windows PowerShell and works without a JDK.

## Quick start

1. Download [Check-Tomcat.cmd](./Check-Tomcat.cmd).
2. Open the file in a text editor. Near the top, change `TOMCAT_CHECK_URL` from `http://localhost:8080/` to a URL in your application that accepts a read-only GET. If the default URL is the one you want to check, skip this step.
3. Save and double-click the file. Press **Enter** to check again, or type **q** and press **Enter** to quit.

For example, if your app serves a health endpoint at `/myapp/health`, a successful check looks like this:

```text
ENDPOINT READY - http://localhost:8080/myapp/health  [HTTP 200]
Enter = check again, q = quit:
```

Choose the URL that reflects what you want to verify. A 200 from the Tomcat welcome page confirms that the welcome page is reachable. An application health endpoint can also report whether that application is ready.

## Settings

Edit the defaults at the top of the file, or set environment variables before launching it. Existing environment variables take precedence.

| Variable | Default | Purpose |
| --- | --- | --- |
| `TOMCAT_CHECK_URL` | `http://localhost:8080/` | Absolute HTTP or HTTPS URL to check. |
| `TOMCAT_EXPECT_STATUS` | `200` | Expected response code. Use `204` for a health endpoint that returns No Content. |
| `TOMCAT_CHECK_JVM` | `0` | Set to `1` to inspect the local JVM for deadlocks before the HTTP check. |

To check once from PowerShell without editing the file:

```powershell
$env:TOMCAT_CHECK_URL = 'http://localhost:8080/myapp/health'
.\Check-Tomcat.cmd --no-pause
```

## Reading the result

| Output | Meaning |
| --- | --- |
| `ENDPOINT READY` | The configured URL returned the expected HTTP status. |
| `UNEXPECTED RESPONSE` | The endpoint responded with a different status. Redirects appear with their original status code. |
| `DEADLOCK` | The optional JVM check detected a deadlock and stopped before sending the HTTP request. |
| `UNCONFIRMED` | The check could not complete. The message includes the reason, such as a connection timeout or a missing JVM tool. |

The HTTP request has a three-second timeout. For the optional JVM check, use a loopback URL that connects directly to Tomcat's listening port. The tool locates the process that owns the port and runs `jstack.exe`, looking first in `%JAVA_HOME%\bin` and then on `PATH`. Run it under a Windows account that can inspect that JVM.
