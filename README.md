# SCUNET 登录按钮

在 Mac 的 Dock 里点一下，即可用四川大学 SCUNET 认证页记住的账号和密码登录。应用只在打开时尝试提交一次。需要验证码或补填信息时，会显示学校的原登录页。

## 下载与使用

[下载 macOS 应用（Apple 芯片，macOS 14 或更新版本）](https://raw.githubusercontent.com/Hanxu-Yan/SCUNET-login/main/downloads/SCUNET-login-macOS-arm64.zip)

1. 解压 ZIP，将「川大校园网登录.app」移入「应用程序」，再拖到 Dock。
2. 连接 SCUNET。**第一次需要认证时**，点 Dock 图标，在学校页面输入账号和密码，勾选「记住密码」后登录。如果此时已在线，应用会提示已登录并退出。
3. 下次需要认证时，再点一次图标。若网站清除了保存的凭据，可以在应用中重新填写。

使用 ClashX Pro 时，第一次点按钮可能会看到 macOS 询问是否允许控制 ClashX Pro，请点「允许」。之后点 Dock 图标，应用会先直连检查网络。已在线时会提示并退出。需要认证且 ClashX Pro 系统代理开着时，应用会先关闭代理，再打开学校页面，等认证成功后恢复。直接关窗或按 ⌘Q 也会恢复。原本关闭时会直接认证。

预编译应用使用本地临时签名（ad hoc），未经 Apple 公证。也可以运行[构建脚本](build.sh)自行构建。
