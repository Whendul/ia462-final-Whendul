SELECT uid, gid, CASE WHEN shell IN ('/bin/bash','/bin/sh','/usr/sbin/nologin','/bin/false') THEN shell ELSE 'other' END AS shell FROM users ORDER BY uid, gid, shell;

SELECT k.uid, k.algorithm, sha256(k.key) AS key_digest FROM users AS u JOIN authorized_keys AS k ON u.uid = k.uid ORDER BY k.uid, key_digest;

SELECT CASE WHEN path LIKE '/home/%' OR path LIKE '/mnt/%' THEN sha256(path) ELSE path END AS binary_path, permissions FROM suid_bin ORDER BY binary_path;

SELECT path, sha256 FROM hash WHERE path IN ('/etc/passwd','/etc/shadow','/etc/sudoers') ORDER BY path;

SELECT name, size FROM kernel_modules ORDER BY name;

SELECT DISTINCT port, protocol, family FROM listening_ports WHERE port > 0 ORDER BY port, protocol, family;

SELECT type, tty, time FROM logged_in_users ORDER BY type, tty, time;
