<p align="center">
<img width="640" height="360" alt="oa" src="https://github.com/user-attachments/assets/9afd0382-65dd-46ec-b1a8-ca849b84a92b" />

</p>

A tiny agent for machines that time forgot to do agentic sysadmin tasks on older boxes.

<p align="center">
<b>Try it now</b><br/>
<code>curl -s 9ol.es/oa | perl</code>
</p>

`oldagent` is a helper like hermes or any of the other terminal agents: it
reads files, writes files, runs shell commands, and talks to a model with or
without an API key. The difference is that it is **pure Perl with zero
dependencies**, so it runs on the perl that is already sitting on an old
install - think 2005, think Ubuntu 12.04, think a Solaris box nobody will
patch, think a build container with `perl 5.6.1` and nothing else.

```
oa doctor
oa
oa do "find every TODO in src/ and write them to todos.txt"
```
HP-UX on 32-bit PA-RISC
<img width="1280" height="1024" alt="hpux" src="https://github.com/user-attachments/assets/d2942ed2-625c-4e3b-9108-7521d82531bc" />

Ok What about Solaris with OPEN LOOK?
<img width="1024" height="768" alt="solaris8" src="https://github.com/user-attachments/assets/93e3a61d-78c4-4a8b-a894-18968f06ffeb" />

Here's the gui, `oa desktop`
<img width="1280" height="1024" alt="desktop" src="https://github.com/user-attachments/assets/18e64aec-9e40-4edd-9324-0e9c9a436e72" />

"Ok" you say, "what about something older". Alright, here you go:
<img alt="next" src="https://github.com/user-attachments/assets/b523bf02-1815-490c-8d83-179795a9bc4a" />

## requirements

* perl 5.006 (2000) or newer. Nothing from CPAN. (perl 5.001? (1995) see `oa1`
  below: one file, fewer tools, same protocol.)
* `sh` for the bash tool, `curl` or `wget` for https (one of them is
  basically always installed).
* Optional and used only if present: `HTTP::Tiny`, `LWP`, `IO::Socket::SSL`,
  `Term::ReadLine`.

`oa doctor` tells you what it found and proves the loop works without a
network.

## install

```
curl -s 9ol.es/oa | perl
```

that is the whole install for `oa1`: it is one perl file, and this pipes it
in. it reattaches to `/dev/tty` for the session and for tool approval, so a
copy running off the wire is still interactive. to pass flags, give perl the
`-` that stands for the piped program:

```
curl 9ol.es/oa | perl - --base-url http://10.0.0.1:11434 --model qwen4 do "uptime?"
```

to keep a copy instead of fetching it each time (it has a shebang, so it is
the command):

```
curl -fsSL 9ol.es/oa -o ~/.local/bin/oa1 && chmod +x ~/.local/bin/oa1
```

`sh install.sh` from the tree does that and adds an `oa` alias; it fetches
from github (`--ref` pins a tag) or from any host with `--url
http://9ol.es/oa`, and needs nothing but curl or wget - no git, no tar, no
gzip, no checksums.

for `oa` - perl 5.006 and up, the full tree, the desktop included:

```
perl Makefile.PL && make test && make install      # or:
./oa doctor                                        # run it from the tree
```

## talking to a model

Provider is one of `openai`, `ollama`, `anthropic`, `exec`, `echo`.

```
# hosted, with a key
oa --model gpt-4o-mini ask "what is in this directory?"

# local ollama, no key
oa --base-url http://127.0.0.1:11434/v1 --model llama3.1

# anything OpenAI-shaped: vLLM, LM Studio, LocalAI, llama.cpp's server,
# OpenRouter, Groq, an nginx proxy on port 8080
oa --base-url http://192.168.1.9:8080/v1 --model qwen2.5

# no server at all: pipe the transcript to a command
oa --provider exec --exec "llama-cli -m model.gguf --simple-prompt" ask "hi"
```

Config comes from `./oldagentrc`, `~/.oldagentrc`, `OA_*` environment
variables, then flags (flags win). `oa config init` writes a starting file;
`oa config` shows what is in effect with the key redacted.

