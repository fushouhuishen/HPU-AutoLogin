# HPU-AutoLogin · 河南理工大学宿舍校园网自动登录

[![版本](https://img.shields.io/github/v/release/fushouhuishen/HPU-AutoLogin)](https://github.com/fushouhuishen/HPU-AutoLogin/releases/latest)
[![下载量](https://img.shields.io/github/downloads/fushouhuishen/HPU-AutoLogin/total)](https://github.com/fushouhuishen/HPU-AutoLogin/releases)
![Windows](https://img.shields.io/badge/Windows-10%20%2F%2011%20x64-0078D4)
[![MIT](https://img.shields.io/badge/license-MIT-238636)](LICENSE)

登录 Windows 后，工具会检查当前网络，在匹配的校园网上打开 Edge 完成认证。确认在线后，它会关闭自己打开的认证标签页，保留其他页面。

**[下载 Windows 安装包 · v1.0.0（44.9 MB）](https://github.com/fushouhuishen/HPU-AutoLogin/releases/download/v1.0.0/HPU-Portal-Windows.zip)** · [所有版本](https://github.com/fushouhuishen/HPU-AutoLogin/releases) · [反馈问题](https://github.com/fushouhuishen/HPU-AutoLogin/issues)

> ⚠⚠⚠适用于河南理工大学北校区宿舍的部分网络，南校区尚未测试。个人开源项目，非校方软件。⚠⚠⚠

## 首次安装

1. 使用 Windows 10 或 11 x64，确认已安装 Microsoft Edge，并已连接可信校园网。
2. 下载并完整解压 **HPU-Portal-Windows.zip**。安装包已包含 Node.js，GitHub 自动生成的源码压缩包不含运行环境。
3. 双击 **安装.cmd**，按提示输入学号和密码。安装完成后会立即运行一次。
4. 以后登录 Windows 时会自动运行。使用 Wi-Fi 时，请先在 Windows 中启用校园网自动连接。

## 哪些情况下会自动登录？

| 当前状态 | 工具行为 |
| --- | --- |
| 网络尚未就绪 | 等待约 45 秒，仍无法确认时跳过 |
| 其他网络或多条物理连接同时启用 | 跳过认证 |
| 门户提示设备已在线 | 等待跳转，看到在线时长和下线按钮后自动关页 |
| 显示登录表单 | 等待约 5 秒，再次检查网络，每次运行最多提交一次 |
| 未确认登录成功 | 保留认证页，方便查看提示 |

工具使用 HLG-SN 入口，忽略虚拟网卡。无线网络需满足 Windows 网络名称为 `HPU_WIFI` 且 IPv4 以 `10.` 开头。有线网络需满足网关为 `10.46.0.1` 且 IPv4 以 `10.46.` 开头。

## 查看状态、更换账号与卸载

按 **Win + R**，粘贴 `%LOCALAPPDATA%\HPU-Portal` 并回车。

- **手动登录** — 双击「校园网登录」快捷方式。
- **排查问题** — 打开 `status.txt` 查看最近一次运行结果。反馈时请遮挡学号、IP、密码及地址栏中的会话参数。
- **更换账号或密码** — 回到解压目录，重新运行「安装.cmd」。
- **卸载** — 关闭专用 Edge 窗口，双击「卸载软件.cmd」，输入 `Y` 确认。

## 隐私与安全

校园网门户使用 HTTP，传输内容可能被窃听或篡改。网络名称和网关不能证明网络可信。仅在可信校园网使用，勿在开启本机调试端口的专用 Edge 窗口浏览其他网站。

学号和密码通过 Windows DPAPI 加密保存在本机 `account.dat`。同一 Windows 账户下运行的软件仍可能解密。分享时请使用发布页的安装包，勿分享安装目录或浏览器数据。

## 开发与许可

使用 Node.js 24 运行 `node test.cjs`，测试模拟页面和网络判断。`portal.cjs` 负责网络识别和 Edge 自动化，`install.ps1` 与 `remove.ps1` 负责安装和卸载。从源码安装时，将 Windows x64 版 Node.js 24 的 `node.exe` 放在安装脚本旁，并附对应版本的许可文件。

本项目采用 [MIT 许可证](LICENSE)。Node.js 及其依赖的许可见 [NODE-LICENSE.txt](NODE-LICENSE.txt)。
