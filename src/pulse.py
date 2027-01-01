import english as en
import json, datetime as dt, os, shutil, subprocess, tempfile, threading, sys, secrets
from pathlib import Path
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

root = Path(os.environ.get("CODEX_HOME", Path.home() / ".codex"))


def lines(path):
    try:
        with path.open(errors="replace") as stream:
            yield from stream
    except FileNotFoundError:
        return


quota_lock = threading.Lock()
quota_offsets = {}
last_quota = ("", {})


def latest_quota():
    """Tail new local records without rereading chat histories on each tick."""
    global last_quota
    with quota_lock:
        for folder in ("sessions", "archived_sessions"):
            for path in (root / folder).rglob("*.jsonl"):
                try:
                    stat = path.stat()
                    key = (stat.st_dev, stat.st_ino)
                    offset = quota_offsets.get(key, 0)
                    if stat.st_size == offset:
                        continue
                    with path.open("rb") as stream:
                        if offset < stat.st_size:
                            stream.seek(offset)
                        while line := stream.readline():
                            if b'"rate_limits"' in line:
                                try:
                                    row = json.loads(line)
                                    event = row["payload"]
                                    limits = event.get("rate_limits") or {}
                                    stamp = row["timestamp"]
                                    if (
                                        event.get("type") == "token_count"
                                        and stamp > last_quota[0]
                                        and limits.get("limit_id", "codex") == "codex"
                                        and (
                                            limits.get("primary")
                                            or limits.get("secondary")
                                        )
                                    ):
                                        last_quota = (stamp, limits)
                                except (
                                    KeyError,
                                    ValueError,
                                    TypeError,
                                    AttributeError,
                                ):
                                    if not line.endswith(b"\n"):
                                        break
                            if not line.endswith(b"\n"):
                                break
                            quota_offsets[key] = stream.tell()
                except OSError:
                    continue
        return dict(stamp=last_quota[0], limits=last_quota[1])


def scan(n, english=False):
    today = dt.date.today()
    days = {str(today - dt.timedelta(days=i)): 0 for i in reversed(range(n))}
    titles = {}
    usage = {k: {} for k in days}
    index = root / "session_index.jsonl"
    if index.exists():
        for line in lines(index):
            try:
                entry = json.loads(line)
                titles[entry["id"]] = entry["thread_name"]
            except (KeyError, ValueError, TypeError):
                pass
    rows = []
    stamp = ""
    limits = {}
    skipped = 0
    for folder in ["sessions", "archived_sessions"]:
        for f in (root / folder).rglob("*.jsonl"):
            tid = f.stem[-36:]
            prev = [0] * 3
            turn = 0
            r = None
            for line in lines(f):
                try:
                    d = json.loads(line)
                except ValueError:
                    skipped += 1
                    continue
                if (
                    not isinstance(d, dict)
                    or not isinstance(d.get("payload"), dict)
                    or not isinstance(d.get("timestamp"), str)
                ):
                    skipped += 1
                    continue
                p = d["payload"]
                t = p.get("type")
                s = d["timestamp"]
                if d.get("type") == "session_meta" and p.get("forked_from_id"):
                    skipped += 1
                    break
                if t == "task_started":
                    turn += 1
                    r = None
                if r is None:
                    r = dict(
                        time="",
                        turn=turn,
                        calls=0,
                        chars=0,
                        steps=0,
                        fresh=0,
                        cache=0,
                        out=0,
                        total=0,
                    )
                    rows.append(r)
                if t in ("function_call", "custom_tool_call"):
                    r["calls"] += 1
                if t in ("function_call_output", "custom_tool_call_output"):
                    r["chars"] += len(str(p.get("output", "")))
                if t != "token_count":
                    continue
                q = p.get("rate_limits") or {}
                if (
                    s > stamp
                    and q.get("limit_id", "codex") == "codex"
                    and (q.get("primary") or q.get("secondary"))
                ):
                    stamp = s
                    limits = q
                u = (p.get("info") or {}).get("total_token_usage")
                if not u:
                    continue
                cur = [
                    u.get(k, 0)
                    for k in ("input_tokens", "cached_input_tokens", "output_tokens")
                ]
                a, b, c = [max(0, x - y) for x, y in zip(cur, prev)]
                prev = cur
                try:
                    date = dt.datetime.fromisoformat(
                        s.replace("Z", "+00:00")
                    ).astimezone()
                except ValueError:
                    skipped += 1
                    continue
                day = str(date.date())
                if day not in days or not a + c:
                    continue
                usage[day][tid] = usage[day].get(tid, 0) + a + c
                days[day] += a + c
                r["time"] = date.strftime("%m/%d %H:%M")
                r["steps"] += 1
                r["fresh"] += a - min(a, b)
                r["cache"] += min(a, b)
                r["out"] += c
                r["total"] += a + c
    rows = sorted([r for r in rows if r["total"]], key=lambda r: -r["total"])

    def summary(rs):
        return dict(
            tasks=len(rs),
            **{
                k: sum(r[k] for r in rs)
                for k in ["fresh", "cache", "out", "total", "steps", "calls"]
            },
        )

    groups = {}
    for label, key, v in [
        ("工具调用≥5次", "calls", 5),
        ("工具返回≥1万字符", "chars", 10000),
        ("会话第10轮起", "turn", 10),
        ("模型请求≥6次", "steps", 6),
    ]:
        groups[en.GROUPS[label] if english else label] = [
            summary([r for r in rows if (r[key] >= v) == flag])
            for flag in [True, False]
        ]
    top = {
        day: [
            [titles.get(i) or ("Chat " if english else "聊天 ") + i[-6:], v]
            for i, v in sorted(group.items(), key=lambda pair: -pair[1])[:3]
        ]
        for day, group in usage.items()
    }
    return dict(
        top=top,
        days=days,
        rows=rows,
        groups=groups,
        all=summary(rows),
        stamp=stamp,
        limits=limits,
        skipped=skipped,
    )


