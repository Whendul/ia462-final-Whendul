# Rootless Docker on an Ubuntu lab VM

The image runs the process as appuser, UID 10001. On a standard Docker host the daemon may still run as root. In rootless mode a user service starts both the daemon and its containers in a user namespace. A process running as root inside that namespace does not inherit root rights on the host.

Use a separate Ubuntu lab account with Docker Engine's rootless extras, uidmap, dbus user sessions and an allocation of at least 65,536 subordinate UIDs and GIDs. Check the allocation and install the service from the regular account.

```bash
command -v newuidmap newgidmap dockerd-rootless-setuptool.sh
grep "^$(id -un):" /etc/subuid /etc/subgid
dockerd-rootless-setuptool.sh install
systemctl --user enable --now docker
docker context use rootless
docker info --format '{{json .SecurityOptions}}'
docker info --format 'Cgroup version {{.CgroupVersion}}'
```

I would look for `name=rootless` and cgroup v2 with systemd delegation for cpu, memory and pids. The rootless image store is separate, so I would rebuild using the commands in the Section 3 README in this context. I would check the effective cgroup limits and the response on port 5080. Port 5080 does not require binding a privileged port. A rootless daemon cannot load a host AppArmor policy on its own. I would use the AppArmor capable Ubuntu host in Section 4 for that evidence. I would keep the sample daemon setting for user namespace remapping separate from this rootless setup.

[Docker rootless mode](https://docs.docker.com/engine/security/rootless/) and [resource limits](https://docs.docker.com/engine/security/rootless/tips/)
