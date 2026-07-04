# codex-custom-image

`codex-custom-image` 是一个独立维护的 Codex 全局图片生成 Skill 仓库。

它提供 `imagegen-custom-env`：一个包在官方 `$imagegen` 之上的轻量 wrapper。目标是让 Codex 在图片生成/编辑任务中默认优先使用项目级自定义 OpenAI 网关配置，同时保留官方 Image Gen Skill 的升级兼容性和 fallback 行为。

## 核心能力

- 将自定义图片生成 Skill 配置为 Codex 图片生成的默认 Skill。
- 优先读取当前项目 `.env` 中的 `OPENAI_BASE_URL` 和 `OPENAI_API_KEY`。
- 当项目 `.env` 缺失或不完整时，读取 macOS `launchctl getenv` 中的同名变量。
- 如果没有完整自定义凭据，或自定义 endpoint/key 失败，则降级到官方 `$imagegen` 工作流。
- 使用全局但仅对该 Skill 生效的隔离 Python runtime。
- 首次使用或 runtime 失效时自动检测并辅助创建专用 Python 环境。
- 保持官方内置 Image Gen CLI 不变，减少未来官方升级时的兼容风险。

## 仓库结构

```text
codex-custom-image/
├── README.md
├── LICENSE
├── tools/
│   └── install.sh
└── skills/
    └── imagegen-custom-env/
        ├── SKILL.md
        ├── agents/
        │   └── openai.yaml
        └── scripts/
            └── imagegen_custom_env.py
```

`skills/imagegen-custom-env/` 是可安装到 Codex 的 Skill 目录。仓库级文档、安装脚本和 Git 配置放在 Skill 目录外，避免污染 Codex Skill 的运行结构。

## 安装

从仓库根目录执行：

```bash
./tools/install.sh
```

默认安装到：

```text
~/.codex/skills/imagegen-custom-env
```

如果你使用自定义 `CODEX_HOME`：

```bash
CODEX_HOME=/path/to/.codex ./tools/install.sh
```

安装脚本会同步 `skills/imagegen-custom-env/` 到 `$CODEX_HOME/skills/imagegen-custom-env`，并排除 `__pycache__` 和 `.pyc` 文件。

## 默认图片 Skill 行为

自定义 Skill 的 `agents/openai.yaml` 配置为：

```yaml
policy:
  allow_implicit_invocation: true
```

配合本机官方内置 Image Gen Skill 的：

```yaml
policy:
  allow_implicit_invocation: false
```

新会话中普通图片生成请求会优先注入 `imagegen-custom-env`，从而默认进入自定义凭据解析路径。官方 `$imagegen` 仍作为 fallback 工作流存在。

## 凭据来源优先级

自定义凭据必须同时包含：

```text
OPENAI_BASE_URL
OPENAI_API_KEY
```

解析顺序：

1. 当前项目 `.env`
2. `launchctl getenv OPENAI_BASE_URL` 和 `launchctl getenv OPENAI_API_KEY`
3. 官方 `$imagegen` fallback

普通进程继承环境变量不会被当作自定义凭据来源。这是有意设计：自定义来源只允许项目 `.env` 和 `launchctl`。

### 项目 `.env`

Skill 会从当前工作目录向父目录查找最近的 `.env`。

支持格式：

```dotenv
OPENAI_BASE_URL=https://example.test/v1
OPENAI_API_KEY=sk-...
export OPENAI_BASE_URL="https://example.test/v1"
```

如果 `.env` 只提供其中一个变量，缺失变量可以由 `launchctl` 补齐。此时运行时会报告 `mixed` 来源。

### launchctl

macOS 下读取：

```bash
launchctl getenv OPENAI_BASE_URL
launchctl getenv OPENAI_API_KEY
```

`launchctl` 只用于补齐项目 `.env` 中缺失的变量，不覆盖 `.env` 已有值。

## 将 launchctl 凭据写入项目 `.env`

如果项目 `.env` 缺失或不完整，而 `launchctl` 有可复用值，Skill 会提示先征得用户同意，再执行持久化。

写入缺失值：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  --cwd /path/to/project \
  persist-env
```

明确只写缺失值：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  --cwd /path/to/project \
  persist-env --missing-only
```

用 `launchctl` 值覆盖项目 `.env` 已有值：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  --cwd /path/to/project \
  persist-env --overwrite
