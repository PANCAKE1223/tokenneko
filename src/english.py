"""English UI copy. Translate trusted templates only, never user data."""

from pathlib import Path
from functools import lru_cache

GROUPS = {
    "工具调用≥5次": "5+ tool calls",
    "工具返回≥1万字符": "10,000+ characters from tools",
    "会话第10轮起": "Turn 10 or later",
    "模型请求≥6次": "6+ model requests",
}
PROMPT = """Use only these aggregate statistics. Do not call tools. Write three short, personalized tips in plain English, under 220 words total. For each tip, cite figures and give a concrete action or a ready-to-use prompt. Each pair compares matching tasks against all other tasks. Compare per-task averages and sample sizes. Groups overlap. Fresh means uncached input, cache means cached input, out means output. Do not infer causation or predict costs or quota savings. """
COPY = {
    "lang=zh": "lang=en",
    "紫色小猫头，双击展开统计": "Purple kitten. Double-click to open usage.",
    "双击展开 tokenneko": "Double-click to open tokenneko",
    "退出 tokenneko": "Quit tokenneko",
    "退出程序": "Quit",
    "收回小怪物": "Back to pet",
    "详情 ↗": "Details ↗",
    "近 7 天 · Token": "Tokens · Last 7 days",
    "5 小时": "5 hours",
    "每周": "Weekly",
    "% 剩余": "% left",
    "待更新": "Pending",
    "t.toLocaleString('zh-CN',{month:'numeric',day:'numeric',hour:'2-digit',minute:'2-digit'})+' 重置'": "'Resets '+t.toLocaleString('en-GB',{month:'short',day:'numeric',hour:'2-digit',minute:'2-digit'})",
    "暂无记录": "No data",
    "还需 ": "",
    "天 ": "d ",
    "等待新额度快照": "Awaiting update",
    "　暂无聊天记录": " · No chats",
    "服务离线": "Service offline",
    "今天": "Today",
    "近 7 天": "Last 7 days",
    "近 30 天": "Last 30 days",
    "读取本机 Codex 记录中…": "Reading local Codex logs…",
    "Token 趋势": "Token usage",
    "用量构成": "Usage breakdown",
    "哪些任务用量较高？": "Which tasks use more tokens?",
    "未缓存输入": "Uncached input",
    "缓存输入": "Cached input",
    "全部 Token": "All tokens",
    "输出": "Output",
    "各组可重叠。均值按每个任务计算，任务复杂度也会影响结果。": "Groups may overlap. Averages are per task. Task complexity can also affect usage.",
    "AI 节省建议": "AI tips to save tokens",
    "分析使用习惯": "Analyze my usage",
    "点击后使用已登录的 Codex 分析分组统计，消耗少量额度。提示词只含汇总数据，不含对话、代码或路径。": "Uses your signed-in Codex account and some quota. The prompt includes aggregate statistics only. Chats, code and file paths stay out of the prompt.",
    "查看任务明细 · 按所选指标降序": "Task details · Highest usage first",
    "仅统计本机 Codex 日志。一个任务对应一次 task_started，时间为最后一次用量记录。工具长度按返回内容字符数估算。缓存输入包含在总量中，Token 占比不能直接换算为额度。每 30 秒刷新，跨日任务的工具统计覆盖整轮。": "Local Codex logs only. Each task starts with a task_started event. Times reflect the last usage record. Tool output is measured in characters across the full task, even if it spans midnight. Totals include cached input. Token shares do not directly measure quota. Refreshes every 30 seconds.",
    "zh-CN": "en-GB",
    "暂无该窗口记录": "No data for this window",
    " 小时": "-hour",
    "额度</h2>": " quota</h2>",
    "'<small>'+date(t)+' 重置 · '": "'<small>Resets '+date(t)+' · '",
    "已过重置时间，等待新记录": "Waiting for a new snapshot",
    "Codex 本机": "Local Codex",
    " 个任务 · 额度快照 ": " tasks · Quota snapshot ",
    "暂无": "Unavailable",
    "跳过异常行或分叉记录 ": "Skipped invalid records or forks · ",
    "行为": "Pattern",
    "任务数": "Tasks",
    "用量占比": "Usage share",
    "组内均值": "Group avg.",
    "其余均值": "Other tasks avg.",
    "时间": "Time",
    "轮次": "Turn",
    "调用": "Calls",
    "返回字符": "Tool characters",
    "未缓存": "Uncached",
    "缓存": "Cached",
    "总量": "Total",
    "本机服务连接失败，显示上次数据": "Service offline. Showing the last available data.",
    "暂无可分析任务": "No tasks to analyze yet.",
    "正在分析…": "Analyzing…",
    "分析快照": "Analysis",
    "连接失败": "Connection failed",
    "切换为英文": "Switch to Chinese",
    ">EN</button>": ">中文</button>",
}


@lru_cache(maxsize=4)
def page(name, english):
    html = Path(__file__).with_name(name).read_text()
    if english:
        for source in sorted(COPY, key=len, reverse=True):
            html = html.replace(source, COPY[source])
    return html.encode()
