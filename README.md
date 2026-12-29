# PCRCalculator Docker 镜像

> **本项目是基于上游 [cc004/PCRCalculator](https://github.com/cc004/PCRCalculator) 制作的 Docker 镜像和自动打包仓库，不是上游官方项目。**
> 上游的计算逻辑、模型、游戏资源及相关许可证归其各自权利人所有；本仓库只提供 Docker 打包配置和 GitHub Actions 自动构建工作流。

本仓库把上游发布的 Linux x64 服务端包 `PCRCalculator-*-server-linux.zip` 封装成单服务容器。
该程序是**只提供 HTTP API 的后端**，没有网页界面；主要接口为 `POST /simulate` 和 `POST /arena/suggest`。

## 镜像地址

GitHub Actions 成功运行后，镜像发布在 GitHub Container Registry（GHCR）：

```text
ghcr.io/rabbit714205/pcrcalculator
```

| 标签 | 含义 |
| --- | --- |
| `latest` | 当前最新正式 Release，定时和推送触发的构建会更新它；手动构建旧标签时不会 |
| `v2.11.1` 这样的版本标签 | 对应上游版本；同版本重新发布资源时会覆盖 |
| `v2.11.1-asset-691e5203ecb5` | 按上游 ZIP 的 SHA-256 前 12 位区分的内容标签，用来识别是否已构建 |

GHCR 新包默认是私有的。要在另一台机器上匿名拉取，请在 GitHub 的 **Packages** 页面进入该包设置，
把可见性改为 **Public**；如果保持私有，拉取端需要先使用拥有 `read:packages` 权限的令牌登录
`ghcr.io`。

## 使用已发布镜像

在装有 Docker Compose v2 的机器上，仓库根目录打开 PowerShell：

```powershell
$env:PCR_IMAGE = 'ghcr.io/rabbit714205/pcrcalculator:latest'
docker compose pull pcrcalculator
docker compose up -d --no-build
docker compose ps
```

`docker compose ps` 一开始显示 `starting`，完成首次初始化后应变为 `healthy`。
服务启动后，用仓库自带的示例验证：

```powershell
$payload = Get-Content -Raw -Encoding UTF8 .\smoke-test.json
$response = Invoke-RestMethod -Method Post -Uri http://127.0.0.1:8080/simulate `
  -ContentType 'application/json; charset=utf-8' -Body $payload -TimeoutSec 600
$response[0] | Select-Object Success, Message, BattleFrames
$response[0].OnceResult.currentDamage
```

应看到 `Success=True` 和伤害数值。示例取自[上游 API 文档](https://github.com/cc004/PCRCalculator/blob/v2.11.1/PCRCalculatorServer/API.md)；
若数据版本与示例 ID 不匹配，请换成当前数据支持的角色/敌人 ID。`/simulate` 的请求体必须是数组，
即使只计算一场。

停止服务：

```powershell
docker compose down
```

缓存保存在命名卷 `pcr-data` 中，`docker compose down` 不会删除它。只有确实要清空下载/计算缓存时
才使用 `docker compose down -v`。

需要更新运行中的容器时，重新执行：

```powershell
docker compose pull pcrcalculator
docker compose up -d --no-build
```

GitHub Actions 只负责构建和推送镜像，**不会自动登录服务器更新容器**。若需要服务器无人值守地
跟进最新镜像，可以在服务器上用 cron 定时执行上面两条命令，或使用 Watchtower / Kubernetes 等
拉取更新机制。

## 随上游更新：GitHub Actions 自动构建

工作流文件是 [.github/workflows/publish-image.yml](.github/workflows/publish-image.yml)。它使用
GitHub 自动发放的 `GITHUB_TOKEN` 推送镜像，不需要额外配置 PAT 或 Secret。

- 每小时的第 17 分钟检查上游 `cc004/PCRCalculator` 的 `releases/latest`。
- 只采用正式 Release 中名称匹配 `PCRCalculator-*-server-linux.zip` 的 Linux x64 发布包。
- 先核对 GitHub Release API 给出的 SHA-256，再校验下载到的 ZIP，然后解压到构建上下文。
- 定时运行会先查询 GHCR；同一份发布包已经构建过就跳过，不重复推送。
- 推送到本仓库的 `main` / `master` 时，只要 `Dockerfile`、工作流、`.dockerignore` 或许可证有变化就重新构建。
- 可在 **Actions → Publish GHCR image → Run workflow** 手动运行；`tag` 留空使用最新 Release，
  也可以填 `v2.11.1` 之类的上游标签。

**同版本重新发布也能跟上**：如果上游没有修改标签，但重新上传了内容不同的 Linux ZIP，GitHub API
报告的 digest 会变化，于是按内容生成的新标签不存在，工作流会重新构建并更新版本标签和 `latest`。
反过来，如果上游只改了源码或提交，却没有发布或更新 Release 里的 Linux ZIP，本工作流不会构建
那个提交；此时应等待上游发布资源，或另行设计从源码构建的工作流。

定时触发可能有延迟，`schedule` 只在默认分支上生效；公开仓库连续 60 天没有活动时，GitHub 可能
自动停用定时工作流。私有仓库的定期运行会消耗 Actions 分钟数，可把工作流里的 cron 频率调低。
详见 GitHub 的 [Events that trigger workflows](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)
和 [Working with the Container registry](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry)。

## 本地从上游发布包构建

除了使用 GHCR 上已发布的镜像，也可以自己从上游 ZIP 构建：

1. 从上游 [Releases](https://github.com/cc004/PCRCalculator/releases) 下载
   `PCRCalculator-<版本>-server-linux.zip`。
2. 在仓库根目录解压到 `stage/`，确认存在 `stage/publish/PCRCalculatorServer`。例如：

   ```powershell
   Expand-Archive -LiteralPath .\PCRCalculator-<版本>-server-linux.zip -DestinationPath .\stage
   docker compose up -d --build
   ```

   上游 ZIP 的根目录是 `publish/`，所以解压后路径应为 `stage/publish/`。`stage/` 已被 `.gitignore`
   忽略，不需要提交。不要直接提交上游二进制，尤其是超过 GitHub 单文件限制的 `PCRCalculatorServer`。

不想用 Compose 时也可以直接构建：

```powershell
docker build --build-arg PCR_PACKAGE_DIR=stage/publish -t pcrcalculator:latest .
docker run -d --name pcrcalculator --restart unless-stopped `
  -p 127.0.0.1:8080:8080 -v pcr-data:/data pcrcalculator:latest
```

## 配置

| 设置 | 默认值 | 说明 |
| --- | --- | --- |
| `PCR_PORT` | `8080` | 映射到宿主机的端口；容器内服务固定监听 8080 |
| `PCR_BIND_ADDR` | `127.0.0.1` | 宿主机监听地址，默认只允许本机访问 |
| `PCR_IMAGE` | `pcrcalculator:latest` | Compose 使用的镜像名；设为 `ghcr.io/rabbit714205/pcrcalculator:latest` 可运行已发布镜像 |
| `pcr-data` 卷 | `/data` | 下载的数据与数据库缓存；应用以 UID 1654 运行 |

需要从局域网访问时，可以在当前 PowerShell 会话中设置监听地址再启动：

```powershell
$env:PCR_BIND_ADDR = '0.0.0.0'
$env:PCR_PORT = '18080'
docker compose up -d
```

服务本身**没有身份认证，也没有配置 CORS**，模拟还会占用较多 CPU 和内存。不要把 8080 端口直接
暴露到公网；对外使用时请放在带认证、限流和 HTTPS 的反向代理后面。若需要固定数据版本，可按
[上游 API 文档的“数据版本”一节](https://github.com/cc004/PCRCalculator/blob/v2.11.1/PCRCalculatorServer/API.md#12-数据版本)
设置 `PCRCALC_VERSION_DATA`；版本配置应与请求、客户端所用版本一致。

## 镜像实现

- 基础镜像为 `mcr.microsoft.com/dotnet/runtime-deps:8.0.34-bookworm-slim`（固定 digest，并用
  `--platform=linux/amd64` 选择其 amd64 镜像）。发布包是自包含 .NET 8 程序，构建时只复制文件，
  不下载 NuGet 包，不需要 SDK 或源码编译。
- 只支持 `linux/amd64`（x86_64），不支持原生 arm64。
- 运行用户为镜像自带的非 root 用户 `app`（UID/GID 1654），工作目录 `/app`。
  业务数据目录通过环境变量固定为 `/data`，发布文件保留在 `/app`。
- 启动命令等价于 `./PCRCalculatorServer --server --host 0.0.0.0 --port 8080`。
- 健康检查只做本机 TCP 连接测试，因为服务没有 `/health` 或首页路由。
- 首次启动通常会联网获取或校验版本与数据库，可能要花数分钟。

## 许可证与注意事项

- 上游当前采用 [MZQ Noncommercial and Source-Sharing License 1.0](https://github.com/cc004/PCRCalculator/blob/v2.11.1/LICENSE)，
  仅允许非商业使用，并对修改、分发及对外提供服务规定了公开对应源码等义务。容器化不会豁免这些
  条款；发布镜像、分发镜像或对外服务前请核对并遵守上游许可证。上游许可证已随镜像复制到
  `/usr/share/doc/pcrcalculator/LICENSE`。
- 上游发布包使用自包含 .NET 8 运行时，而 .NET 8 的支持已于 2026-11-10 结束。本仓库固定最终版
  8.0.34 运行时依赖基础镜像以兼容现有发布包；若要长期对外运行，建议用受支持的 .NET 版本重新
  发布服务端并更新基础镜像。