```

不要静默运行 `persist-env`。它会把凭据写入项目文件，必须先得到用户明确许可。

## 专用 Python Runtime

该 Skill 使用隔离的全局 Python runtime，仅对 `imagegen-custom-env` 生效。

默认 venv：

```text
~/.codex/state/imagegen-custom-env/venv
```

配置文件：

```text
~/.codex/state/imagegen-custom-env/config.json
```

Python 解析顺序：

1. 命令行 `--python`
2. `IMAGEGEN_CUSTOM_ENV_PYTHON`
3. `$CODEX_HOME/state/imagegen-custom-env/config.json`
4. `$CODEX_HOME/state/imagegen-custom-env/venv`
5. 系统可发现 Python 候选

runtime 需要兼容：

```text
openai
pillow
```

脚本会验证 OpenAI SDK 是否包含官方 Image Gen CLI 需要的图片参数。

## 安装或刷新 Python Runtime

创建默认隔离 runtime：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" setup-python
```

指定 `uv` 请求的 Python 版本：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  setup-python --python-request 3.12
```

刷新已有 runtime：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  setup-python --reinstall
```

指定 venv 路径：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  setup-python --venv-path /path/to/venv
```

安装逻辑优先使用 `uv`，因为它能在 macOS 和 Windows 上辅助 provision 指定 Python 版本。若 `uv` 不可用或失败，则回退到当前解释器的 stdlib `venv`。

## 诊断

检查当前项目凭据和 runtime：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" doctor
```

详细检查：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" doctor --verbose
```

查看保存的 runtime 配置：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" show-config
```

典型输出包含：

```text
cwd: ...
project_env: ...
python: ...
source: .env | launchctl | mixed | none
OPENAI_BASE_URL: ...
OPENAI_API_KEY: ...
official_cli: ...
python_check[ok]: ...
```

## 通过 Wrapper 运行图片生成

dry-run，不发起真实 API 请求：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  run -- generate \
  --prompt "A minimal product hero image of a ceramic mug" \
  --out output/imagegen/mug.png \
  --dry-run
```

真实生成：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  run -- generate \
  --prompt "A minimal product hero image of a ceramic mug" \
  --out output/imagegen/mug.png
```

`run --` 后面的参数会原样转发给官方：

```text
~/.codex/skills/.system/imagegen/scripts/image_gen.py
```

因此官方 CLI 的 `generate`、`edit`、`generate-batch` 等子命令仍然可用。

禁用本次运行的自动 runtime 安装：

```bash
python "$HOME/.codex/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  run --no-auto-setup -- generate \
  --prompt "Test" \
  --out output/imagegen/test.png \
  --dry-run
```

## Fallback 规则

以下情况回到官方 `$imagegen` 工作流：

```text
OPENAI_BASE_URL 或 OPENAI_API_KEY 缺失
自定义 endpoint/key 出现 API、鉴权、网络、DNS、TLS、超时、限流或服务端错误
```

以下情况不应被视为 provider fallback，而应直接修复参数或本地输入：

```text
缺少 --prompt
模型、尺寸、质量或输出参数非法
输入图片路径不存在
输出文件已存在且未传 --force
透明背景参数不支持
```

如果唯一问题是 Python runtime 不兼容，应先修复隔离 runtime。

## 验证

验证 Skill 结构：

```bash
python "$HOME/.codex/skills/.system/skill-creator/scripts/quick_validate.py" \
  "$PWD/skills/imagegen-custom-env"
```

验证脚本可加载：

```bash
PYTHONDONTWRITEBYTECODE=1 \
python "$PWD/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" --help
```

验证不会把普通继承环境当作自定义来源：

```bash
env -u OPENAI_BASE_URL -u OPENAI_API_KEY \
  PYTHONDONTWRITEBYTECODE=1 \
  python "$PWD/skills/imagegen-custom-env/scripts/imagegen_custom_env.py" \
  --cwd /path/to/project \
  doctor --verbose
```

验证默认 Skill 注入：

```bash
codex debug prompt-input "帮我生成一个网站 hero 图片"
```

输出中应出现 `imagegen-custom-env`，且官方 `.system/imagegen` 不应作为隐式默认 Skill 注入。

## Git 与维护建议

更新流程建议：

1. 在本仓库修改 `skills/imagegen-custom-env/`。
2. 运行验证命令。
3. 使用 `./tools/install.sh` 同步到本机 `$CODEX_HOME/skills/imagegen-custom-env`。
4. 重新运行 `doctor` 和 dry-run。
5. 提交 Git 变更。

不要提交：

```text
.env
__pycache__/
*.pyc
output/
tmp/
```

## License

Apache License 2.0. See [LICENSE](LICENSE).
