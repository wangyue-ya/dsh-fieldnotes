# scripts

## slim-dsh.ps1

从 `~/.dsh` 里收回硬盘。DSH 跑久了会长出几样重复的大家伙：每个 Chrome profile 一份组件缓存、每个组件一份 155 MB 的 crx、几套 ffmpeg 叠着放，加起来轻松过 GB。

```powershell
.\slim-dsh.ps1 -DryRun   # 只报告
.\slim-dsh.ps1           # 真删
```

只动三样：不在运行中的 profile 里的 `component_crx_cache`、`tools/ffmpeg` 下除 `bin` 外的副本、`ff.zip`。

**不动**：cookie / 登录态 / profile 本体、正在被 `chrome.exe --user-data-dir` 挂着的目录、`bin/ffmpeg.exe`、Chrome 的 `vti-b-p32-visual.quant.ort`。

`vti-b-p32-visual.quant.ort` 是 Chrome Privacy Sandbox 的模型，168 MB 一份。删了 Chrome 联网会自己重下，但离线时会缺组件——比纯缓存高一档风险，所以不在脚本里自动删，留给人判断。

### 2026-12-02 实测

6 个 profile 的机器上跑了一次：`93.47 GB → 95.90 GB`，回收 **2.43 GB**。

| 回收 | 对象 |
| --- | --- |
| ~0.94 GB | 5 个未在用 profile 的 `component_crx_cache` |
| 843 MB | 5 个未在用 profile 的 `ProvenanceData`（`.ort` 模型） |
| 497 MB | `tools/ffmpeg/ffmpeg-master-latest-win64-gpl/`（和 `bin/` 重复） |
| 191 MB | `tools/ffmpeg/ff.zip`（已解压，源包不留） |

`.ort` 那次是**手工删的，脚本里仍然不删**：机器上这几个 profile 全是自动化脚本在用，而国内 Chrome 的 Privacy Sandbox 本来就不生效，模型纯占地。换个环境（离线机、真在跑 PS 测试的机器）判断可能相反，所以脚本不替人做这个决定，交给 `-DryRun` 列出来后自己看。
