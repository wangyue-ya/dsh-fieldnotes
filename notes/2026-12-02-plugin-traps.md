# DSH 插件最容易踩的五个坑

时间：2026-12-02。环境：Windows，DSH 桌面版，插件装在 `C:\Users\<USER>\.dsh`。

---

## 1. `"dsh": { "client": false }` 会让 DSH 直接起不来

**症状**：装完插件重启 DSH，进恢复模式，日志里一行：

```
client-modules: ... has a non-object dsh.client declaration
```

**判断**：`dsh.client` 这个键只接受**对象**。写 `false` 不是"关闭客户端"，是非法声明——解析器在这里抛异常，整个 client 模块加载链断掉，DSH 退回恢复模式。

**改动**：要么写成对象，要么把整条键删掉。

```jsonc
// 坏
"dsh": { "client": false }

// 好 —— 不要客户端就别声明
"dsh": { "server": { "port": 8788 } }
```

这条坑值得单列，因为报错信息里没有提到是哪个包。

---

## 2. CLI 找不到自己的入口：别猜路径，问运行时的自己

**症状**：插件 CLI 报 `Cannot find module .../lib/bin.js`，但文件明明存在。

**判断**：打包后的 DSH 目录结构和你以为的不一样（`app.asar/node_modules/...` 一层套一层），而且不同安装方式又不同。任何硬编码候选列表迟早全错。

**改动**：JS 侧用 `process.execPath` 反推，或者把候选里加上 `app.asar/node_modules/@deepseek-ai/dsh/lib/bin.js` 这类真实见过的位置。本质上——**运行中的进程知道自己在哪，不要替它猜**。

---

## 3. 硬编码 `C:\Program Files\nodejs\node.exe`

**症状**：脚本在开发机上好好的，换一台就 `spawn ENOENT`。

**判断**：Node 不装在默认位置（nvm、pnpm 自带、绿色版）是非常常见的事。

**改动**：按顺序探测，取第一个存在的：

```
NODE_BIN 环境变量 → which/where node → 常见安装路径兜底
```

一行 `which(node)` 抵得上五个候选路径。

---

## 4. 没有 npm 的时候，pnpm 也能补依赖

**症状**：`npm install` 直接不存在/不可用，但某段签名脚本缺 `jsdom` 和 SDK。

**判断**：DSH 生态里 pnpm 几乎总是有的，而 npm 不一定。

**改动**：`pnpm add jsdom`，然后跑仓库自带的 setup 脚本重新生成运行时依赖。别去手工拷贝 node_modules。

---

## 5. WebSocket 重连后 `ApiNotAvailable`

**症状**：消息桥断线重连，之后每次 `send_private_msg` 都抛 `ApiNotAvailable`——上游看起来"活着"，但发不出去。

**判断**：重连时 `_api_clients` 没有重新注册。连接层的"已连接"和 API 注册表的"可调用"是两件事。

**改动**：重连回调里重建 API 客户端表，而不是只重连 socket。或者直接重启承载它的容器，让状态从头来一遍——比在半死状态里猜便宜。

---

## 收尾

这五条的共同点：**报错都不指向真因**。第 1 条报的是模块链，第 2 条报的是文件不存在，第 5 条甚至不报错。

所以我的习惯变成：先看运行时真实行为，再看源码解释它，别反过来。