lock = threading.Lock()


def advise(data, english=False):
    cli = (
        shutil.which(
            "codex",
            path=os.environ.get("PATH", "") + ":/opt/homebrew/bin:/usr/local/bin",
        )
        or "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex"
    )
    prompt = (
        en.PROMPT
        if english
        else "只用下面统计，不调用工具。用中文纯文本给出三条个性化 Codex 节省建议，450字内。每条引用具体数字，给出可直接复制的提示词或动作。各组依次为符合和其余任务，组间重叠。fresh未缓存输入，cache缓存输入，out输出。关注每任务均值和样本量，区分缓存，相关不等于因果，不预测费用或额度。"
    ) + json.dumps([data["all"], data["groups"]], ensure_ascii=False)
    with tempfile.TemporaryDirectory() as tmp:
        result = subprocess.run(
            [
                cli,
                "exec",
                "--ignore-user-config",
                "--no-read-memories",
                "--ephemeral",
                "--skip-git-repo-check",
                "-s",
                "read-only",
                "-",
            ],
            cwd=tmp,
            input=prompt,
            text=True,
            capture_output=True,
            timeout=120,
        )
        if result.returncode or not result.stdout.strip():
            raise ValueError(result.stderr[-300:])
        return result.stdout.strip()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def route(self):
        if self.headers.get("Host") != host or not self.path.startswith(prefix + "/"):
            return False
        self.path = self.path[len(prefix) :]
        self.english = self.path.startswith("/en/")
        if self.english:
            self.path = self.path[3:]
        return True

    def send(self, x):
        html = isinstance(x, bytes)
        if not html:
            x = json.dumps(x).encode()
        self.send_response(200)
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'self'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'",
        )
        self.send_header(
            "Content-Type",
            ("text/html" if html else "application/json") + "; charset=utf-8",
        )
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(x)

    def do_GET(self):
        if not self.route():
            return self.send_error(403)
        if self.path == "/quota":
            return self.send(latest_quota())
        if self.path == "/pet":
            return self.send(en.page("pet.html", self.english))
        if self.path == "/":
            return self.send(en.page("pulse.html", self.english))
        if self.path in ["/1", "/7", "/30"]:
            return self.send(scan(int(self.path[1:]), self.english))
        self.send_error(404)

    def do_POST(self):
        if (
            self.headers.get("Origin") != "http://" + host
            or not self.route()
            or self.path not in ["/1", "/7", "/30"]
        ):
            return self.send_error(403)
        if not lock.acquire(False):
            return self.send(
                "Analysis in progress." if self.english else "分析正在进行中"
            )
        try:
            self.send(advise(scan(int(self.path[1:]), self.english), self.english))
        except Exception:
            self.send(
                "Analysis failed. Check your Codex CLI login, network and remaining quota."
                if self.english
                else "分析失败，请检查 Codex CLI 登录、网络和额度后重试。"
            )
        finally:
            lock.release()


if __name__ == "__main__":
    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    host = "127.0.0.1:" + str(server.server_port)
    prefix = "/" + secrets.token_urlsafe(24)
    print("http://" + host + prefix + "/", flush=True)
    if "--child" in sys.argv:

        def watch():
            if len(sys.argv) > 2:
                import time

                owner = int(sys.argv[2])
                while True:
                    try:
                        os.kill(owner, 0)
                    except ProcessLookupError:
                        break
                    time.sleep(0.5)
            else:
                sys.stdin.buffer.read()
            server.shutdown()

        threading.Thread(target=watch, daemon=True).start()
    server.serve_forever()