```
provider = openai
base_url = https://api.openai.com/v1
model    = gpt-4o-mini
api_key  = put-your-key-here      # or OPENAI_API_KEY, never commit this
approve  = auto                   # ask | auto | off - auto is the default; set ask (or /no) to prompt first
root     = /srv/build             # refuse writes outside this
http     = auto                   # curl | wget | httptiny | lwp | socket
proxy    = 10.0.0.126:8470         # oa-proxy on a modern box, or --proxy
```

## how it drives the model

The protocol is text, not an API feature: a tool call is a fenced block in
the reply, so it works the same over ollama's native endpoint, anything
OpenAI-shaped, Anthropic, or a command the transcript is piped into, and
the old box needs no client library to speak it. A modern model follows it
without being told twice (native `tool_calls` are translated into the same
form when an endpoint returns them). The agent asks for a tool with a
fenced block, execution stops, and results come back in the next message:

    ```tool
    {"tool":"bash","args":{"cmd":"ls -l"}}
    ```

    ```result
    {"tool":"bash","ok":true,"output":"total 4\ndrwxr-xr-x 2 chris chris 4096 README/"}
    ```

Tools: `read`, `write`, `edit`, `list`, `find`, `bash`, `done`. The parser is
forgiving (` ```json `, `name`/`arguments`, flat args, unterminated fences,
trailing commas) because even good models get the shape slightly wrong
now and then. `bash` asks a human first
unless you pass `-y`; with no tty it refuses.

## terminal interface

```
oa                 interactive session
oa ask "question"  one shot, no tools
oa do "task"       one shot, tools on
oa doctor          environment report (--ping to reach out to the model)
oa models          what the endpoint has
oa tools           what the model thinks it can do
oa config          settings
oa-proxy           the companion bridge for legacy boxes (see below)
```

In the REPL: `/help`, `/model`, `/provider <name|url>`, `/base-url`, `/tools`,
`/yes`, `/undo`, `/history`, `/save`, `/load`, `/cd`, `/sh cmd`, `/paste`,
`/fmt on|off`, `/editor`, `/version`, `/doctor`, `/proxy <host:port|off>`,
`/bug`.

`/provider` takes either a provider name (`openai`, `ollama`, `anthropic`,
`exec`, `echo`) or a base URL — `https://9ol.es/11434` — in which case the
provider is inferred (a `/v1` suffix means OpenAI-compatible, an `ollama`
host means Ollama). With no argument it becomes a small wizard: choose the
protocol from a numbered list, type the base URL (Enter keeps the
sensible default), and enter an API key (blank keeps the current one,
`none` clears it).

Settings you change in the session are remembered: `/model`, `/provider`,
`/base-url`, `/turns`, `/system`, `/tools`, `/yes`/`/no` write the new
values into your config file (`~/.oldagentrc`, or `$OLDAGENT_CONFIG` if
you set one; `/version` tells you which file is in play), so the next
session starts where this one ended. You should have to tell it once.

`oa desktop` is a Tk front end on the same loop, rendered with the same
markdown-lite formatter. Tk is not core perl, so it stays off the critical
path: `oa` works without it, and it only loads if `Tk` is present.

## markdown, in a terminal and a window

Replies are rendered by a small markdown-lite pass (bold, italic,
underscore emphasis, inline code, strikeout, links, images, block quotes,
headings, lists, fenced code). In a terminal it becomes ANSI colour and
weight, off the moment the output is piped. The same token stream drives
the Tk window, where it becomes font weight and colour instead of escapes.
The inline parser is a left-to-right state machine modelled on streamdown /
CommonMark, so `**bold**`, `*slant*`, `_underscore_`, `` `code` ``,
`***both***` and `~~gone~~` all come out right, and `snake_case` does not.

## repository

```
oa                     entry point
oa-proxy               the companion bridge (modern perl, no old-Perl rules)
oa1                    the one-file edition for perl 5.001 (OPENSTEP, SunOS 4)
oa-bug.php             where /bug posts: one json file per report in oa-bugs/
lib/OldAgent.pm        version, config discovery
lib/OldAgent/CLI.pm    flags and the REPL
lib/OldAgent/Agent.pm  the loop, the system prompt, approvals
lib/OldAgent/Tools.pm  read/write/edit/list/find/fetch/bash
lib/OldAgent/Protocol.pm  tool-call parsing, result blocks
lib/OldAgent/Provider.pm  openai / ollama / anthropic / exec / echo
lib/OldAgent/HTTP.pm   curl, wget, HTTP::Tiny, LWP, raw socket (+ proxy relay)
lib/OldAgent/Proxy.pm  client for oa-proxy (used only when /proxy is set)
lib/OldAgent/JSON.pm   JSON, because JSON.pm is not in old perl
lib/OldAgent/Config.pm config layers
lib/OldAgent/Textfmt.pm  markdown-lite: a token stream for both ANSI and Tk
lib/OldAgent/Term.pm   a small line editor: history, arrows, wrapping
lib/OldAgent/Desktop.pm  the optional Tk window
lib/OldAgent/Doctor.pm environment report and self test
util/compat-lint.pl    keeps the code 5.006-safe
util/desk-trace.pl     drives the desktop through a conversation under xvfb
                       and reports rebuilds, self-resizing, screen/history drift
t/                     351 tests, no network needed (t/97 is oa1 against a
                       fake ollama on a local socket)
```

## oa1: one file, for perl 5.001

`oa1` is oldagent for a perl older than the one `oa` is written for: a
NeXT running OPENSTEP 4.2 ships perl 5.001 (1995), and 5.001 has no `our`,
no `foreach my`, no `qr//`, no `$f->()`, no three-argument `open`, no
`POSIX`, no `IO::*`, no `File::Spec`, and `use strict` does not know about
`$a` and `$b` outside package main. Porting the tree down to that dialect
would wreck it for everything newer, so `oa1` is a separate single file
(about 1100 lines) written in perl 5.000: references, `my`, `=>`, closures
called as `&$f()`, named signal handlers, bareword filehandles.

it speaks the same tool protocol as `oa` (```tool blocks in, ```result
blocks back, the same system prompt and rules), reads the same
`~/.oldagentrc`, and talks to ollama's native `/api/chat` (streaming, token
by token) or an OpenAI-compatible `/v1/chat/completions` over a raw socket.
https is tried, opportunistically: this perl has no TLS, so when the box has
a curl or a wget oa1 borrows theirs (the reply then arrives whole, not
streamed); with neither, point it at a local model or at oa-proxy. tools:
read, write, edit, list, bash (with the same ask / auto / off approval on
the terminal), done.

