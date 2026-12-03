#!/usr/bin/env python3
"""A stand-in for Anthropic's Messages API on this Mac's loopback (plan task C7; build 63's streams).

test-native.sh points a Debug build's page at it (the launch argument -fpApiBase http://127.0.0.1:<port>, which the
shell hands the page as window.__FP_SHELL.dev.api; the page takes only a loopback origin) and drives a real coach turn
from the native composer with no API key and no network: the page builds its prompt and tools, sends, runs the tool the
reply asks for, sends the result back and draws the final reply, exactly as it does against the real API.

It answers POST /v1/messages the way the API does: a message ({id, type, role, model, content, stop_reason,
stop_sequence, usage}) or an error ({type: "error", error: {type, message}}) with the API's status codes (401 without
x-api-key, 400 without anthropic-version or with a malformed body, 404 for any other path). A chat turn (a request with
tools) follows the script: a new question from the owner gets the matching turn's opening words and its tool_use
(stop_reason tool_use) when the turn names a tool, else its closing words; the page's tool_result for a tool_use this
stand-in issued gets the closing words (end_turn); an unknown tool_use_id is a 400, as the API says. A question no turn
matches gets the script's default reply. A one-shot call with no tools (Today's coach card, a debrief, Settings' key
check, the AI fills) gets the JSON text those callers parse. Every request is recorded (the key itself never: only
whether one came; of the other headers only their names).

Streams (build 63). A request whose body has "stream": true (build 63's native transport splices it in; the page never
sends one) is answered as the real API answers it (R1's recordings, 2026-11-24: their event order, fields and key
order; nothing of them is copied here): status 200, content-type "text/event-stream; charset=utf-8", chunked framing,
connection close; message_start (the message with content [], container, stop_reason, stop_sequence, stop_details null,
the usage keys the API sends then: input, cache creation and read, cache_creation's two counts, output_tokens 2,
service_tier, inference_geo, speed; diagnostics null), a ping after the first block's start, then each block:
content_block_start, its deltas, content_block_stop; message_delta (stop_reason, stop_sequence, stop_details, container,
and the cumulative usage: the counts again, output_tokens_details, iterations); message_stop. Each event's JSON is
padded with spaces before its last brace as the API pads it (a ping's is the API's own `{"type": "ping"}`). Text comes in
small text_delta pieces; a tool's input comes as input_json_delta pieces, an empty one first, then the pieces of one
whole top-level member at a time (the first with the `{`, the last with the `}`), as the API buffers each parameter; on a
Sonnet model a round that calls a tool starts with a thinking block as the API sends it under the default display (an
empty thinking_delta, then a signature_delta). Each event's bytes go out in one to three chunks whose boundaries fall
anywhere (inside a line, inside a UTF-8 character). The stream answers the same words, tool calls and usage counts as the
request without the stream key would get, so a turn streamed and the same turn not streamed leave the page the same
messages. A request without "stream": true (no key, or false) is answered byte for byte as before streams existed
(--self-test proves it against the file as it was).

Knobs, per turn of the script (a question's round, unless said):
  "stream": {...} or [{...}, ...]   the stream's shape; a list gives the turn's first streamed answer the first entry, its
                                    second the second, the last repeating. Keys:
      "pace": s          seconds between events (0.02); a member of a tool's input goes out as one burst
      "chunk": n|[lo,hi] characters per text_delta ([1, 20])
      "firstByte": s     seconds between the headers and message_start (0)
      "thinking": bool   a thinking block on a Sonnet model: every round (true), none (false); default: a round with a tool
      "silence": {"after": n, "seconds": s, "ping": p}   after the n-th event (message_start is 1, pings counted), s
                         seconds with a ping every p seconds (10), then on
      "cut": n           the connection closed half way through the n-th event (no final chunk: an incomplete stream)
      "error": {"after": n, "type": "overloaded_error", "message": "Overloaded"}   an error event after the n-th event,
                         then the stream ends (the API's mid-stream error: the transport hands it on as a 529)
      "hang": n          after the n-th event (0: right after the headers) nothing more, no pings, until the client closes
      "holdEnd": s       s seconds between the last block's stop and message_delta (a ping every "holdPing" seconds, 10):
                         every word is out and the reply has not ended (the record's heldAt says when the hold ended)
      "contentType": str|null   another content type for the 200 (null: none)
      "splits": bool     each event cut into pieces at random places (true); "splitGap": s between them (0.002)
      "oneChunk": bool   every event up to the last block's content_block_stop in one HTTP chunk (every text delta at one
                         instant: firstTextAt equals lastTextAt), the rest (message_delta, message_stop) in a second chunk
                         after "holdEnd" when one is set, else in the same first chunk; pace, silence, splits and splitGap
                         are ignored under it, and cut, error and hang are not combined with it
  "resultStream": {...}  the tool_result round's stream (default: the question's pace, chunk, firstByte, thinking only)
  "before": [{"status": 429, "retryAfter": 1}, ...]   the turn's first requests (streamed or not) answered with that
                         error status and its JSON error, retry-after when given, before any stream
  "hang": true|n         no response at all (no status line) to the turn's requests (true) or its first n, until the
                         client closes
  "maxTokens": k         the round stops at max_tokens inside the tool's input after k complete top-level members
                         (default half of them, at least one): streamed as the API does it (R1, 13-cut-stream: the
                         members' deltas, a ping, message_delta max_tokens, message_stop, and NO content_block_stop for the
                         open block); not streamed, the tool_use carries those members only, the object closed (M5)
  "fallback": {"category": "cyber", "to": "claude-sonnet-5"}   a fallback block after output: streamed, the opening
                         words' first half, the fallback block, the rest (FPCore cancels at the block and re-issues the
                         body without the stream key); not streamed (the twin), the fallback block first, then the turn's
                         content, the message relabelled to the fallback model
  "refusal": {"category": "cyber"}   a decline after output: streamed, half the opening words, then message_delta
                         stop_reason refusal with stop_details (FPCore re-issues it unstreamed); the twin: content [],
                         stop_reason refusal, stop_details
The script's own "stream": {...} is the default for every streamed answer (one-shots and the default reply too).

The API's checks the stand-in also makes: an assistant turn with an empty text block is a 400 (R1, M4); a thinking block
this stand-in issued must come back in the echo with its signature unchanged (a changed one is the API's 400; a missing
one is only recorded).

Each record: t, path, key (bool; with key_check set, keyMatches: whether it is that key), version, beta, browser, headers
(the names, lowercased, sorted; never a value),
streamKey (the body had a "stream" key; None before the body was read), stream (answered as a stream), model, tools,
kind (one-shot | question | tool_result), question, results, delay, status, stop, reply, toolUse, thinkingEcho
(same | changed | missing, on a tool_result round for a tool whose round carried a thinking block), and how it ended:
ended (sent | complete | client-closed | cut | error | stub-stopped), endedAt, closedAt (when the client was seen to
close the connection, else None), bytes (body bytes written), events (whole events written), planned (events planned),
texts (text deltas written), firstTextAt, lastTextAt, streaming (true until the stream ends). A stream's record is
updated as it goes, so a runner reads stub.requests live.

  python3 tests/tools/coach-stub.py [--port 0] [--script FILE]    # serve until killed; one JSON line per request
  python3 tests/tools/coach-stub.py --self-test [--fpstream PATH | --no-fpcore]

Script (JSON): {"turns": [{"match": "words in the question", "text": "opening words", "tool": {"name": "...",
"input": {...}}, "final": "closing words", "delay": seconds before the first answer, and the knobs above}], "default":
"the reply to anything else", "stream": {...}}. tests/tools/native-chat.py imports this file and sets the script per
scenario (CoachStub(script).start() gives the port).

--self-test (no app, no network beyond this Mac's loopback): every request a tool made before streams answered byte for
byte as the file before streams answers it (git's a2cb2ec copy when git can show it, else the transcript's recorded
hash), and recorded with the same fields; every streamed shape read back by a small HTTP client of its own (chunked
framing, SSE), its event order and fields as R1's, and each complete one reassembled both by a reader of its own and by
FPCore itself through the command-line reader (fpstream read <status> <content-type> <chunks.json>, the bytes on stdin;
the path below or --fpstream), fed the chunks as they arrived, equal to the message the stand-in meant; the cut, error,
fallback, refusal and max_tokens shapes as their knobs say (the max_tokens stream, whose open tool block gets no
content_block_stop, is held against FPCore as the complete ones are: the cached fpstream build is FPCore from 2b6d6cd
on, whose reader closes an open block at message_stop, F-A; round D rebuilt it on 882d05e's); a client's close seen
within a poll, the hang, the 429.

The FPCore half needs the fpstream reader, which is not in the repository (built by hand in
~/Library/Caches/FPKit/r1/fpstream, against a snapshot of FPKit). Without it (absent, or --no-fpcore) the self-test says so
in a banner at its start and its end, runs none of the cases judged on FPCore's reads (never counted as passed), counts
the reads not made, and exits 3 when everything else passed. Exit 0: every case passed with the FPCore half run; 1: a case
failed; 3: the stand-in's own half passed and the FPCore half was not run.
"""
import argparse
import base64
import hashlib
import http.server
import json
import os
import random
import select
import socket
import subprocess
import sys
import tempfile
import threading
import time

DEFAULT_REPLY = 'Stand-in reply.'
ONE_SHOT = '{"message":"Stand-in card.","actions":[]}'
SSE_TYPE = 'text/event-stream; charset=utf-8'
FALLBACK_MODEL = 'claude-sonnet-5'
STREAM_DEFAULTS = {'pace': 0.02, 'chunk': [1, 20], 'firstByte': 0.0, 'splits': True, 'splitGap': 0.002}
PING_EVERY = 10.0
HANG_MAX = 900.0          # the longest a hang waits for the client to close
POLL = 0.02               # how often a wait looks for the client's close
ERRORS = {400: ('invalid_request_error', 'Bad request'), 401: ('authentication_error', 'invalid x-api-key'),
          402: ('billing_error', 'Your credit balance is too low to access the Anthropic API.'),
          403: ('permission_error', 'Permission denied'), 404: ('not_found_error', 'Not found'),
          413: ('request_too_large', 'Request too large'), 429: ('rate_limit_error', 'Number of requests has exceeded your rate limit'),
          500: ('api_error', 'Internal server error'), 503: ('api_error', 'Service unavailable'), 504: ('timeout_error', 'Request timed out'),
          529: ('overloaded_error', 'Overloaded')}
FPSTREAM = os.path.expanduser('~/Library/Caches/FPKit/r1/fpstream/.build/release/fpstream')
BASE_REV = 'a2cb2ec'      # the last commit before streams: what a request without the stream key is answered as
# The SHA-256 of the transcript (TRANSCRIPT's requests, the Date and Server lines out) as BASE_REV's file answers it on
# Python 3.9: the self-test's fallback when git cannot show that file.
BASE_TRANSCRIPT_SHA = '4b8df33e24031a46568c4d8e1d68fbd16fef363397e8a8b1f42a2aa956cb1668'


def _text_of(content):
    """The words of a message's content (a string, or its text blocks joined)."""
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        return ''.join(b.get('text', '') for b in content if isinstance(b, dict) and b.get('type') == 'text')
    return ''


