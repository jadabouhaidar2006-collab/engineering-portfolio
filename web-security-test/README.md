# Web application security test

A security test of [OWASP Mutillidae II](https://github.com/webpwnized/mutillidae), a web app that is
vulnerable on purpose so people can practise. Everything ran on one Kali Linux virtual machine against
`localhost`. No outside system was touched.

**Set up:** Apache, MariaDB and PHP on Kali Linux (VirtualBox), then Mutillidae 2.12.8 on top.

## Findings

| # | Vulnerability | Where | What happened | Fix |
|---|---|---|---|---|
| 1 | SQL injection | `user-info.php` | One input returned all 40 accounts | Prepared statements, least-privilege database user |
| 2 | Stored cross-site scripting | `add-to-your-blog.php` | A saved script ran for every visitor | Encode output, add a Content-Security-Policy |
| 3 | OS command injection | `dns-lookup.php` | Shell commands ran as `www-data` | Do not build shell commands from user input, allow only valid hostnames |
| 4 | Local file inclusion | `index.php?page=` | The server displayed `/etc/passwd` | Fixed list of allowed pages |

![SQL injection returning 40 records](screenshots/sqli_header_browser.png)

## Passwords

The app stores passwords in plain text, so there was nothing to crack. To show why weak hashing is not
enough either, five sample passwords were hashed with MD5 and attacked with John the Ripper and Hashcat
using the rockyou word list. Four of the five were recovered. Slow, salted hashes such as bcrypt or
Argon2 are the right choice.

## Before and after

With the app's own protections switched on (security level 5), the same SQL injection returned 0 records
instead of 40.

![Same input with protections on: 0 records](screenshots/defense_sqli_level5_browser.png)

## Tools

Burp Suite (intercepting and replaying the login request), Wireshark (reading the same request on the
network), John the Ripper, Hashcat, Firefox, curl.