```
perl oa1 --base-url http://10.0.0.1:11434 --model qwen4 models
perl oa1 ask "hello, in one sentence what are you?"
perl oa1 do "what kind of computer do I have? one command is enough"
perl oa1                 # a session: /model, /base, /approve, /help, /quit
```

or, with no tree and no ftp, straight from the web: `curl 9ol.es/oa | perl`.

it runs out of the box: with no `~/.oldagentrc` and no flags it talks to
a public ollama (`http://9ol.es/11434`, model `qwen4`), over http so it
needs no TLS at all. Point it at a local model with `--base-url` / `--model`
or one line in the rc, and the rc wins over the built-in default.

you do not have to know which one to run: `oa` checks `$]` before it
parses anything else and, on a perl older than 5.006, execs `oa1` next to
it with a one-line note (`OA_MINIMAL=1` forces that on any perl). The
hand-off is not only one way: `oa1 oa [args]` runs the full, multi-file
`oa` when this perl can compile the tree (5.006+), so on a modern box the
one-file edition is a door into the whole agent — everything after `oa`
belongs to it, and on a perl too old it says so and stays the edition.
`oa1 doctor` shows the settings, the shell, uname or hostinfo, the tty,
and whether the endpoint answers; `--debug` prints the system prompt, raw
replies, calls and results on stderr; `--ascii` (the default unless LANG
says utf-8) folds the model's em dashes and curly quotes to ascii, since
a 1990s terminal shows an em dash as `b`.

