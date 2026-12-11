# SCUNET 登录按钮

在 Mac 的 Dock 里点一下，即可用四川大学 SCUNET 认证页记住的账号和密码登录。应用只在打开时尝试提交一次。需要验证码或补填信息时，会显示学校的原登录页。

## 下载与使用

[下载 macOS 应用（Apple 芯片，macOS 14 或更新版本）](https://raw.githubusercontent.com/Hanxu-Yan/SCUNET-login/main/downloads/SCUNET-login-macOS-arm64.zip)

1. 解压 ZIP，将「川大校园网登录.app」移入「应用程序」，再拖到 Dock。
2. 连接 SCUNET。**第一次需要认证时**，点 Dock 图标，在学校页面输入账号和密码，勾选「记住密码」后登录。如果此时已在线，应用会提示已登录并退出。
3. 下次需要认证时，再点一次图标。若网站清除了保存的凭据，可以在应用中重新填写。

使用 ClashX Pro 时，第一次点按钮可能会看到 macOS 询问是否允许控制 ClashX Pro，请点「允许」。之后点 Dock 图标，若 ClashX Pro 系统代理开着，应用会先关闭它，等认证成功后恢复。直接关窗或按 ⌘Q 也会恢复。原本关闭时会直接认证。

预编译应用使用本地临时签名（ad hoc），未经 Apple 公证。也可以按下方步骤自行构建。

ZIP 的 SHA-256 为 `a07f301fd9d4bc20a27efbfecd11e869dcfb5fb4cf1a59d0b302b8614a85a9a3`。

## 工作方式

应用使用 macOS 的 WKWebView 加载学校认证页。「记住密码」由学校页面处理，网页数据保存在应用自己的 WebKit 数据目录。应用检查表单是否已填好，再点击页面上的登录按钮。填入新密码、处理验证码和选择服务均在学校页面完成。

应用根据通往认证服务器的接口和 DHCP 下发的川大 DNS 辨认校园网，使用校内认证地址 `http://192.168.2.135/`。如果学校调整这些配置，可以从提示窗口选择在浏览器中打开认证页。

只切换 ClashX Pro 的「设置为系统代理」。应用会核对当前代理端口是否属于正在运行的 ClashX Pro，通过它自己的切换命令操作，并检查结果。增强模式（TUN）和其他 VPN 客户端需要单独管理。如果登录应用被强制退出，可再点一次图标，让应用尝试恢复同一次运行的 ClashX Pro。

## 从源码构建

在 macOS 上安装 Xcode 或 Xcode Command Line Tools，在仓库根目录运行：

```sh
./build.sh
```

构建产物位于 `build/川大校园网登录.app`，使用本机架构和本地签名。项目采用 [MIT 许可证](LICENSE)。

可运行 `./Tests/run.sh` 验证代理开关和恢复逻辑，或用 `./Tests/run.sh --inspect` 只读检查当前 Mac 的代理状态。
