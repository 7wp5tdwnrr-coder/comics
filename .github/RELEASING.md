# 编译与发布规范

## 合并与发布

1. 普通 PR 逐个合并。每个 PR 的最新提交须通过 `CI / Analyze and test Flutter`，合并后等待对应 `master` 提交的 `Prepare and publish release` 工作流成功，再处理下一个 PR。
2. 普通 PR 全部合并后，确认 Release Please PR 的版本和变更记录已涵盖本轮所有合并。等待该 PR 最新提交的 CI 成功，最后合并 Release Please PR。
3. `master` 的分析与测试通过后，由 Release Please 创建版本标签和 GitHub Release。打包从该标签检出源码，Android 和 iOS 都通过产物校验后才上传。完成条件为 GitHub Release 上同时存在两个安装包，并且各自都有 GitHub 提供的 SHA-256 摘要。
4. 已创建 Release 但打包或上传失败时，从 `master` 手动运行 `Build Android and iOS`，填写该 Release 的原始标签。工作流把同名产物重新上传至该 Release。

为 Release Please 配置仓库 Secret `RELEASE_PLEASE_TOKEN`，使用能够更新 Release 与 PR 的 GitHub App 安装令牌或有相应权限的 PAT，才能自动触发发布 PR 的检查。使用内置令牌时，请从发布 PR 当前分支手动运行 `CI`，确认运行对应最新提交，再合并。

## 构建与产物

- 临时验收从待验收的分支手动运行 `Build Android and iOS`，留空 `release_tag`。产物保存在该次 Actions 运行中，文件名用 `build-<12 位提交 SHA>` 代替发行标签。Android 构建需要仓库的签名 Secrets。
- 正式资产采用 `软件名称-实际发布标签-架构.扩展名`。Android 发布 `Comics-<tag>-arm64.apk`，只包含 `arm64-v8a`，并验证发布证书。iOS 发布 `Comics-<tag>-arm64.ipa`，包含未签名的 ARM64 设备应用。
- 使用 GitHub Release 为每个资产记录的 SHA-256 摘要。校验下载文件时，将本地计算值与该资产的 `digest` 字段比较。禁止生成或上传 `SHA256SUMS.txt`。
- 增加桌面发行目标时，macOS 使用带 `Applications` 快捷方式的 DMG，Windows 使用 EXE 安装器，Debian/Ubuntu 使用 DEB。文件名按实际架构标记。先运行只构建的工作流，在每个目标平台分别验证安装、启动和卸载或移除，再单独开安装包 PR，依次等待 PR CI 和合并后的主分支 CI。