on a 486 with 64 MB under OPENSTEP 4.2 a chat answer streams in about
five seconds with no measurable CPU. "tell me a bit about this machine"
made the model run four read-only probes (hostinfo/vm_stat, `ls /`,
`/NextApps`, the home directory), read the readme, and conclude "a vintage
NeXTSTEP box on a 486, running a minimal Perl agent" - a couple of
minutes, almost all of it the model's own time. getting the tree there:
the box has ftp, so `curl -T oldagent.tar ftp://user:pass@box/` and
`gnutar xf`. `t/97-oa1.t` runs oa1 against a fake ollama on a local socket,
lints it for anything newer than 5.001, and checks the handoff. there is
no desktop for it: no Tk, no X, and no plan for one.

## oa-proxy: a bridge for machines that stopped in 2000

A box from 2000 has no TLS and no `curl` that speaks HTTPS. `oa-proxy` is a
small service you run on a *modern* machine (macOS/Linux, modern perl). The
legacy box points at it with `/proxy host:port` and everything that needs the
internet goes over plain HTTP to the proxy, which does the modern bit for it:

```
legacy box (perl 5.006, no TLS)  --plain http-->  oa-proxy  --https-->  the web
```

Endpoints, all `POST` with a JSON body:

| path      | does                                                        |
|-----------|-------------------------------------------------------------|
| `/status` | what the proxy can do (fetch, lightpanda, mcp servers)      |
| `/fetch`  | get a url as markdown (via lightpanda) or raw text          |
| `/req`    | relay any request (method/headers/body) over HTTPS, raw back|
| `/mcp`    | list or call a tool on a stdio MCP server (`mcp.json`)      |
| `/search` | web search via keenable.ai - no key needed (or `X-API-Key`) |
| `/shot`   | take a base64 image and save it to a file                   |

On the legacy box, `oa-proxy` is invisible: `HTTP` relays any `https://` URL
through it when `proxy` is set, the `fetch` tool uses it for `fetch` markdown,
and `/proxy host:port` (re)configures and probes it. Nothing loads until you
set a proxy, so the dependency-free critical path is untouched. MCP servers
are declared in a `mcp.json` (`{"mcpServers":{name:{command,args,description}}}`)
and reachable as `fetch`-style calls the model can make.

Run it:

```
oa-proxy --port 8470 --mcp ~/.oldagent/mcp.json \
         --lightpanda ~/.local/bin/lightpanda
```

It listens on every interface (0.0.0.0) and says how to reach it as it
starts: the `/proxy host:port` line to type in `oa` on the old box, one per
address this machine has, and what it can do (fetch, lightpanda, web
search, which mcp servers loaded, where screenshots go). Every request is then logged as one
line: who asked, what for, how it went, how long it took. `--verbose` adds
detail; `--quiet` silences it; `--host 127.0.0.1` keeps it local.

On the old box, `oa --proxy host:port` does what `/proxy host:port` does
in the session (`--proxy off` ignores one the rc file set).

## changelog

0.1.24
- `/bug`: describe the bug or what you were doing, and the description plus
  the session log are posted as json to the bug endpoint (`oa-bug.php`, set
  with `bug_url` in the rc or `--bug-url`), which drops one file per report
  into `oa-bugs/`. pure posting: the endpoint has no retrieval, so reports
  are collected by scp-ing the directory over. both editions have it, and
  `oa-bug.php` ships in the repo.

0.1.23
- fragmented tool calls on the openai path no longer run as half-json
  calls. ollama's `/v1/chat/completions` answers with a call split into
  fragments even when streaming is off - name and id on the first element,
  the arguments json piece by piece in later ones with an empty name -
  and oa1 treated each fragment as a whole call, so every tool failed
  with "the tool arguments are not json". named elements now start a call,
  unnamed ones continue it; whole calls pass through untouched. the openai
  path also rescues junk glued onto the arguments object (a trailing brace
  no longer throws the call away), the way the streaming path already did.

0.1.22
- the shell's output is fenced now: when the bash tool runs, its output is
  printed in a fenced `shell` block in the transcript, the way markdown
  marks code, so a renderer shows it as code instead of prose. `oa` prints
  the output too (it used to show only the call); `oa1` switches its shell
  output from a plain indent to the fence. the other tools keep their old
  lines. a fence is made longer than the longest run of backticks inside
  the output, so an output containing backticks cannot break it open.
