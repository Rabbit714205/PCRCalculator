# PCRCalculator Docker 镜像

> 本项目是基于上游 [cc004/PCRCalculator](https://github.com/cc004/PCRCalculator) 制作的 Docker 镜像，非上游官方项目。

本仓库将上游的 Linux x64 服务端发布包封装为 HTTP API 容器，没有网页界面。
GitHub Actions 会定时检查上游 Release，并自动构建、发布新镜像。

## 镜像

```text
ghcr.io/rabbit714205/pcrcalculator:latest
```

版本标签如 `v2.11.1`。GHCR 包默认私有；匿名拉取前请在 GitHub Packages 页面把可见性改为 Public，
私有拉取则需要先执行 `docker login ghcr.io`。

## 启动

```powershell
$env:PCR_IMAGE = 'ghcr.io/rabbit714205/pcrcalculator:latest'
docker compose pull pcrcalculator
docker compose up -d --no-build
```

默认监听 `0.0.0.0:8080`，同一局域网的其他主机可通过 `http://<运行容器主机的IP>:8080` 访问。
只允许本机访问时，先设置 `$env:PCR_BIND_ADDR = '127.0.0.1'` 再启动。Windows 防火墙如拦截连接，
需要放行本网段的 TCP 8080 端口。

| 环境变量 | 默认值 | 说明 |
| --- | --- | --- |
| `PCR_PORT` | `8080` | 宿主机端口，容器内固定监听 8080 |
| `PCR_BIND_ADDR` | `0.0.0.0` | 宿主机监听地址；设为 `127.0.0.1` 仅限本机 |

## 调用示例

`POST /simulate` 的请求体必须是数组。从本机调用：

```powershell
$payload = Get-Content -Raw -Encoding UTF8 .\smoke-test.json
$response = Invoke-RestMethod -Method Post -Uri http://127.0.0.1:8080/simulate `
  -ContentType 'application/json; charset=utf-8' -Body $payload -TimeoutSec 600
$response[0].Success
$response[0].OnceResult.currentDamage
```

`smoke-test.json` 是按上游 API 文档构造的单场示例。其他主机访问时把 `127.0.0.1` 换成运行容器的
主机 IP，例如 `http://192.168.2.26:8080/simulate`。另一个接口是 `POST /arena/suggest`。

服务没有身份认证，请仅在可信局域网使用，不要直接暴露到公网。

## 许可证

上游采用 [MZQ Noncommercial and Source-Sharing License 1.0](https://github.com/cc004/PCRCalculator/blob/v2.11.1/LICENSE)，
仅允许非商业使用；完整条款以上游许可证为准。许可证已随镜像复制到 `/usr/share/doc/pcrcalculator/LICENSE`。