def _sonnet(model):
    return isinstance(model, str) and model.startswith('claude-sonnet')


def _signature(seed):
    """A thinking block's signature: base64 of bytes made from the seed (never one the API wrote)."""
    out, h = b'', hashlib.sha256(('coach-stub signature ' + seed).encode()).digest()
    while len(out) < 240:
        out += h
        h = hashlib.sha256(h).digest()
    return base64.b64encode(out[:240]).decode('ascii')


def _members(inp):
    """A tool input as the API streams it: one string per top-level member, the first with the `{`, the last with the `}`
    (the top level spaced as `"k": v, `, each value compact)."""
    items = list((inp or {}).items())
    out = []
    for i, (k, v) in enumerate(items):
        s = ('{' if i == 0 else ', ') + json.dumps(k, ensure_ascii=False) + ': ' + json.dumps(v, separators=(',', ':'), ensure_ascii=False)
        out.append(s)
    if out:
        out[-1] += '}'
    return out


def _pieces(s, rng, lo, hi):
    out, i = [], 0
    while i < len(s):
        n = rng.randint(lo, hi) if hi > lo else lo
        out.append(s[i:i + max(1, n)])
        i += max(1, n)
    return out


def _sse(name, obj, pad=0):
    """One event's bytes: `event: <name>`, `data: <JSON>`, a blank line; the JSON compact, raw UTF-8, `pad` spaces before
    its last brace; a ping as the API writes it."""
    if name == 'ping':
        return b'event: ping\ndata: {"type": "ping"}\n\n'
    s = json.dumps(obj, separators=(',', ':'), ensure_ascii=False)
    if pad and s.endswith('}'):
        s = s[:-1] + ' ' * pad + '}'
    return ('event: %s\ndata: %s\n\n' % (name, s)).encode('utf-8')