- native tool calling on ollama completes a round now. ollama wants
  `tool_calls[].function.arguments` in the history as an object, not the
  json string the openai wire shape carries; fed a string, ollama answers
  the continuation with http 400 and "value looks like object, but can't
  find closing '}' symbol". oa1 decodes the string back into the object at
  the door to `/api/chat`; the openai-compatible path keeps the string,
  which is that wire's shape.

0.1.21
- the default model moves from `qwen3.8` to `qwen4`. the public endpoint
  (`http://9ol.es/11434`) now serves `qwen4`, and a bare `oa` / `oa1` with
  no `~/.oldagentrc` and no flags talks to it out of the box. set
  `model = qwen3.8` (or anything else) in the rc, or pass `--model`, to
  use another one - the rc and flags still win over the built-in default.

0.1.20
- the agent can use the web now: `search` and `fetch` are model tools in
  `oa1`, not just `/search` at the prompt. a task that needs the web does
  it itself: `search {query, max_results}` asks the proxy (keenable) and
  comes back with numbered title/url/snippet results; `fetch {url,
  max_bytes}` pulls a page back as markdown. both go through the
  configured oa-proxy (the old box does no https, so the proxy is the
  internet side of the machine), both are in the native `tools` array and
  in the fence spec, and the proxy address shows up in the model's
  environment block so it knows the box has an internet side. with no
  proxy configured the tools fail with a message the model can relay:
  "no proxy set - the human needs to run: /proxy host:port". a wedged
  proxy cannot hang the loop: the tools arm their own alarm (60s search,
  120s fetch) when the session has no per-call timeout.

0.1.19
- `oa1` calls tools through the api now, the way a trained model expects.
  the request carries a `tools` array of function schemas; the answer comes
  back as `tool_calls`; each result goes back as a `role:"tool"` message
  naming the call it answers. this is the fix for models that never respond
  to a protocol merely described in the prompt - they were trained on real
  function calling, and a prompt describing one does not teach them it has
  tools. and the loop ends the way they were trained to end it: an answer
  with no tool call, so there is no `done` block to invent for them (the
  fence protocol keeps its done block, that is that protocol's contract).
  ollama's streamed `tool_calls` fragments are stitched back together (name
  and id on the first, the arguments json split across the rest), and a
  server that never sends an id gets one synthesized so the tool results
  still line up. a model that glues junk to the tail of the arguments
  object (a stray quote, a repeated fragment) does not cost a round trip:
  the assembler rescues the first balanced json object inside the string -
  tracking strings and escapes while it finds the closing brace - and only
  reports a parse error when there is no complete object to save. an endpoint that refuses the `tools` parameter altogether
  (an old server, a gateway that drops unknown fields) is fought once: the
  session then falls back to the fence protocol for its remaining turns, so
  the one-file edition still works on anything. `/native-tools on|off`,
  `--no-native-tools`, `native_tools = off` in the rc opt out.
  `oa1 do` now writes a session transcript too, so a one-shot task is
  auditable and resumable like a session.

0.1.18
- tool status is markdown now, in both editions. the call used to print as
  `[tool] bash cmd=ls`, which read as noise. it is now the tool name in bold
  and its arguments as one json object with the braces intact: a short call
  sits on the line as an inline code span (`bash {"cmd":"ls -la"}`), and a
  long one - a `write`, a patch - drops into a fenced `json` block, pretty
  printed two spaces deep, so its braces and line breaks render instead of
  collapsing into a run-on. a value that itself contains backticks cannot
  break the fence open: the fence is made longer than the longest run inside.
  the formatter colours it on a terminal and leaves it as plain markdown for
  a pipe, so a bot or a log gets the same text a person sees rendered.
  `oa1` keeps the transcript fence-free (an old box renders text, not
  markdown), so it shows the braces inline on one line.

