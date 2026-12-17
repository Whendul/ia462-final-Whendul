# Release Check network isolation

A client on the Docker host requests http://127.0.0.1:5080/health. Docker forwards that request to port 8080 of the Release Check container. Waitress listens inside the container. The published port binds only to the host loopback address.

The [launcher](../section3/run-hardened.sh) creates a user-defined bridge named ia462-final-bridge. It sets com.docker.network.bridge.enable_icc to false and rejects an existing bridge with a different driver or setting. The service has its own network namespace. The signing registry and unrelated applications stay on other networks. Restrict Docker administration because a daemon operator can attach another workload or change the port mapping.

The bridge setting limits direct communication between peers. Host processes can still reach the published service. Outbound connections can still use Docker routing. A production deployment should restrict egress at the host firewall and require authentication at the ingress proxy before enabling remote access.

Check the network driver, ICC value, published address and response while the application runs.

```bash
docker network inspect ia462-final-bridge --format '{{.Driver}} {{json .Options}}'
docker port ia462-final
curl -fsS http://127.0.0.1:5080/health
```