def plan_stream(msg, model, rng, knobs=None, thinking=False, signature='', fallback=None, refusal=None, max_members=None):
    """The events of a streamed answer to the message `msg` (the one the request without the stream key would get: its
    id, content and usage counts) and the message a reader reassembles from them (`meant`, in message_start's key
    order). Returns (events [(name, bytes, seconds to wait before it)], meant)."""
    k = dict(STREAM_DEFAULTS)
    k.update(knobs or {})
    pace = float(k.get('pace') or 0)
    chunk = k.get('chunk')
    lo, hi = (chunk, chunk) if isinstance(chunk, int) else (int(chunk[0]), int(chunk[1]))
    content = [dict(b) for b in msg.get('content') or []]
    stop, details, meant_model = msg.get('stop_reason'), None, model
    blocks = []
    if thinking:
        blocks.append({'type': 'thinking', 'thinking': '', 'signature': signature})
    first_text = next((i for i, b in enumerate(content) if b.get('type') == 'text' and b.get('text')), None)
    words = content[first_text]['text'] if first_text is not None else DEFAULT_REPLY
    half = max(1, len(words) // 2)
    if refusal is not None:
        blocks.append({'type': 'text', 'text': words[:half]})
        stop = 'refusal'
        details = {'type': 'refusal', 'category': refusal.get('category', 'cyber'),
                   'explanation': refusal.get('explanation', 'The stand-in declined this request (a scripted refusal).')}
    elif fallback is not None:
        meant_model = fallback.get('to', FALLBACK_MODEL)
        rest = [b for i, b in enumerate(content) if i != first_text]
        blocks += [{'type': 'text', 'text': words[:half]},
                   {'type': 'fallback', 'from': {'model': model}, 'to': {'model': meant_model},
                    'trigger': {'type': 'refusal', 'category': fallback.get('category', 'cyber')}}]
        if words[half:]:
            blocks.append({'type': 'text', 'text': words[half:]})
        blocks += rest
    else:
        blocks += content
    open_at = None
    if max_members is not None:
        open_at = max((i for i, b in enumerate(blocks) if b.get('type') == 'tool_use'), default=None)
        stop = 'max_tokens'
    usage = msg.get('usage') or {}
    in_t, out_t = usage.get('input_tokens', 120), usage.get('output_tokens', 24)
    zero = {'ephemeral_5m_input_tokens': 0, 'ephemeral_1h_input_tokens': 0}
    start_usage = {'input_tokens': in_t, 'cache_creation_input_tokens': 0, 'cache_read_input_tokens': 0, 'cache_creation': dict(zero),
                   'output_tokens': 2, 'service_tier': 'standard', 'inference_geo': 'global', 'speed': 'standard'}
    served = [{'input_tokens': in_t, 'output_tokens': out_t, 'cache_read_input_tokens': 0, 'cache_creation_input_tokens': 0,
               'cache_creation': dict(zero), 'type': 'message', 'model': None}]
    if fallback is not None:
        served = [dict(served[0], model=model), dict(served[0], type='fallback_message', model=meant_model)]
    delta_usage = {'input_tokens': in_t, 'cache_creation_input_tokens': 0, 'cache_read_input_tokens': 0, 'output_tokens': out_t,
                   'output_tokens_details': {'thinking_tokens': 8 if thinking else 0}, 'iterations': served}
    head = {'model': model, 'id': msg.get('id'), 'type': 'message', 'role': 'assistant', 'content': [], 'container': None,
            'stop_reason': None, 'stop_sequence': None, 'stop_details': None, 'usage': start_usage, 'diagnostics': None}
    events = []

    def ev(name, obj, wait):
        events.append((name, _sse(name, obj, rng.randint(0, 15)), wait))
    ev('message_start', {'type': 'message_start', 'message': head}, 0)
    final = []
    for idx, b in enumerate(blocks):
        t = b.get('type')
        if t == 'text':
            start = {'type': 'text', 'text': ''}
        elif t == 'thinking':
            start = {'type': 'thinking', 'thinking': '', 'signature': ''}
        elif t == 'tool_use':
            start = {'type': 'tool_use', 'id': b.get('id'), 'name': b.get('name'), 'input': {}, 'caller': {'type': 'direct'}}
        else:
            start = dict(b)
        ev('content_block_start', {'type': 'content_block_start', 'index': idx, 'content_block': start}, pace)
        if idx == 0:
            ev('ping', None, 0)

        def delta(d, wait):
            ev('content_block_delta', {'type': 'content_block_delta', 'index': idx, 'delta': d}, wait)
        if t == 'text':
            for p in _pieces(b['text'], rng, lo, hi):
                delta({'type': 'text_delta', 'text': p}, pace)
            final.append({'type': 'text', 'text': b['text']})
        elif t == 'thinking':
            delta({'type': 'thinking_delta', 'thinking': ''}, pace)
            delta({'type': 'signature_delta', 'signature': signature}, 0)
            final.append({'type': 'thinking', 'thinking': '', 'signature': signature})
        elif t == 'tool_use':
            inp = b.get('input') or {}
            ms = _members(inp)
            if idx == open_at:
                keep = max(1, len(ms) // 2) if max_members in (None, True) else max(1, int(max_members))
                keep = min(keep, len(ms))
                ms = [m[:-1] if i == len(ms) - 1 and m.endswith('}') else m for i, m in enumerate(ms)][:keep]
                inp = dict(list(inp.items())[:keep])
            delta({'type': 'input_json_delta', 'partial_json': ''}, pace)
            for m in ms:
                for j, p in enumerate(_pieces(m, rng, 1, 12)):
                    delta({'type': 'input_json_delta', 'partial_json': p}, pace if j == 0 else 0)
            final.append({'type': 'tool_use', 'id': b.get('id'), 'name': b.get('name'), 'input': inp, 'caller': {'type': 'direct'}})
        else:
            final.append(dict(b))
        if idx != open_at:
            ev('content_block_stop', {'type': 'content_block_stop', 'index': idx}, 0)
    if open_at is not None:
        ev('ping', None, pace)
    ev('message_delta', {'type': 'message_delta', 'delta': {'stop_reason': stop, 'stop_sequence': None, 'stop_details': details,
                                                            'container': None}, 'usage': delta_usage}, pace)
    ev('message_stop', {'type': 'message_stop'}, 0)
    merged = dict(start_usage)
    merged.update(delta_usage)
    meant = dict(head, model=meant_model, content=final, stop_reason=stop, stop_details=details, usage=merged)
    return events, meant


class _Conn:
    """The handler's connection while a stream or a wait runs: the client's close seen (a readable socket that reads
    nothing), one chunk at a time."""

    def __init__(self, handler, stub):
        self.h, self.stub, self.sock = handler, stub, handler.connection
        self.closed_at = None

    def gone(self):
        if self.closed_at is not None:
            return True
        try:
            r, _w, _x = select.select([self.sock], [], [], 0)
            if r and self.sock.recv(1, socket.MSG_PEEK) == b'':
                self.closed_at = round(time.time(), 3)
        except (OSError, ValueError):
            self.closed_at = round(time.time(), 3)
        return self.closed_at is not None

    def pause(self, seconds, ping=None, on_ping=None):
        """Waits `seconds` (a ping every `ping` seconds through on_ping): None, or 'gone' / 'stopped' when the client
        closed or the stand-in stops meanwhile."""
        end = time.time() + max(0.0, seconds)
        next_ping = time.time() + ping if ping else None
        while True:
            if self.stub.stopping.is_set():
                return 'stopped'
            if self.gone():
                return 'gone'
            now = time.time()
            if now >= end:
                return None
            if next_ping and now >= next_ping:
                if not on_ping():
                    return 'gone'
                next_ping = now + ping
            time.sleep(min(POLL, max(0.0, end - now)))

    def chunk(self, data):
        if not data:
            return True
        try:
            self.h.wfile.write(b'%x\r\n' % len(data) + data + b'\r\n')
            return True
        except OSError:
            if self.closed_at is None:
                self.closed_at = round(time.time(), 3)
            return False

    def end(self):
        try:
            self.h.wfile.write(b'0\r\n\r\n')
            return True
        except OSError:
            if self.closed_at is None:
                self.closed_at = round(time.time(), 3)
            return False

    def abort(self):
        try:
            self.sock.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass


class CoachStub:
    def __init__(self, script=None, host='127.0.0.1', port=0):
        self.script = script or {}
        self.requests = []
        self.issued = {}          # tool_use id -> the turn that issued it
        self.sigs = {}            # tool_use id -> the signature of the thinking block of its round (a streamed Sonnet round)
        self.asked = {}           # id(turn) -> question-round requests so far
        self.streamed = {}        # id(turn) -> question-round answers streamed so far
        self.plans = {}           # record index -> {events: [names], meant}: a stream's plan, for the self-test
        self.lock = threading.Lock()
        self.stopping = threading.Event()
        self.seq = 0
        self.host = host
        self.port = port
        self.server = None
        self.thread = None
        self.echo = None          # a function to print each record (the CLI)
        self.key_check = None     # a key the requests should carry: each record then says keyMatches (a bool, never the key)

    # The server

    def start(self):
        stub = self

        class Handler(http.server.BaseHTTPRequestHandler):
            protocol_version = 'HTTP/1.1'

            def log_message(self, *a):
                pass

            def _send(self, status, obj, extra=None):
                out = json.dumps(obj).encode()
                self.send_response(status)
                self.send_header('content-type', 'application/json')
                self.send_header('content-length', str(len(out)))
                self.send_header('access-control-allow-origin', '*')
                self.send_header('request-id', 'req_stub_%d' % stub.seq)
                for k, v in (extra or {}).items():
                    self.send_header(k, v)
                self.end_headers()
                self.wfile.write(out)
                return len(out)

            def do_OPTIONS(self):   # a browser's preflight (CapacitorHttp sends none)
                self.send_response(204)
                self.send_header('access-control-allow-origin', '*')
                self.send_header('access-control-allow-headers', '*')
                self.send_header('access-control-allow-methods', 'POST, OPTIONS')
                self.send_header('content-length', '0')
                self.end_headers()

            def do_GET(self):
                self._send(404, stub.error('not_found_error', 'Not found'))

            def do_POST(self):
                n = int(self.headers.get('content-length') or 0)
                raw = self.rfile.read(n) if n else b''
                status, body, rec, plan = stub._take(self.path, {k.lower(): v for k, v in self.headers.items()}, raw,
                                                     list(self.headers.keys()))
                conn = _Conn(self, stub)
                try:
                    if plan.get('hang'):
                        why = conn.pause(HANG_MAX)
                        if why:
                            stub._ended(rec, conn, why)
                            self.close_connection = True
                            return
                    if rec.get('delay'):
                        why = conn.pause(rec['delay'])   # a slow answer, as the API's can be (the chat shows Thinking meanwhile)
                        if why:
                            stub._ended(rec, conn, why)
                            self.close_connection = True
                            return
                    if plan.get('stream'):
                        stub._stream(self, conn, rec, plan)
                    else:
                        try:
                            rec['bytes'] = self._send(status, body, plan.get('headers'))
                            rec.update(ended='sent', endedAt=round(time.time(), 3))
                        except OSError:
                            stub._ended(rec, conn, 'gone')
                            self.close_connection = True
                finally:
                    if stub.echo:
                        stub.echo(dict(rec))

        self.server = http.server.ThreadingHTTPServer((self.host, self.port), Handler)
        self.port = self.server.server_address[1]
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        return self.port

    def stop(self):
        self.stopping.set()
        if self.server:
            self.server.shutdown()
            self.server.server_close()
            self.server = None

    @property
    def base(self):
        return 'http://%s:%d' % (self.host, self.port)

    # The API

    @staticmethod
    def error(kind, message):
        return {'type': 'error', 'error': {'type': kind, 'message': message}}

    def message(self, model, content, stop):
        self.seq += 1
        return {'id': 'msg_stub_%03d' % self.seq, 'type': 'message', 'role': 'assistant', 'model': model or 'claude-sonnet-5-5',
                'content': content, 'stop_reason': stop, 'stop_sequence': None,
                'usage': {'input_tokens': 120, 'output_tokens': 24, 'cache_creation_input_tokens': 0, 'cache_read_input_tokens': 0}}

    def turn_for(self, question):
        q = question.lower()
        for t in self.script.get('turns') or []:
            if t.get('match') and t['match'].lower() in q:
                return t
        return None

    def answer(self, path, headers, raw):
        """(status, body, record) for one request (the record a copy; a streamed answer's body is the message its events
        make)."""
        status, body, rec, _plan = self._take(path, headers, raw)
        return status, body, dict(rec)

    def _take(self, path, headers, raw, names=()):
        """(status, body, the live record, the plan: stream, events, knobs, hang, headers) for one request."""
        with self.lock:
            rec = {'t': round(time.time(), 3), 'path': path, 'key': bool(headers.get('x-api-key')),
                   'version': headers.get('anthropic-version'), 'beta': headers.get('anthropic-beta'),
                   'browser': headers.get('anthropic-dangerous-direct-browser-access'),
                   'headers': sorted({str(n).lower() for n in (names or headers.keys())}), 'streamKey': None, 'stream': False}
            if self.key_check is not None:
                rec['keyMatches'] = headers.get('x-api-key') == self.key_check
            self.requests.append(rec)
            plan = {}
            status, body = self._answer(path, headers, raw, rec, plan)
            rec['status'] = status
            rec['stop'] = body.get('stop_reason') if isinstance(body, dict) else None
            rec['reply'] = _text_of(body.get('content')) if isinstance(body, dict) and body.get('content') else None
            rec['toolUse'] = [b.get('name') for b in (body.get('content') or []) if b.get('type') == 'tool_use'] if isinstance(body, dict) else []
            rec.update(ended=None, endedAt=None, closedAt=None, bytes=0)
            if plan.get('stream'):
                rec.update(stream=True, events=0, planned=len(plan['events']), texts=0, firstTextAt=None, lastTextAt=None, streaming=True)
                self.plans[len(self.requests) - 1] = {'events': [n for n, _b, _w in plan['events']], 'meant': plan['meant'],
                                                      'knobs': plan['knobs'], 'full': plan['events']}
            return status, body, rec, plan

    def _knobs(self, turn, which):
        """The stream's knobs for a turn's round ('question' or 'result'), the script's own over the defaults."""
        k = dict(STREAM_DEFAULTS)
        k.update(self.script.get('stream') or {})
        if turn is not None:
            spec = turn.get('stream') if which == 'question' else turn.get('resultStream')
            if which == 'result' and spec is None:
                q = turn.get('stream')
                q = (q[0] if q else {}) if isinstance(q, list) else (q or {})
                spec = {x: y for x, y in q.items() if x in ('pace', 'chunk', 'firstByte', 'splits', 'splitGap', 'thinking')}
            if isinstance(spec, list):
                n = self.streamed.get(id(turn), 0)
                spec = spec[min(n, len(spec) - 1)] if spec else {}
            k.update(spec or {})
        return k

    def _streamed(self, plan, msg, model, turn, which, tool_round=False, **shape):
        """The request is answered as a stream: its plan, and the message its events make (the record's body)."""
        knobs = self._knobs(turn, which)
        if turn is not None and which == 'question':
            self.streamed[id(turn)] = self.streamed.get(id(turn), 0) + 1
        th = knobs.get('thinking')
        thinking = _sonnet(model) and (th if isinstance(th, bool) else tool_round)
        tid = next((b.get('id') for b in msg.get('content') or [] if b.get('type') == 'tool_use'), None)
        sig = _signature('%s %s' % (msg.get('id'), tid)) if thinking else ''
        if thinking and tid:
            self.sigs[tid] = sig
        rng = random.Random('%s|%s' % (msg.get('id'), which))
        events, meant = plan_stream(msg, model, rng, knobs, thinking=thinking, signature=sig, **shape)
        plan.update(stream=True, events=events, meant=meant, knobs=knobs, rng=rng)
        return 200, meant

    def _answer(self, path, headers, raw, rec, plan):
        if path.split('?')[0] != '/v1/messages':
            return 404, self.error('not_found_error', 'Not found')
        if not headers.get('x-api-key'):
            return 401, self.error('authentication_error', 'x-api-key header is required')
        if not headers.get('anthropic-version'):
            return 400, self.error('invalid_request_error', 'anthropic-version: header is required')
        try:
            body = json.loads(raw.decode('utf-8'))
        except Exception:
            return 400, self.error('invalid_request_error', 'There was an error parsing the body')
        if isinstance(body, dict):
            rec['streamKey'] = 'stream' in body
        msgs = body.get('messages') if isinstance(body, dict) else None
        model = body.get('model') if isinstance(body, dict) else None
        if not isinstance(model, str) or not model:
            return 400, self.error('invalid_request_error', 'model: Field required')
        if not isinstance(body.get('max_tokens'), int) or body['max_tokens'] < 1:
            return 400, self.error('invalid_request_error', 'max_tokens: Field required')
        # (consecutive turns of one role are combined by the API, not refused)
        if not isinstance(msgs, list) or not msgs or not isinstance(msgs[0], dict) or msgs[0].get('role') != 'user':
            return 400, self.error('invalid_request_error', 'messages: the first message must use the "user" role')
        for i, m in enumerate(msgs):   # R1 M4: the API refuses an empty text block
            for b in (m.get('content') if isinstance(m, dict) and isinstance(m.get('content'), list) else []):
                if isinstance(b, dict) and b.get('type') == 'text' and b.get('text') == '':
                    return 400, self.error('invalid_request_error', 'messages: text content blocks must be non-empty')
        stream = body.get('stream') is True
        rec['model'] = model
        tools = body.get('tools') or []
        rec['tools'] = len(tools)
        last = msgs[-1]
        results = [b for b in last.get('content') or [] if isinstance(b, dict) and b.get('type') == 'tool_result'] if isinstance(last.get('content'), list) else []
        if not tools:
            rec['kind'] = 'one-shot'
            msg = self.message(model, [{'type': 'text', 'text': ONE_SHOT}], 'end_turn')
            return self._streamed(plan, msg, model, None, 'one-shot') if stream else (200, msg)
        if results:
            rec['kind'] = 'tool_result'
            rec['results'] = [{'id': r.get('tool_use_id'), 'error': bool(r.get('is_error')), 'content': str(r.get('content'))[:300]} for r in results]
            turn = None
            for r in results:
                if r.get('tool_use_id') not in self.issued:
                    return 400, self.error('invalid_request_error', 'messages: unexpected `tool_use_id` found in `tool_result` blocks: %s' % r.get('tool_use_id'))
                turn = self.issued[r.get('tool_use_id')]
            rec['question'] = turn.get('question')
            sigs = [self.sigs[r.get('tool_use_id')] for r in results if r.get('tool_use_id') in self.sigs]
            if sigs:
                prev = msgs[-2] if len(msgs) > 1 and isinstance(msgs[-2], dict) else {}
                th = [b for b in (prev.get('content') if isinstance(prev.get('content'), list) else []) if isinstance(b, dict) and b.get('type') == 'thinking']
                got = [b.get('signature') for b in th]
                rec['thinkingEcho'] = 'same' if sigs[0] in got else ('changed' if got else 'missing')
                if rec['thinkingEcho'] == 'changed':
                    return 400, self.error('invalid_request_error', 'messages.%d.content.0: Invalid `signature` in `thinking` block' % (len(msgs) - 2))
            msg = self.message(model, [{'type': 'text', 'text': turn.get('final') or DEFAULT_REPLY}], 'end_turn')
            return self._streamed(plan, msg, model, turn, 'result') if stream else (200, msg)
        question = _text_of(last.get('content'))
        rec['kind'] = 'question'
        rec['question'] = question[:200]
        turn = self.turn_for(question)
        if turn and turn.get('delay'):
            rec['delay'] = float(turn['delay'])
        if not turn:
            msg = self.message(model, [{'type': 'text', 'text': self.script.get('default') or DEFAULT_REPLY}], 'end_turn')
            return self._streamed(plan, msg, model, None, 'question') if stream else (200, msg)
        n = self.asked.get(id(turn), 0)
        self.asked[id(turn)] = n + 1
        hang = turn.get('hang')
        if hang is True or (type(hang) is int and n < hang):
            plan['hang'] = True
        before = turn.get('before') or []
        if n < len(before):
            b = before[n] or {}
            code = int(b.get('status') or 429)
            kind, words = ERRORS.get(code, ('api_error', 'Error'))
            if b.get('retryAfter') is not None:
                plan['headers'] = {'retry-after': str(b['retryAfter'])}
            return code, self.error(b.get('type') or kind, b.get('message') or words)
        shape = {}
        for knob in ('fallback', 'refusal'):
            if turn.get(knob) is not None:
                shape[knob] = turn[knob] if isinstance(turn[knob], dict) else {}
        if turn.get('maxTokens') is not None:
            shape['max_members'] = turn['maxTokens']
        if not turn.get('tool'):
            msg = self.message(model, [{'type': 'text', 'text': turn.get('final') or turn.get('text') or DEFAULT_REPLY}], 'end_turn')
            return self._streamed(plan, msg, model, turn, 'question', **shape) if stream else (200, self._twin(msg, model, shape))
        tid = 'toolu_stub_%03d' % (len(self.issued) + 1)
        self.issued[tid] = dict(turn, question=question[:200])
        content = []
        if turn.get('text'):
            content.append({'type': 'text', 'text': turn['text']})
        content.append({'type': 'tool_use', 'id': tid, 'name': turn['tool']['name'], 'input': turn['tool'].get('input') or {}})
        msg = self.message(model, content, 'tool_use')
        return self._streamed(plan, msg, model, turn, 'question', tool_round=True, **shape) if stream else (200, self._twin(msg, model, shape))

    @staticmethod
    def _twin(msg, model, shape):
        """The answer without the stream key to a turn with a fallback, refusal or max_tokens knob (else `msg` as is)."""
        if not shape:
            return msg
        out = dict(msg)
        if 'refusal' in shape:
            r = shape['refusal']
            out.update(content=[], stop_reason='refusal')
            out['stop_details'] = {'type': 'refusal', 'category': r.get('category', 'cyber'),
                                   'explanation': r.get('explanation', 'The stand-in declined this request (a scripted refusal).')}
            return out
        if 'fallback' in shape:
            f = shape['fallback']
            to = f.get('to', FALLBACK_MODEL)
            out['model'] = to
            out['content'] = [{'type': 'fallback', 'from': {'model': model}, 'to': {'model': to},
                               'trigger': {'type': 'refusal', 'category': f.get('category', 'cyber')}}] + list(msg['content'])
        if 'max_members' in shape:
            content = [dict(b) for b in out['content']]
            at = max((i for i, b in enumerate(content) if b.get('type') == 'tool_use'), default=None)
            if at is not None:
                items = list((content[at].get('input') or {}).items())
                m = shape['max_members']
                keep = max(1, len(items) // 2) if m in (None, True) else max(1, int(m))
                content[at]['input'] = dict(items[:keep])
            out['content'] = content
            out['stop_reason'] = 'max_tokens'
        return out

    # A stream

    def _ended(self, rec, conn, why):
        rec.update(ended='client-closed' if why == 'gone' else 'stub-stopped', closedAt=conn.closed_at,
                   endedAt=round(time.time(), 3), streaming=False)

    def _stream(self, h, conn, rec, plan):
        k, events, rng = plan['knobs'], plan['events'], plan['rng']
        try:
            h.send_response(200)
            ct = k.get('contentType', SSE_TYPE)
            if ct is not None:
                h.send_header('content-type', ct)
            h.send_header('cache-control', 'no-cache')
            h.send_header('transfer-encoding', 'chunked')
            h.send_header('connection', 'close')
            h.send_header('access-control-allow-origin', '*')
            h.send_header('request-id', 'req_stub_%d' % self.seq)
            h.end_headers()
        except OSError:
            return self._ended(rec, conn, 'gone')
        h.close_connection = True
        if k.get('firstByte'):
            why = conn.pause(float(k['firstByte']))
            if why:
                return self._ended(rec, conn, why)
        hang = k.get('hang') if type(k.get('hang')) is int else None
        if hang == 0:
            return self._ended(rec, conn, conn.pause(HANG_MAX) or 'gone')
        silence, err = k.get('silence') or {}, k.get('error') or {}

        def ping():
            ok = conn.chunk(_sse('ping', None))
            if ok:
                rec['bytes'] += len(_sse('ping', None))
            return ok
        if k.get('oneChunk'):
            return self._one_chunk(conn, rec, events, k, ping)
        for i, (name, data, wait) in enumerate(events, 1):
            if name == 'message_delta' and k.get('holdEnd'):
                # every word written, the reply held back from its end (a runner's look at the finished live text)
                why = conn.pause(float(k['holdEnd']), ping=float(k.get('holdPing') or PING_EVERY), on_ping=ping)
                if why:
                    return self._ended(rec, conn, why)
                rec['heldAt'] = round(time.time(), 3)
            if wait:
                why = conn.pause(wait)
                if why:
                    return self._ended(rec, conn, why)
            if k.get('cut') == i:
                part = data[:max(1, len(data) // 2)]
                if conn.chunk(part):
                    rec['bytes'] += len(part)
                conn.abort()
                rec.update(ended='cut', endedAt=round(time.time(), 3), streaming=False)
                return
            if not self._event(conn, data, rng, k):
                return self._ended(rec, conn, 'gone')
            rec['events'] = i
            rec['bytes'] += len(data)
            if name == 'content_block_delta' and b'"text_delta"' in data:
                now = round(time.time(), 3)
                rec['texts'] += 1
                rec['lastTextAt'] = now
                if rec['firstTextAt'] is None:
                    rec['firstTextAt'] = now
            if silence.get('after') == i:
                why = conn.pause(float(silence.get('seconds') or 0), ping=float(silence.get('ping') or PING_EVERY), on_ping=ping)
                if why:
                    return self._ended(rec, conn, why)
            if hang == i:
                return self._ended(rec, conn, conn.pause(HANG_MAX) or 'gone')
            if err.get('after') == i:
                e = _sse('error', {'type': 'error', 'error': {'type': err.get('type', 'overloaded_error'),
                                                              'message': err.get('message', 'Overloaded')}})
                if conn.chunk(e):
                    rec['bytes'] += len(e)
                conn.end()
                rec.update(ended='error', endedAt=round(time.time(), 3), streaming=False)
                return
        if not conn.end():
            return self._ended(rec, conn, 'gone')
        rec.update(ended='complete', endedAt=round(time.time(), 3), streaming=False)

    def _one_chunk(self, conn, rec, events, k, ping):
        """oneChunk: every event up to the last block's content_block_stop in one HTTP chunk (one time stamp for every text
        delta), then holdEnd as the per-event loop holds it (pings in the hold), then the rest in one chunk, then the end.
        pace, silence, splits and splitGap do not apply; cut, error and hang are not combined with it."""
        stops = [i for i, (name, _d, _w) in enumerate(events) if name == 'content_block_stop']
        at = stops[-1] + 1 if stops else next((i for i, (name, _d, _w) in enumerate(events) if name == 'message_delta'), len(events))
        head, rest = events[:at], events[at:]
        if not k.get('holdEnd'):   # no hold: the end goes in the same chunk
            head, rest = events, []
        if not conn.chunk(b''.join(data for _n, data, _w in head)):
            return self._ended(rec, conn, 'gone')
        now = round(time.time(), 3)
        for name, data, _w in head:
            rec['bytes'] += len(data)
            if name == 'content_block_delta' and b'"text_delta"' in data:
                rec['texts'] += 1
                rec['lastTextAt'] = now
                if rec['firstTextAt'] is None:
                    rec['firstTextAt'] = now
        rec['events'] = len(head)
        if rest:
            why = conn.pause(float(k['holdEnd']), ping=float(k.get('holdPing') or PING_EVERY), on_ping=ping)
            if why:
                return self._ended(rec, conn, why)
            rec['heldAt'] = round(time.time(), 3)
            if not conn.chunk(b''.join(data for _n, data, _w in rest)):
                return self._ended(rec, conn, 'gone')
            rec['events'] = len(events)
            rec['bytes'] += sum(len(data) for _n, data, _w in rest)
        if not conn.end():
            return self._ended(rec, conn, 'gone')
        rec.update(ended='complete', endedAt=round(time.time(), 3), streaming=False)

    @staticmethod
    def _event(conn, data, rng, k):
        """One event's bytes in one to four chunks, cut anywhere (inside a line; half the events that hold a character of
        more than one byte also inside one)."""
        cuts = []
        if k.get('splits', True) and len(data) > 8:
            cuts = rng.sample(range(1, len(data)), rng.randint(0, 2))
            inside = [i for i in range(1, len(data)) if (data[i] & 0xC0) == 0x80]   # inside a UTF-8 character
            if inside and rng.random() < 0.5:
                cuts.append(rng.choice(inside))
            cuts = sorted(set(cuts))
        parts, at = [], 0
        for c in cuts + [len(data)]:
            if c > at:
                parts.append(data[at:c])
                at = c
        for j, p in enumerate(parts):
            if j and k.get('splitGap'):
                if conn.pause(float(k['splitGap'])):
                    return False
            if not conn.chunk(p):
                return False
        return True


# ── the self-test ───────────────────────────────────────────────────────────────────────────────────────────────────

class _Reader:
    """A raw HTTP/1.1 response read off a socket: the status, the headers, a content-length body or chunked framing
    with each chunk's payload and arrival time."""

    def __init__(self, sock):
        self.s, self.buf, self.eof = sock, b'', False

    def _fill(self):
        try:
            d = self.s.recv(65536)
        except socket.timeout:
            raise
        except OSError:
            d = b''
        if not d:
            self.eof = True
            return False
        self.buf += d
        return True

    def line(self):
        while b'\r\n' not in self.buf:
            if not self._fill():
                return None
        out, self.buf = self.buf.split(b'\r\n', 1)
        return out

    def exact(self, n):
        while len(self.buf) < n:
            if not self._fill():
                return None
        out, self.buf = self.buf[:n], self.buf[n:]
        return out


def _request(port, method='POST', path='/v1/messages', headers=None, body=b'', close_after_events=None, timeout=15,
             close_after_headers=None, close_after_s=None):
    """One request on its own connection: {status, head (the status and header lines as they came), headers, body,
    chunks [(t, bytes)], end ('framed' | 'eof' | 'timeout' | 'closed'), closedAt}. close_after_events: the client closes
    once that many whole SSE events are in; close_after_headers: once the headers are in and that many seconds passed with
    nothing; close_after_s: that many seconds after sending, whatever came."""
    s = socket.create_connection(('127.0.0.1', port), timeout=timeout)
    s.settimeout(close_after_s if close_after_s else timeout)
    hs = [('host', '127.0.0.1:%d' % port)] + list(headers if headers is not None else [
        ('content-type', 'application/json'), ('x-api-key', 'sk-ant-stub-self-test'), ('anthropic-version', '2023-06-01')])
    if method == 'POST':
        hs.append(('content-length', str(len(body))))
    s.sendall(('%s %s HTTP/1.1\r\n' % (method, path)).encode() + b''.join(('%s: %s\r\n' % kv).encode() for kv in hs) + b'\r\n' + body)
    r = _Reader(s)
    out = {'status': None, 'head': [], 'headers': {}, 'body': b'', 'chunks': [], 'end': None, 'closedAt': None}

    def close(why):
        out['end'] = why
        out['closedAt'] = time.time()
        s.close()
        return out
    try:
        st = r.line()
        if st is None:
            return close('eof')
        out['head'].append(st)
        out['status'] = int(st.split()[1])
        while True:
            ln = r.line()
            if ln is None:
                return close('eof')
            if ln == b'':
                break
            out['head'].append(ln)
            k, _c, v = ln.decode('latin-1').partition(':')
            out['headers'][k.strip().lower()] = v.strip()
        if 'content-length' in out['headers']:
            out['body'] = r.exact(int(out['headers']['content-length'])) or b''
            return close('framed')
        if close_after_headers is not None:
            s.settimeout(close_after_headers)
        while True:
            ln = r.line()
            if ln is None:
                return close('eof')
            size = int(ln.split(b';')[0], 16)
            if size == 0:
                r.line()
                return close('framed')
            data = r.exact(size)
            if data is None or r.exact(2) is None:
                if data:
                    out['chunks'].append((time.time(), data))
                    out['body'] += data
                return close('eof')
            out['chunks'].append((time.time(), data))
            out['body'] += data
            if close_after_events is not None and out['body'].count(b'\n\n') >= close_after_events:
                return close('closed')
    except socket.timeout:
        return close('timeout')


def read_sse(data):
    """SSE events from bytes (LF lines, as the stand-in writes them): [(name, data text)]; an unterminated last event is
    dropped."""
    out = []
    for block in data.split(b'\n\n')[:-1]:
        name, parts = None, []
        for ln in block.split(b'\n'):
            if ln.startswith(b'event:'):
                name = ln[6:].lstrip(b' ').decode('utf-8')
            elif ln.startswith(b'data:'):
                v = ln[5:]
                parts.append((v[1:] if v.startswith(b' ') else v).decode('utf-8'))
        if name and parts:
            out.append((name, '\n'.join(parts)))
    return out


def assemble(events, close_open=False):
    """A message from SSE events, by the wire rules (C-F): None when it is not complete (no message_stop, a block still
    open unless close_open, an error event). close_open: at message_stop an open tool_use's buffer is closed with `}`
    (R1's F-A, the members whole), an open text block kept."""
    msg, blocks, bufs, open_, stopped = None, [], {}, set(), False
    for name, text in events:
        if name == 'ping':
            continue
        d = json.loads(text)
        t = d.get('type')
        if name == 'error' or t == 'error':
            return None
        if t == 'message_start':
            msg = d['message']
        elif t == 'content_block_start':
            blocks.append(dict(d['content_block']))
            open_.add(d['index'])
            if blocks[-1].get('type') == 'tool_use':
                bufs[d['index']] = ''
        elif t == 'content_block_delta':
            b, dl = blocks[d['index']], d['delta']
            if dl['type'] == 'text_delta':
                b['text'] = b.get('text', '') + dl['text']
            elif dl['type'] == 'thinking_delta':
                b['thinking'] = b.get('thinking', '') + dl['thinking']
            elif dl['type'] == 'signature_delta':
                b['signature'] = dl['signature']
            elif dl['type'] == 'input_json_delta':
                bufs[d['index']] += dl['partial_json']
        elif t == 'content_block_stop':
            i = d['index']
            open_.discard(i)
            if i in bufs:
                blocks[i]['input'] = json.loads(bufs[i]) if bufs[i].strip() else {}
        elif t == 'message_delta':
            for x in ('stop_reason', 'stop_sequence', 'stop_details', 'container'):
                if x in d['delta']:
                    msg[x] = d['delta'][x]
            u = dict(msg.get('usage') or {})
            u.update({x: y for x, y in (d.get('usage') or {}).items() if y is not None})
            msg['usage'] = u
        elif t == 'message_stop':
            stopped = True
    if msg is None or not stopped:
        return None
    if open_:
        if not close_open:
            return None
        for i in sorted(open_):
            if i in bufs:
                blocks[i]['input'] = json.loads(bufs[i] + '}')
    msg = dict(msg)
    msg['content'] = [b for b in blocks if not (b.get('type') == 'text' and b.get('text') == '')]
    return msg


def _fpstream(path, status, ctype, chunks):
    """FPCore's StreamReader through the command-line reader: its answer for these bytes fed in these chunks."""
    with tempfile.NamedTemporaryFile('w', suffix='.json', delete=False) as f:
        json.dump([len(c) for c in chunks if c], f)
        sizes = f.name
    try:
        r = subprocess.run([path, 'read', str(status), ctype if ctype else '-', sizes], input=b''.join(chunks), capture_output=True, timeout=60)
    finally:
        os.remove(sizes)
    if r.returncode != 0:
        return {'outcome': 'fpstream-failed', 'code': r.returncode, 'err': r.stderr.decode('utf-8', 'replace')[:300]}
    return json.loads(r.stdout.decode('utf-8'))


def _body(question=None, model='claude-haiku-4-5-20251001', tools=True, stream=None, messages=None, **more):
    b = {'model': model, 'max_tokens': 1024, 'messages': messages or [{'role': 'user', 'content': question or 'Hello'}]}
    if tools:
        b['tools'] = [{'name': 'set_exercise_weight', 'description': 'x', 'input_schema': {'type': 'object'}}]
    if stream is not None:
        b['stream'] = stream
    b.update(more)
    return json.dumps(b).encode()


# The transcript: every kind of request a tool made before streams, in one stand-in's life. Its responses, the Date and
# Server lines out, must be what BASE_REV's file answered, byte for byte.
TRANSCRIPT_SCRIPT = {'turns': [{'match': 'Add 5 lb', 'text': 'On it.', 'tool': {'name': 'set_exercise_weight', 'input': {'name': 'Bench Press', 'weight': 190}},
                                'final': 'Done: Bench Press is 190 lb from this week on.', 'delay': 0.15},
                               {'match': 'week on track', 'final': 'Your week is on track.'},
                               {'match': 'plain text', 'text': 'Only the opening words.'}],
                     'default': 'The default reply.'}
TOOL_BODY_KEYS = ('name', 'input')


def _transcript_requests():
    """[(method, path, headers or None for the default, body)]: the transcript's requests, in order. The tool_result one
    names the id the first tool turn is given (toolu_stub_001)."""
    std = None
    no_key = [('content-type', 'application/json'), ('anthropic-version', '2023-06-01')]
    no_ver = [('content-type', 'application/json'), ('x-api-key', 'k')]
    with_all = [('content-type', 'application/json'), ('x-api-key', 'k'), ('anthropic-version', '2023-06-01'),
                ('anthropic-beta', 'server-side-fallback-2026-07-01'), ('anthropic-dangerous-direct-browser-access', 'true')]
    q1 = [{'role': 'user', 'content': 'Add 5 lb to my Bench Press, please'}]
    r1 = q1 + [{'role': 'assistant', 'content': [{'type': 'text', 'text': 'On it.'},
                                                 {'type': 'tool_use', 'id': 'toolu_stub_001', 'name': 'set_exercise_weight', 'input': {'name': 'Bench Press', 'weight': 190}}]},
               {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'toolu_stub_001', 'content': '{"ok":true}'}]}]
    bad_id = q1 + [{'role': 'assistant', 'content': [{'type': 'tool_use', 'id': 'toolu_x', 'name': 'n', 'input': {}}]},
                   {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'toolu_x', 'content': 'x'}]}]
    return [
        ('OPTIONS', '/v1/messages', [('access-control-request-method', 'POST')], b''),
        ('GET', '/v1/messages', std, b''),
        ('POST', '/v1/other', std, _body('x')),
        ('POST', '/v1/messages', no_key, _body('x')),
        ('POST', '/v1/messages', no_ver, _body('x')),
        ('POST', '/v1/messages', std, b'{not json'),
        ('POST', '/v1/messages', std, json.dumps({'max_tokens': 5, 'messages': [{'role': 'user', 'content': 'x'}]}).encode()),
        ('POST', '/v1/messages', std, json.dumps({'model': 'm', 'messages': [{'role': 'user', 'content': 'x'}]}).encode()),
        ('POST', '/v1/messages', std, json.dumps({'model': 'm', 'max_tokens': 5, 'messages': [{'role': 'assistant', 'content': 'x'}]}).encode()),
        ('POST', '/v1/messages', std, _body('Card please', tools=False)),
        ('POST', '/v1/messages', with_all, _body(messages=q1, model='claude-sonnet-5-5', fallbacks='default')),
        ('POST', '/v1/messages', std, _body(messages=r1, model='claude-sonnet-5-5')),
        ('POST', '/v1/messages', std, _body(messages=bad_id)),
        ('POST', '/v1/messages', std, _body('Is my week on track?')),
        ('POST', '/v1/messages', std, _body('Show me plain text')),
        ('POST', '/v1/messages', std, _body('Something nobody scripted')),
        ('POST', '/v1/messages', std, _body('Is my week on track?', stream=False)),
        ('POST', '/v1/messages', std, _body(question=None, messages=[{'role': 'user', 'content': [{'type': 'text', 'text': 'blocks'}]}])),
    ]


def run_transcript(cls):
    """Runs the transcript on a new stand-in of class `cls`: (the normalized response bytes per request, the records)."""
    stub = cls(json.loads(json.dumps(TRANSCRIPT_SCRIPT)))
    port = stub.start()
    out = []
    try:
        for method, path, headers, body in _transcript_requests():
            r = _request(port, method, path, headers, body)
            head = [h for h in r['head'] if not h.lower().startswith((b'date:', b'server:'))]
            out.append(b'\r\n'.join(head) + b'\r\n\r\n' + r['body'])
    finally:
        stub.stop()
    return out, [dict(x) for x in stub.requests]


def self_test(fpstream=FPSTREAM, use_fpcore=True):
    bad, n = [], [0]

    def case(what, ok, detail=''):
        n[0] += 1
        print('%s  %s%s' % ('ok  ' if ok else 'FAIL', what, (' -- %s' % (detail,))[:900] if not ok and detail != '' else ''), flush=True)
        if not ok:
            bad.append(what)
        return ok

    here = os.path.dirname(os.path.abspath(__file__))
    have_fp = use_fpcore and os.access(fpstream, os.X_OK)
    not_run = [0]   # FPCore reads not made (no reader, or --no-fpcore): the cases judged on them never run, never counted as passed
    why_not = ('asked not to (--no-fpcore)' if not use_fpcore else
               'no fpstream reader at %s (it is built by hand outside the repository; --fpstream names another)' % fpstream)
    if not have_fp:
        _not_run_banner(why_not)

    # 1. Requests without the stream key: byte for byte as before streams
    new_t, new_recs = run_transcript(CoachStub)
    sha = hashlib.sha256(b'\x00'.join(new_t)).hexdigest()
    base = None
    try:
        top = subprocess.run(['git', '-C', here, 'rev-parse', '--show-toplevel'], capture_output=True, text=True, timeout=20).stdout.strip()
        src = subprocess.run(['git', '-C', top, 'show', '%s:tests/tools/coach-stub.py' % BASE_REV], capture_output=True, timeout=20)
        if src.returncode == 0 and top:
            d = tempfile.mkdtemp(prefix='coach-stub-base-')
            p = os.path.join(d, 'coach_stub_base.py')
            with open(p, 'wb') as f:
                f.write(src.stdout)
            import importlib.util
            spec = importlib.util.spec_from_file_location('coach_stub_base', p)
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            base = run_transcript(mod.CoachStub)
    except (OSError, subprocess.SubprocessError):
        base = None
    if base is not None:
        old_t, old_recs = base
        diff = [i for i, (a, b) in enumerate(zip(old_t, new_t)) if a != b]
        case('every request without the stream key is answered byte for byte as %s\'s file answers it (%d requests: preflight, GET, '
             'the errors, a one-shot, a tool turn and its result, an unknown tool id, text turns, the default, "stream": false)' % (BASE_REV, len(new_t)),
             len(old_t) == len(new_t) and not diff, [(i, old_t[i][:300], new_t[i][:300]) for i in diff[:2]])
        same = [i for i, (a, b) in enumerate(zip(old_recs, new_recs)) if any(b.get(x) != y for x, y in a.items() if x != 't')]
        case('and recorded with every field the file before streams recorded, each the same (a tool reads none of the new ones '
             'unless it asks)', len(old_recs) == len(new_recs) and not same, [(old_recs[i], new_recs[i]) for i in same[:2]])
        if BASE_TRANSCRIPT_SHA:
            case('the recorded hash of the transcript still matches %s\'s answers' % BASE_REV,
                 hashlib.sha256(b'\x00'.join(old_t)).hexdigest() == BASE_TRANSCRIPT_SHA, BASE_TRANSCRIPT_SHA)
    elif BASE_TRANSCRIPT_SHA:
        case('git cannot show %s\'s file: the transcript\'s answers hash as recorded (%s)' % (BASE_REV, BASE_TRANSCRIPT_SHA[:12]), sha == BASE_TRANSCRIPT_SHA, sha)
    else:
        case('the file before streams can be read (git show %s) or its transcript hash is recorded' % BASE_REV, False, 'neither')
    by_q = lambda q, sk: next((x for x in new_recs if (x.get('question') or '').startswith(q) and x.get('streamKey') is sk), {})
    rk = next((x for x in new_recs if x.get('beta')), {})
    case('a record names the headers that came (lowercased, sorted), never a value; the key only as a bool', rk.get('headers') == sorted(
        ['host', 'content-type', 'x-api-key', 'anthropic-version', 'anthropic-beta', 'anthropic-dangerous-direct-browser-access', 'content-length'])
         and rk.get('key') is True, rk)
    case('"stream": false is answered as JSON (not streamed), its record saying the body carried a stream key',
         by_q('Is my week', True).get('stream') is False and by_q('Is my week', True).get('ended') == 'sent'
         and by_q('Is my week', False).get('stream') is False, (by_q('Is my week', True), by_q('Is my week', False)))

    # 2. Streams
    sonnet, haiku = 'claude-sonnet-5-5', 'claude-haiku-4-5-20251001'
    words = 'Squat day — keep 2 × 5 at 225 lb, then rest. Strong week 💪 (déjà vu).'
    long_words = '\n\n'.join([words] * 12)
    script = {'turns': [
        {'match': 'stream text', 'final': words, 'stream': {'pace': 0.003, 'chunk': [1, 9]}},
        {'match': 'stream tool', 'text': 'On it — moving the bar.', 'tool': {'name': 'set_exercise_weight', 'input': {'name': 'Bench Press', 'weight': 190, 'unit': 'lb', 'note': 'é ×'}},
         'final': 'Done: Bench Press is 190 lb — from this week on.', 'stream': {'pace': 0.003}},
        {'match': 'stream pings', 'final': 'After a silence.', 'stream': {'pace': 0.002, 'silence': {'after': 3, 'seconds': 0.7, 'ping': 0.2}}},
        {'match': 'stream cut', 'final': words, 'stream': {'pace': 0.002, 'cut': 6}},
        {'match': 'stream error', 'final': words, 'stream': {'pace': 0.002, 'error': {'after': 7, 'type': 'overloaded_error', 'message': 'Overloaded'}}},
        {'match': 'stream fallback', 'final': 'Here is how to brace for a heavy squat, step by step.', 'fallback': {'category': 'cyber'}, 'stream': {'pace': 0.002}},
        {'match': 'stream refusal', 'final': 'Here is the first half and then a decline.', 'refusal': {'category': 'cyber'}, 'stream': {'pace': 0.002}},
        {'match': 'stream max', 'text': 'Writing your programme.', 'tool': {'name': 'update_routine_weeks', 'input': {
            'dayNames': {'Push': 'Upper A', 'Pull': 'Upper B'}, 'weekPlan': ['Push', 'Rest', 'Pull'], 'weeks': [{'wk': 1, 'bName': 'Base'}, {'wk': 2, 'bName': 'Build'}]}},
         'maxTokens': 2, 'final': 'Programme written.', 'stream': {'pace': 0.001}},
        {'match': 'stream slow', 'final': 'One word at a time, slowly, so a client can stop it half way through.', 'stream': {'pace': 0.15, 'chunk': 4}},
        {'match': 'stream hang', 'final': 'never', 'stream': {'hang': 0}},
        {'match': 'no answer', 'final': 'never', 'hang': 1},
        {'match': 'rate limited', 'final': 'After the wait.', 'before': [{'status': 429, 'retryAfter': 1}], 'stream': {'pace': 0.002}},
        {'match': 'hold the end', 'final': 'Every word, then a wait.', 'stream': {'pace': 0.002, 'holdEnd': 0.6, 'holdPing': 0.25}},
        {'match': 'types', 'final': 'Another content type.', 'stream': [{'contentType': 'Text/Event-Stream;charset=UTF-8', 'pace': 0.001},
                                                                         {'contentType': None, 'pace': 0.001}]},
        {'match': 'burst whole', 'final': long_words, 'stream': {'oneChunk': True}},
        {'match': 'burst with a hold', 'final': long_words, 'stream': {'oneChunk': True, 'holdEnd': 0.5, 'holdPing': 10}},
    ]}
    stub = CoachStub(json.loads(json.dumps(script)))
    port = stub.start()
    seen_bounds = {'mid-event': 0, 'mid-utf8': 0}

    def post(question, model=haiku, stream=True, messages=None, **kw):
        return _request(port, body=_body(question, model=model, stream=stream, messages=messages), **kw)

    def note_bounds(r):
        at = b''
        for _t, c in r['chunks'][:-1]:
            at += c
            if not at.endswith(b'\n\n'):
                seen_bounds['mid-event'] += 1
            nxt = r['body'][len(at):len(at) + 1]
            if nxt and (nxt[0] & 0xC0) == 0x80:
                seen_bounds['mid-utf8'] += 1

    def last_rec():
        for _ in range(100):
            if stub.requests and stub.requests[-1].get('ended'):
                break
            time.sleep(0.02)
        return stub.requests[-1], stub.plans.get(len(stub.requests) - 1) or {}

    def fp(r, why):
        """FPCore's answer, or None when it is not to be asked (counted as not run)."""
        if not have_fp:
            not_run[0] += 1
            return None
        return _fpstream(fpstream, r['status'], r['headers'].get('content-type'), [c for _t, c in r['chunks']])

    def judged_complete(label, r, rec, pl):
        evs = read_sse(r['body'])
        names = [x for x, _d in evs]
        mine = assemble(evs)
        meant = pl.get('meant')
        planned = [x for x in pl.get('events') or [] if x != 'ping']
        case('%s: 200, %s, chunked, connection close; read back whole (the final chunk), ended complete' % (label, r['headers'].get('content-type')),
             r['status'] == 200 and r['headers'].get('transfer-encoding') == 'chunked' and r['headers'].get('connection') == 'close'
             and r['end'] == 'framed' and rec.get('ended') == 'complete' and rec.get('stream') is True and rec.get('events') == rec.get('planned')
             and [x for x in names if x != 'ping'] == planned,
             {'status': r['status'], 'headers': r['headers'], 'end': r['end'], 'rec': {x: rec.get(x) for x in ('ended', 'events', 'planned', 'bytes')}, 'names': len(names)})
        case('%s: this file\'s reader reassembles the message the stand-in meant' % label, mine == meant and mine is not None, (mine, meant))
        got = fp(r, label)
        if got is not None:
            body = json.loads(got['body']) if got.get('outcome') == 'message' else None
            case('%s: FPCore\'s reader, fed the chunks as they came (%d), makes the same message (outcome %s)' % (label, len(r['chunks']), got.get('outcome')),
                 body == meant and list(body or {}) == list(meant or {}), {'fpcore': got, 'meant': meant})
        return evs, names, mine, got

    # 2a. a Haiku text reply
    r = post('Please stream text now')
    rec, pl = last_rec()
    note_bounds(r)
    evs, names, mine, got = judged_complete('Haiku text', r, rec, pl)
    head = json.loads(evs[0][1])['message'] if evs else {}
    case('message_start first, with the API\'s keys in its order (container, stop_details, diagnostics) and its usage keys',
         names[:1] == ['message_start'] and list(head) == ['model', 'id', 'type', 'role', 'content', 'container', 'stop_reason', 'stop_sequence',
                                                         'stop_details', 'usage', 'diagnostics']
         and list(head.get('usage') or {}) == ['input_tokens', 'cache_creation_input_tokens', 'cache_read_input_tokens', 'cache_creation', 'output_tokens',
                                               'service_tier', 'inference_geo', 'speed'] and head.get('content') == [], head)
    order = [x for x in names if x != 'content_block_delta']
    case('then content_block_start, a ping, the text deltas, content_block_stop, message_delta, message_stop (R1\'s order)',
         order == ['message_start', 'content_block_start', 'ping', 'content_block_stop', 'message_delta', 'message_stop']
         and names[2] == 'ping' and names.count('content_block_delta') > 5, names)
    md = json.loads([d for x, d in evs if x == 'message_delta'][0]) if 'message_delta' in names else {}
    case('message_delta carries stop_reason, stop_sequence, stop_details, container and the cumulative usage (counts, output_tokens_details, iterations)',
         list(md.get('delta') or {}) == ['stop_reason', 'stop_sequence', 'stop_details', 'container']
         and list(md.get('usage') or {}) == ['input_tokens', 'cache_creation_input_tokens', 'cache_read_input_tokens', 'output_tokens',
                                             'output_tokens_details', 'iterations'] and md['usage']['output_tokens'] == 24, md)
    deltas = [json.loads(d)['delta']['text'] for x, d in evs if x == 'content_block_delta']
    case('the text in small pieces (1 to 9 characters as the knob asks), their join the reply', all(1 <= len(p) <= 9 for p in deltas)
         and ''.join(deltas) == words and rec.get('texts') == len(deltas) and rec.get('reply') == words, deltas)
    pads = [d for x, d in evs if x not in ('ping',) and d.endswith(' }')]
    case('event JSON padded with spaces before its last brace, as the API pads it; a ping as the API writes it',
         bool(pads) and all(d == '{"type": "ping"}' for x, d in evs if x == 'ping'), [d[-24:] for x, d in evs][:6])
    if got is not None:
        case('FPCore saw the words grow (live steps over the chunks, its live text the reply)', (got.get('liveSteps') or 0) >= 3
             and got.get('texts') == [words], {k: got.get(k) for k in ('liveSteps', 'texts', 'firstLiveChunk')})

    # 2b. a Sonnet tool round: thinking (empty, then the signature), text, the tool's input member by member; its result round
    q = 'Please stream tool changes'
    r = post(q, model=sonnet)
    rec, pl = last_rec()
    note_bounds(r)
    evs, names, mine, got = judged_complete('Sonnet tool round', r, rec, pl)
    starts = [json.loads(d)['content_block']['type'] for x, d in evs if x == 'content_block_start']
    th = [json.loads(d)['delta'] for x, d in evs if x == 'content_block_delta' and json.loads(d)['index'] == 0]
    case('on Sonnet a tool round opens with a thinking block as the API sends it: an empty thinking_delta, then a signature_delta',
         starts == ['thinking', 'text', 'tool_use'] and th[:1] == [{'type': 'thinking_delta', 'thinking': ''}] and th[1].get('type') == 'signature_delta'
         and len(th) == 2 and len(th[1].get('signature') or '') > 100, (starts, th[:2]))
    tool_i = starts.index('tool_use') if 'tool_use' in starts else -1
    pj = [(json.loads(d)['delta']['partial_json']) for x, d in evs if x == 'content_block_delta' and json.loads(d)['index'] == tool_i]
    tool_ev = [i for i, (x, d) in enumerate(evs) if x == 'content_block_delta' and json.loads(d)['index'] == tool_i]
    plan_evs = pl.get('events') or []
    case('the tool\'s input: an empty piece first, then pieces whose join is the input as the API spaces it',
         pj[:1] == [''] and ''.join(pj) == '{"name": "Bench Press", "weight": 190, "unit": "lb", "note": "é ×"}' and len(pj) > 5, pj)
    bursts = _member_bursts(stub, len(stub.requests) - 1, tool_i)
    case('each of its four top-level members goes out whole in one burst (the plan waits only before a member\'s first piece)',
         bursts == 4, bursts)
    sig = (mine or {}).get('content', [{}])[0].get('signature')
    tid = next((b.get('id') for b in (mine or {}).get('content', []) if b.get('type') == 'tool_use'), None)
    echo = [{'role': 'user', 'content': q}, {'role': 'assistant', 'content': [{'type': 'thinking', 'thinking': '', 'signature': sig},
                                                                            {'type': 'text', 'text': 'On it — moving the bar.'},
                                                                            {'type': 'tool_use', 'id': tid, 'name': 'set_exercise_weight', 'input': {}}]},
            {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': tid, 'content': '{"ok":true}'}]}]
    r = post(None, model=sonnet, messages=echo)
    rec, pl = last_rec()
    note_bounds(r)
    evs, names, mine, got = judged_complete('its tool_result round', r, rec, pl)
    case('the result round: its closing words, no thinking block; the echoed signature seen unchanged', rec.get('kind') == 'tool_result'
         and rec.get('thinkingEcho') == 'same' and [json.loads(d)['content_block']['type'] for x, d in evs if x == 'content_block_start'] == ['text']
         and (mine or {}).get('content') == [{'type': 'text', 'text': 'Done: Bench Press is 190 lb — from this week on.'}], (rec, mine))
    echo[1]['content'][0]['signature'] = 'changed' + (sig or '')[7:]
    r = post(None, model=sonnet, messages=echo, stream=None)
    case('an echo whose signature changed is the API\'s 400, recorded as changed', r['status'] == 400 and stub.requests[-1].get('thinkingEcho') == 'changed'
         and b'Invalid `signature`' in r['body'], (r['status'], r['body'][:200]))
    empty = [{'role': 'user', 'content': 'x'}, {'role': 'assistant', 'content': [{'type': 'text', 'text': ''}]}, {'role': 'user', 'content': 'y'}]
    r = post(None, messages=empty, stream=None)
    case('an assistant turn with an empty text block is the API\'s 400 (R1 M4)', r['status'] == 400 and b'must be non-empty' in r['body'], r['body'][:200])
    r = post('Please stream tool changes again', model=haiku)
    rec, pl = last_rec()
    case('on Haiku no thinking block, a tool round too', [json.loads(d)['content_block']['type'] for x, d in read_sse(r['body']) if x == 'content_block_start'] == ['text', 'tool_use'],
         [x for x, _d in read_sse(r['body'])][:4])

    # 2c. a silence with pings
    r = post('stream pings please')
    rec, pl = last_rec()
    note_bounds(r)
    evs, names, mine, got = judged_complete('a silence with pings', r, rec, pl)
    gaps = [b[0] - a[0] for a, b in zip(r['chunks'], r['chunks'][1:])]
    case('the silence is there (0.7 s with no word) and its pings in it (at least two more than the one after the first block)',
         names.count('ping') >= 3 and max(gaps or [0]) < 0.45 and r['chunks'][-1][0] - r['chunks'][0][0] >= 0.65, (names.count('ping'), max(gaps or [0])))

    # 2d. the chunk boundaries
    case('chunk boundaries fall anywhere: inside an event (%d) and inside a UTF-8 character (%d), over the streams read so far' % (
        seen_bounds['mid-event'], seen_bounds['mid-utf8']), seen_bounds['mid-event'] > 10 and seen_bounds['mid-utf8'] >= 1, seen_bounds)

    # 2e. a cut
    r = post('stream cut now')
    rec, pl = last_rec()
    evs = read_sse(r['body'])
    case('cut: the connection closed half way through the 6th event, no final chunk (the client reads EOF), recorded cut',
         r['end'] == 'eof' and len(evs) == 5 and not r['body'].endswith(b'\n\n') and rec.get('ended') == 'cut' and rec.get('events') == 5,
         {'end': r['end'], 'events': len(evs), 'rec': {x: rec.get(x) for x in ('ended', 'events', 'bytes')}})
    got = fp(r, 'cut')
    if got is not None:
        case('cut: FPCore reads it as incomplete', got.get('outcome') == 'incomplete', got)

    # 2f. an error event
    r = post('stream error now')
    rec, pl = last_rec()
    evs = read_sse(r['body'])
    ed = json.loads(evs[-1][1]) if evs else {}
    case('error: after the 7th event an error event ({type: error, error: {type, message}}), then the stream ends; recorded error',
         r['end'] == 'framed' and len(evs) == 8 and evs[-1][0] == 'error' and ed == {'type': 'error', 'error': {'type': 'overloaded_error', 'message': 'Overloaded'}}
         and rec.get('ended') == 'error', {'events': [x for x, _d in evs], 'rec': rec.get('ended')})
    got = fp(r, 'error')
    if got is not None:
        case('error: FPCore hands it on as the API\'s error under 529, the event\'s data as the body', got.get('outcome') == 'apiError' and got.get('status') == 529
             and json.loads(got.get('body') or 'null') == ed, got)

    # 2g. a fallback after output, then its unstreamed twin
    r = post('stream fallback please', model=sonnet)
    rec, pl = last_rec()
    evs = read_sse(r['body'])
    starts = [json.loads(d)['content_block'] for x, d in evs if x == 'content_block_start']
    case('fallback: text, then the fallback block (whole in its start: from, to, trigger), then the rest; the message relabelled',
         [b['type'] for b in starts] == ['text', 'fallback', 'text'] and starts[1] == {'type': 'fallback', 'from': {'model': sonnet}, 'to': {'model': FALLBACK_MODEL},
                                                                                        'trigger': {'type': 'refusal', 'category': 'cyber'}}
         and (pl.get('meant') or {}).get('model') == FALLBACK_MODEL and rec.get('ended') == 'complete', starts)
    got = fp(r, 'fallback')
    if got is not None:
        case('fallback: FPCore decides on a re-issue without the stream key (D3), early', got.get('outcome') == 'reissue' and got.get('earlyAtChunk', -1) >= 0, got)
    r = post('stream fallback please', model=sonnet, stream=None)
    twin = json.loads(r['body'] or b'{}')
    case('fallback\'s twin (no stream key): the fallback block first, then the whole reply, under the fallback model',
         r['status'] == 200 and twin.get('model') == FALLBACK_MODEL and [b['type'] for b in twin.get('content') or []] == ['fallback', 'text']
         and twin['content'][1]['text'] == 'Here is how to brace for a heavy squat, step by step.', twin)

    # 2h. a refusal after output, and its twin
    r = post('stream refusal please', model=sonnet)
    rec, pl = last_rec()
    evs = read_sse(r['body'])
    md = json.loads([d for x, d in evs if x == 'message_delta'][0]) if any(x == 'message_delta' for x, _d in evs) else {}
    rw = 'Here is the first half and then a decline.'
    case('refusal: half the words, then message_delta stop_reason refusal with stop_details', md.get('delta', {}).get('stop_reason') == 'refusal'
         and (md['delta'].get('stop_details') or {}).get('category') == 'cyber' and (assemble(evs) or {}).get('content') == [{'type': 'text', 'text': rw[:len(rw) // 2]}], md)
    got = fp(r, 'refusal')
    if got is not None:
        case('refusal after output: FPCore decides on a re-issue (D3)', got.get('outcome') == 'reissue', got)
    r = post('stream refusal please', model=sonnet, stream=None)
    twin = json.loads(r['body'] or b'{}')
    case('refusal\'s twin: content [], stop_reason refusal, stop_details', twin.get('content') == [] and twin.get('stop_reason') == 'refusal'
         and (twin.get('stop_details') or {}).get('type') == 'refusal', twin)

    # 2i. max_tokens inside a tool input, streamed as the API does it, and its twin
    r = post('stream max tokens', model=sonnet)
    rec, pl = last_rec()
    evs = read_sse(r['body'])
    names = [x for x, _d in evs]
    starts = [json.loads(d)['content_block']['type'] for x, d in evs if x == 'content_block_start']
    ti = starts.index('tool_use')
    stops = [json.loads(d)['index'] for x, d in evs if x == 'content_block_stop']
    buf = ''.join(json.loads(d)['delta']['partial_json'] for x, d in evs if x == 'content_block_delta' and json.loads(d)['index'] == ti)
    md = json.loads([d for x, d in evs if x == 'message_delta'][0])
    case('max_tokens: the tool\'s deltas carry its first two members whole and no closing brace, then a ping, message_delta max_tokens, '
         'message_stop, and NO content_block_stop for the open block (R1\'s real shape)',
         buf == '{"dayNames": {"Push":"Upper A","Pull":"Upper B"}, "weekPlan": ["Push","Rest","Pull"]' and ti not in stops and stops == list(range(ti))
         and names[-3:] == ['ping', 'message_delta', 'message_stop'] and md['delta']['stop_reason'] == 'max_tokens' and rec.get('ended') == 'complete',
         {'buf': buf, 'stops': stops, 'tail': names[-4:]})
    mine = assemble(evs, close_open=True)
    case('max_tokens: closing the open block at message_stop (F-A) gives the input the stand-in meant: the whole members',
         mine == pl.get('meant') and mine['content'][ti]['input'] == {'dayNames': {'Push': 'Upper A', 'Pull': 'Upper B'}, 'weekPlan': ['Push', 'Rest', 'Pull']}
         and assemble(evs) is None, (mine, pl.get('meant')))
    got = fp(r, 'max')
    if got is not None:
        body = json.loads(got['body']) if got.get('outcome') == 'message' else None
        case('max_tokens: FPCore\'s reader, fed the chunks as they came (%d), closes the open block at message_stop (F-A) and makes '
             'the message the stand-in meant (outcome %s)' % (len(r['chunks']), got.get('outcome')),
             body == pl.get('meant') and list(body or {}) == list(pl.get('meant') or {}), {'fpcore': got, 'meant': pl.get('meant')})
    r = post('stream max tokens', model=sonnet, stream=None)
    twin = json.loads(r['body'] or b'{}')
    tw = [b for b in twin.get('content') or [] if b.get('type') == 'tool_use']
    case('max_tokens\'s twin (no stream key): stop_reason max_tokens, the tool_use with its first two members only, the object closed (M5)',
         twin.get('stop_reason') == 'max_tokens' and tw and tw[0]['input'] == mine['content'][ti]['input'], twin)

    # 2j. the client closes mid-stream (Stop): seen within a poll, the bytes stop
    r = post('stream slow please', close_after_events=4)
    rec, pl = last_rec()
    lag = (rec.get('closedAt') or 0) - (r.get('closedAt') or 0)
    case('the client closes after 4 events: the stand-in sees it within 0.3 s (closedAt), writes nothing more, recorded client-closed',
         r['end'] == 'closed' and rec.get('ended') == 'client-closed' and rec.get('closedAt') and -0.05 <= lag < 0.3
         and rec.get('events', 99) <= 5 and rec.get('planned', 0) > 10, {'lag': round(lag, 3), 'rec': {x: rec.get(x) for x in ('ended', 'events', 'planned', 'closedAt')}})
    # 2k. a hang after the headers, and one before any byte
    r = post('stream hang please', close_after_headers=0.5)
    rec, pl = last_rec()
    lag = (rec.get('closedAt') or 0) - (r.get('closedAt') or 0)
    case('hang 0: the headers, then nothing (no ping) until the client closes, seen within 0.3 s', r['status'] == 200 and r['end'] == 'timeout' and not r['chunks']
         and rec.get('ended') == 'client-closed' and -0.05 <= lag < 0.3, {'end': r['end'], 'lag': round(lag, 3), 'ended': rec.get('ended')})
    r = post('no answer please', close_after_s=0.5)
    rec, pl = last_rec()
    lag = (rec.get('closedAt') or 0) - (r.get('closedAt') or 0)
    case('hang (turn): no status line at all until the client closes, seen within 0.3 s', r['status'] is None and r['end'] == 'timeout'
         and rec.get('ended') == 'client-closed' and -0.05 <= lag < 0.3, {'end': r['end'], 'lag': round(lag, 3), 'ended': rec.get('ended')})
    r = post('no answer please, again', stream=None)
    case('hang 1 holds only the turn\'s first request: the next is answered', r['status'] == 200 and stub.requests[-1].get('ended') == 'sent', r['status'])
    # 2l. a 429 with retry-after before any stream, then the stream
    r1 = post('rate limited stream')
    r2 = post('rate limited stream')
    rec, pl = last_rec()
    case('before: the first request a 429 (rate_limit_error, retry-after 1) as JSON, the next streamed', r1['status'] == 429 and r1['headers'].get('retry-after') == '1'
         and json.loads(r1['body'])['error']['type'] == 'rate_limit_error' and r2['status'] == 200 and rec.get('stream') is True
         and rec.get('ended') == 'complete', (r1['status'], r1['headers'], r2['status']))
    # 2m. other content types (the list form: one per request)
    for ct in ('Text/Event-Stream;charset=UTF-8', None):
        r = post('other types please')
        rec, pl = last_rec()
        case('contentType %r: sent as asked, the stream unchanged' % ct, r['headers'].get('content-type') == ct and assemble(read_sse(r['body'])) == pl.get('meant'),
             r['headers'])
        got = fp(r, 'types')
        if got is not None:
            case('contentType %r: FPCore still reads it as a stream (responseKind: anything but JSON)' % ct, got.get('outcome') == 'message', got)
    # 2m'. holdEnd: every word out, then the hold, then the end
    r = post('hold the end please')
    rec, pl = last_rec()
    evs = read_sse(r['body'])
    times, at = [], b''
    for t_, c_ in r['chunks']:
        at += c_
        times.append((t_, at.count(b'\n\n')))
    stop_i = [i for i, (x, _d) in enumerate(evs) if x == 'content_block_stop'][-1]
    md_i = [i for i, (x, _d) in enumerate(evs) if x == 'message_delta'][0]
    t_stop = next(t_ for t_, k_ in times if k_ > stop_i)
    t_md = next(t_ for t_, k_ in times if k_ > md_i)
    case('holdEnd: every word out, then %.2f s before message_delta (pings in it), then the end; heldAt recorded' % (t_md - t_stop),
         t_md - t_stop >= 0.55 and [x for x, _d in evs[stop_i + 1:md_i]].count('ping') >= 2 and rec.get('heldAt')
         and assemble(evs) == pl.get('meant') and rec.get('ended') == 'complete', [x for x, _d in evs[stop_i:]])
    # 2n. a one-shot and the default reply stream too when asked (the page never asks)
    r = _request(port, body=_body('Card', tools=False, stream=True))
    rec, pl = last_rec()
    case('a one-shot asked with the stream key streams its JSON text', rec.get('kind') == 'one-shot' and assemble(read_sse(r['body'])) == pl.get('meant')
         and pl['meant']['content'][0]['text'] == ONE_SHOT, rec)
    # 2o'. oneChunk: every event up to the last block's stop in one HTTP chunk, the end in the same chunk or after the hold
    r = post('burst whole please')
    rec, pl = last_rec()
    case('oneChunk: the whole stream in one HTTP chunk, the message the one meant', len(r['chunks']) == 1 and rec.get('ended') == 'complete'
         and assemble(read_sse(r['body'])) == pl.get('meant'),
         {'chunks': len(r['chunks']), 'rec': {x: rec.get(x) for x in ('ended', 'events', 'planned', 'texts', 'firstTextAt', 'lastTextAt')}})
    r = post('burst with a hold please')
    rec, pl = last_rec()
    case('oneChunk with holdEnd: every word in the first chunk, message_delta and message_stop in a second at least 0.5 s later; heldAt recorded',
         len(r['chunks']) == 2 and b'message_delta' not in r['chunks'][0][1] and r['chunks'][1][0] - r['chunks'][0][0] >= 0.5 and rec.get('heldAt'),
         {'chunks': [(round(t_, 3), len(c_)) for t_, c_ in r['chunks']][:6], 'rec': {x: rec.get(x) for x in ('ended', 'heldAt', 'firstTextAt', 'lastTextAt')}})
    stub.key_check = 'sk-ant-stub-self-test'
    post('Please stream text now', stream=None)
    km = stub.requests[-1].get('keyMatches')
    stub.key_check = 'another'
    post('Please stream text now', stream=None)
    case('key_check: a record says whether the key that came is the one expected (a bool), never the key', km is True
         and stub.requests[-1].get('keyMatches') is False, stub.requests[-2:])
    stub.key_check = None
    leaked = [i for i, x in enumerate(stub.requests) if 'sk-ant-stub-self-test' in json.dumps(x)]
    case('no record of the %d requests holds the key that came (only key: true)' % len(stub.requests), not leaked
         and all(x.get('key') is True for x in stub.requests), leaked)
    stub.stop()
    case('stop() ends the stand-in (no thread left serving)', stub.server is None, None)
    # 2o. a hang is let go when the stand-in stops
    s2 = CoachStub({'turns': [{'match': 'h', 'final': 'x', 'stream': {'hang': 0}}]})
    p2 = s2.start()
    holder = {}
    t = threading.Thread(target=lambda: holder.update(r=_request(p2, body=_body('h', stream=True), timeout=5)), daemon=True)
    t.start()
    time.sleep(0.4)
    t0 = time.time()
    s2.stop()
    t.join(6)
    case('a hanging stream is let go when the stand-in stops (stub-stopped, the client reads the end at once)', s2.requests and s2.requests[-1].get('ended') == 'stub-stopped'
         and (holder.get('r') or {}).get('end') in ('eof', 'framed') and time.time() - t0 < 2, (s2.requests[-1:], (holder.get('r') or {}).get('end')))
    if not have_fp:
        _not_run_banner(why_not, not_run[0])
    if bad:
        print('coach-stub self-test: %d of %d cases wrong%s' % (len(bad), n[0], '' if have_fp else
                                                               '; the FPCore half NOT RUN (%d reads not made)' % not_run[0]))
        return 1
    if not have_fp:
        print('coach-stub self-test: %d cases as expected, the stand-in\'s own half only; the FPCore half NOT RUN (%d FPCore reads '
              'not made, no case judged on them run or counted as passed): exit 3' % (n[0], not_run[0]))
        return 3
    print('coach-stub self-test: %d cases, every one as expected (the FPCore half run: fpstream at %s)' % (n[0], fpstream))
    return 0


def _not_run_banner(why, count=None):
    """The line that cannot be missed when the FPCore half does not run, at the start and again at the end."""
    print('#' * 100)
    print('## COACH-STUB SELF-TEST: THE FPCORE HALF IS NOT RUN: %s.' % why)
    print('## %s (the streamed shapes reassembled by FPCore itself) are NOT MADE: no case judged on them runs or counts as passed;'
          % ('Its FPCore reads' if count is None else 'All %d of its FPCore reads' % count))
    print('## the exit is 3 when everything else passes. Build fpstream by hand and run the self-test again for the whole check.')
    print('#' * 100, flush=True)


def _member_bursts(stub, index, tool_i):
    """How many bursts the tool block's input goes out in after its empty first piece (a burst: the delta the plan
    waits before; the rest of a member's pieces follow at once)."""
    full = (stub.plans.get(index) or {}).get('full') or []
    tool = [w for name, data, w in full if name == 'content_block_delta' and ('"index":%d,' % tool_i).encode() in data]
    return sum(1 for w in tool[1:] if w)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--port', type=int, default=0)
    ap.add_argument('--script', default='')
    ap.add_argument('--self-test', action='store_true')
    ap.add_argument('--fpstream', default=os.environ.get('FPSTREAM') or FPSTREAM)
    ap.add_argument('--no-fpcore', action='store_true')
    o = ap.parse_args()
    if o.self_test:
        return self_test(o.fpstream, not o.no_fpcore)
    script = json.load(open(o.script)) if o.script else {}
    stub = CoachStub(script, port=o.port)
    stub.echo = lambda rec: print(json.dumps(rec), flush=True)
    port = stub.start()
    print('listening %d' % port, flush=True)
    try:
        while True:
            time.sleep(3600)
    except KeyboardInterrupt:
        stub.stop()


if __name__ == '__main__':
    sys.exit(main())