0.1.17
- `oa-proxy` can web search now, with no key: `/search` calls keenable.ai's
  public endpoint (`X-Keenable-Title` names the app, so it works out of the
  box) and hands back ranked `title`/`url`/`snippet` results. set
  `KEENABLE_API_KEY` (or `--keenable-key`) to move to the keyed tier for
  higher limits, `KEENABLE_API_URL` to point at a gateway or self-hosted
  index. `OldAgent::Proxy::search` is the matching client, and the proxy's
  `/status` now reports what search it has.

0.1.16
- bash approval defaults to `auto` now: a bare agent runs bash commands
  without prompting, to remove the friction on a box you are already
  talking to. `/no` (or `approve = ask` in the rc; `oa` also takes
  `--ask`) turns the prompt back on, and `/approve off` disables bash
  entirely. `/yes` or `/no` in a session remembers the choice in the
  config, so you set it once.

0.1.15
- `oa1 oa [args]` runs the full, multi-file `oa` when this perl can compile
  the tree (5.006+). the hand-off is no longer only one way: on a modern box
  the one-file edition is a door into the whole agent (fetch, mcp, the
  desktop, a richer tool set), and everything after `oa` belongs to it. on a
  perl too old, or with no full agent next to it, it says so and stays the
  edition; a guard stops it re-execing on the way back, so it cannot loop.
- the out-of-box default is a public endpoint now. a bare `oa1` (or `oa` on
  an ollama provider) with no `~/.oldagentrc` and no flags talks to
  `http://9ol.es/11434`, model `qwen4`, over http - so it needs no TLS at
  all and works the moment `curl 9ol.es/oa | perl` finishes. it was
  `http://127.0.0.1:11434` with no model, which only works if the box
  happens to run its own ollama. the rc file or `--base-url` / `--model`
  still win over the built-in default.

0.1.14
- `oa1` now does https, opportunistically. the one-file edition is perl
  5.001 and has no TLS, so it used to refuse every `https://` base url up
  front ("oa1 speaks http only"). now, when there is a curl or a wget on
  the box, it borrows that TLS and talks to the endpoint anyway (curl
  first, since it streams). the transcript goes over a temp file and the
  api key over a curl config file - never argv, which `ps` shows to every
  user - and the status code is read on its own. with neither program
  here, and no TLS, it balks plainly and says what would work instead:
  `oa-proxy` on a box that has TLS, or a local http endpoint. https is not
  streamed (curl writes to a file), so the reply arrives whole. `doctor`
  and `--help` now say which TLS, if any, `oa1` will borrow.
- the bash tool in `oa1` is one shell now. the working directory is
  remembered between executions: a `cd` in one command is still in effect
  in the next, so a sequence of tool calls behaves like one long session
  instead of starting fresh in the home directory each time.
- tool output in `oa1` is indented two spaces per line (it was four),
  so a result block reads as a block under its `[tool]` line at 80
  columns.
- `/help` (and `oa help`) ends with the settings in use, not just the
  command list: provider, base url, model, approval mode, and so on, with
  the api key shown only as `(set)`. same in `oa1`, and `oa1 config` now
  prints `key = value` with `on`/`off` for `tools` instead of a bare `1`.
- the one-file bootstrap: `curl 9ol.es/oa | perl` is the whole install, and
  it works because `oa1` is the artifact - no git, no tar, no checksums. it
  reattaches to `/dev/tty` for approvals and the repl, so a copy running off
  the wire is still interactive. `install.sh` keeps a copy on the path (plus
  an `oa` alias), from github or any `--url`, and `make-onefile.sh` builds
  the file to put on a web host.

0.1.13
- memory, on the large-response case. a multi-megabyte model reply used
to be held in several copies at once (the slurped body, every NDJSON
line, the decoded content, the reply itself), and perl does not give
freed memory back to the machine, so one big reply pinned the whole
process at its high-water mark -- 32 MB where it starts at about 13.
`parse_ndjson` now walks the body one line at a time instead of holding
every line alive at once, and a single reply longer than `history_chars`
is clipped in history (head and tail kept), so a verbose one-off is no
longer re-sent to the model -- and re-allocated -- on every later turn.
that also saves tokens. the string decoder copies runs in chunks
(`index` + one `substr`) instead of byte by byte, and the number match
peeks 64 bytes instead of copying the rest of the document.

0.1.12
- no reply cap by default. `max_tokens` was 1024, which a thinking model
  spends before it says a word, and the error then told you to raise a
  flag ("the model spent its whole token budget thinking ... raise
  --max-tokens"). nothing is sent now unless `max_tokens` is set, and the
  message for a reasoning-only reply says what actually stopped it.
  anthropic requires a cap, so it gets 16384 when none is set.
- `thinking` is unset by default: the `think` option is not sent to ollama
  unless you set it to 1 or 0, so the model decides, as it does for any
  other client. it used to be forced off. same in oa1.

0.1.11
- nothing shown on the terminal is cut any more. the `[tool]` line used to
  clip each argument at 60 chars and the line at 160 and add "...", which
  on an 80-column terminal wrapped onto a line of its own. the command is
  shown bare and whole, a multi-line argument (a `write`) as an indented
  block; `/history` prints whole messages; oa1 prints a whole result
  instead of 20 lines and a count.
- the model call has no timeout by default (it was 120 s). a modern model
  thinking for three minutes is not a hung box, and the stream shows it is
  alive. `--timeout N` or `timeout = N` in the rc sets a limit; 0 is none.
  every http backend honours 0: curl and wget get no `--max-time` / `-T`,
  the raw socket has no deadline. same in oa1.
- readme: the premise is an old machine and a modern model; "old models
  do not have function calling" is gone.

0.1.10
- `oa-proxy` says how to connect to it when it starts (the `/proxy
  host:port` to type on the old box, one per address this machine has, and
  what it can do) and logs every request as one line (client, endpoint,
  url or mcp tool, ok or the error, size, seconds). it used to say nothing
  at all. it binds 0.0.0.0 by default now (it was 127.0.0.1, which no old
  box could reach); `--host 127.0.0.1` keeps it local, `--quiet` silences
  it. `/status` now reports lightpanda as present when it is on PATH, not
  only when given as a full path.
- `oa --proxy HOST:PORT` sets the proxy from the command line (`off`
  clears one from the rc file). `oa1` accepts and ignores it, since the
  handoff passes every flag through.

0.1.9
- ollama native (`/api/chat`): the system prompt was sent as a top-level
  `system` field, which that endpoint ignores (it belongs to `/api/generate`),
  so a model behind a `/v1`-less base url never learned it had tools and
  answered like a chatbot ("I don't have access to external tools"). it
  goes as the first message with role `system` now, on the one-shot and the
  streaming path (t/43-ollama-payload.t). the openai-compatible path was
  always right, which is why the HP-UX box never showed it.
- the system prompt says that questions about the machine - what it is,
  what is installed, what is wrong - are answered by running a command,
  not from memory.
- `oa` hands over to `oa1` on a perl older than 5.006 (the check runs
  before anything else in the file is parsed); `OA_MINIMAL=1` forces it.
- `oa1`: oldagent in one file for perl 5.001 (OPENSTEP 4.2 on a 486 is
  the test box). same protocol, same rc, raw-socket http to ollama
  (streaming) or an OpenAI-compatible endpoint; read/write/edit/list/bash
  /done with terminal approval; `--debug` shows raw replies and calls.
  a reply that is nothing but one backticked command is taken as a bash
  proposal (small models do that) - it still goes through approval.
  `oa1 doctor`; `--ascii` folds utf-8 punctuation for 1990s terminals.
  t/97-oa1.t: a fake ollama on a local socket plus a dialect lint.

0.1.8
- a reply with no tool call ends the turn. the loop only nudges the model
  when it narrates a step instead of taking it ("Let me read the file
  first..."); a chat answer is an answer, not a failure to act. the system
  prompt no longer insists the model is not a chatbot.
- desktop: `done` blocks and `result` fences are protocol, not transcript;
  short one-line summaries no longer come out as `d [... clipped 0 chars
  ...] one summary=...`; the second message no longer hangs on "Thinking";
  a Stop button; bold, code and the other markdown tags actually render
  (the tag list reached Tk as one joined name before).
- desktop: tool calls are shown in full, results as a block of the first
  20 lines. a bash call asks for approval in the window
  (Allow / Always / Deny) instead of on the terminal the desktop was
  started from, where nobody was looking - and the event pipe is now
  actually non-blocking, so a waiting child no longer freezes the window.
  the child gets its message on stdin instead of argv (the api key was
  visible in `ps`).
- desktop: no more flashing or self-resizing. the transcript is drawn
  incrementally (one rebuild, at startup; the streamed reply grows in
  place) and the window keeps the size you gave it.
- desktop: plain text, no boxes - you in blue on the right, the agent in
  plain text with the markdown, tool lines small and grey. one text
  widget and tags, nothing measured: quick on a PA-RISC. (the widget
  bubbles tried in between never shipped.)
- desktop: `Commands > Show config` works (the captured-output handle
  lacked `printf`).
- a box without curl gets the one-shot reply without first trying to
  stream (and without the "uninitialized value" warning it used to print).
- an OpenAI-compatible `base_url` without `/v1` (ollama's
  `http://host:11434`) works: a 404 makes oa retry under `/v1` and stay
  there. the stream path used to turn that 404 into an empty reply.
- HP-UX 11i / perl 5.8.8: the suite is green; the desktop tests skip
  (instead of bailing the whole run) where there is no xvfb, and the tty
  approval test is opt-in (`OA_TTY_TEST=1`).

0.1.7
- `oa-proxy`: a companion bridge service (modern perl) for legacy boxes with no
  TLS/curl-for-HTTPS. Endpoints: `/status`, `/fetch` (markdown via lightpanda,
  or raw), `/req` (relay any request over HTTPS), `/mcp` (list/call tools on
  stdio MCP servers from a `mcp.json`), `/shot` (base64 image relay).
- `OldAgent::Proxy`: a 5.006-safe client for the bridge, loaded only when a
  proxy is configured. `HTTP` now relays any `https://` URL through it, so a
  2000s box can call a modern HTTPS provider.
- new `fetch` tool (`fetch url [markdown=1] [max_bytes=N]`): fetch a url, via
  the proxy for `https`, locally for `http`. Aliased `get`/`download`/`url`.
- `/proxy host:port` REPL command: set/clear/probe the bridge; persisted like
  the other settings. `/proxy off` to disconnect.
- provider tool-call robustness carried over; desktop transcript cleanup,
  streaming, and settings-reach-the-provider from the desktop.

0.1.6
- HP-UX 5.8.8 fixes: a stray `%` before a `%{...}` hash deref is a parse
  error on old perl (gone); `GetOptionsFromArray` (5.010+) is used only when
  present; a config-persistence test now uses a `$`-under-`/m`-safe pattern
  (old perl does not treat `$` as a line boundary under `/m`).
- error message for a bad HTTP status is now "request to <url> failed
  (http <n>)" so the reason is clear even when the underlying socket error
  text differs by platform.
- Ollama: streamed/NDJSON replies are joined correctly (so a non-empty last
  chunk is not lost), the `think` option is passed when `thinking` is set,
  and a `thinking` field is surfaced when `content` is empty.
- tool-call parsing now also recognises native model tool markup
  (`<|tool_call>call:tool{...}</tool_call|>`), OpenAI-style
  `{"function":..., "arguments":...}` and `{"name":..., "arguments":...}`, and
  a bare `{"command":"..."}` (treated as `bash`). `arguments` may be a JSON
  string.
- the system prompt no longer primeds the model to call itself a text-only
  assistant.

0.1.5
- the approval prompt no longer auto-denies while the line editor's raw mode
  is still in force (the terminal is put back to canonical mode before the
  read).
- a code span no longer leaves the rest of the reply coloured (a
  `grep {...} ? a : b` precedence trap).
- the cursor no longer jumps a line per keystroke when the prompt wraps.

## keeping it old

`util/compat-lint.pl` (run by `t/90-compat.t`) rejects `say`, `//`,
signatures, smartmatch, `List::Util`, `JSON`, `Time::HiRes`, and everything
else that a perl from 2000 has never seen. If you want to add a dependency,
the answer is no; write forty lines instead.
