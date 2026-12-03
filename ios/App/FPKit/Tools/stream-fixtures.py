#!/usr/bin/env python3
"""Build 63's stream fixtures: Tests/FPCoreTests/Fixtures/stream/*.json.

Usage (from the repository root): python3 ios/App/FPKit/Tools/stream-fixtures.py [--check]

Each fixture is one response of the Messages API as the native stream transport reads it (wire-rules section L, F01-F52,
and F53; DESIGN section 8's F-A rows F54-F61; DESIGN section 3's six content-type rows), built only from the shapes the
docs and the SDKs document (the bases: the streaming guide's text, tool-use and cumulative-usage samples, the
extended-thinking guide's thinking sample, the refusals and fallback guide's refusal and fallback shapes, the streaming
guide's error event) and, for F54-F61, the shape the owner's recording run showed (recorded-13). No API was called.

A fixture holds:
  about, cite            what it is and where its shape comes from
  status, contentType    the response's status and content type (null: none)
  sse | sseBase64 | body the response body: SSE text, base64 bytes (invalid UTF-8), or a whole body
  outcome                message | asIs | apiError | reissue | incomplete | pending
  message                outcome message: the non-streamed answer's JSON the stream must give (compared as values)
  inputs                 the raw text of each tool input in block order (key order and number spelling kept)
  headers                asIs: the response's other headers (the transport's tests reuse the fixture)
  errorStatus, errorBody outcome apiError: the status the error event stands for, and its body (the event's data)
  reissue                outcome reissue: fallback-after-output | refusal-after-output (DESIGN D3)
  prefix                 outcome pending: the bytes fed before the attempt is cancelled (F52)
  texts                  the live text at the end (or at the decision)
  chunks                 (recorded-* only) the sizes the bytes came in
The recorded-* fixtures are Tools/stream-recorded.py's (the owner's R1 run, sanitized): this tool never writes them, and
--check holds each to the SHA-256 pinned in RECORDED (core-5: a hand edit of a recorded stream and its expected message,
or one gone or added, fails the check; a new recording updates RECORDED in the same commit).
FPCoreTests' StreamFixtureTests feeds every fixture whole, a byte at a time, split at every single point and in random
chunkings, and holds each to its outcome. --check exits 1 when a committed file differs from what this writes.
"""
import base64
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'Tests', 'FPCoreTests', 'Fixtures', 'stream')

SONNET = 'claude-sonnet-5-5'
SONNET5 = 'claude-sonnet-5'
HAIKU = 'claude-haiku-4-5-20251001'
MSG_ID = 'msg_1nZdL29xx5MUA1yADyHTEsnR8uuvGzszyY'
SIG = 'EqQBCgIYAhIM1gbcDa9GJwZA2b3hGgxBdjrkzLoky3dl1pkiMOYds'


def dumps(o):
    return json.dumps(o, ensure_ascii=False)


def ev(name, o, nl='\n'):
    return 'event: ' + name + nl + 'data: ' + dumps(o) + nl + nl


def start(model=SONNET, usage=None, **extra):
    m = {'id': MSG_ID, 'type': 'message', 'role': 'assistant', 'content': [], 'model': model,
         'stop_reason': None, 'stop_sequence': None, 'usage': usage or {'input_tokens': 25, 'output_tokens': 1}}
    m.update(extra)
    return {'type': 'message_start', 'message': m}


def block(i, b):
    return {'type': 'content_block_start', 'index': i, 'content_block': b}


def delta(i, d):
    return {'type': 'content_block_delta', 'index': i, 'delta': d}


def text(i, t):
    return delta(i, {'type': 'text_delta', 'text': t})


def stop(i):
    return {'type': 'content_block_stop', 'index': i}


def mdelta(reason, usage=None, seq=None, **delta_extra):
    d = {'stop_reason': reason, 'stop_sequence': seq}
    d.update(delta_extra)
    o = {'type': 'message_delta', 'delta': d}
    if usage is not False:
        o['usage'] = usage or {'output_tokens': 15}
    return o


PING = {'type': 'ping'}
MSTOP = {'type': 'message_stop'}


def sse(*events, nl='\n'):
    return ''.join(ev(e['type'], e, nl) for e in events)


def message(content, reason='end_turn', model=SONNET, usage=None, seq=None, **extra):
    m = {'id': MSG_ID, 'type': 'message', 'role': 'assistant', 'content': content, 'model': model,
         'stop_reason': reason, 'stop_sequence': seq, 'usage': usage or {'input_tokens': 25, 'output_tokens': 15}}
    m.update(extra)
    return m


def T(t):
    return {'type': 'text', 'text': t}


FIX = {}

# The five recorded fixtures as committed (stream-recorded.py's output): name -> SHA-256 of the file's bytes.
RECORDED = {
    'recorded-01-chat-text': '1719ced86367af93754dc9576677023c6866da2851c04dff6b9d3644a0212c7c',
    'recorded-02-chat-tool': '02777a78833c808029811df7cdcfd1fdc16691a9104ba0a21dd112953e03f2fb',
    'recorded-04-chat-edit': '0a002fbef7833fd49e038e7ee856fb6aed883013cbb482d6a35d74afa52e6239',
    'recorded-09-intake': 'a40ae26d11abc3a1272e58378eb512f8b888f20781a384d350429edf7960ee6e',
    'recorded-13-cut-in-tool': '6fe1a87fb722517ad18d90f55c0bbea3bd01125d40097511c0e0cd8ee6c10159',
}


def fixture(name, about, cite, outcome, sse_text=None, status=200, content_type='text/event-stream', **kw):
    f = {'about': about, 'cite': cite, 'status': status, 'contentType': content_type}
    if sse_text is not None:
        f['sse'] = sse_text
    f['outcome'] = outcome
    f.update(kw)
    FIX[name] = f


# ── Framing ──────────────────────────────────────────────────────────────────────────────────────────────────────────
basic = [start(), PING, block(0, T('')), text(0, 'Hello'), text(0, '!'), stop(0), mdelta('end_turn'), MSTOP]
basic_msg = message([T('Hello!')])
fixture('F01-basic-text', 'basic text with a ping between start and the first delta; usage start {input 25, output 1}, '
        'delta {output 15} -> output 15', 'L-str:566-590', 'message', sse(*basic), message=basic_msg, texts=['Hello!'])
fixture('F02-crlf', 'F01 with CRLF line ends', 'TS-sse:283-304', 'message', sse(*basic, nl='\r\n'), message=basic_msg,
        texts=['Hello!'])
fixture('F03-lone-cr', 'F01 with lone CR line ends', 'TS-sse:283-304', 'message', sse(*basic, nl='\r'), message=basic_msg,
        texts=['Hello!'])
fixture('F04-no-space', 'data: and event: with no space after the colon', 'TS-sse:269, PY-sse:421', 'message',
        sse(*basic).replace('event: ', 'event:').replace('data: ', 'data:'), message=basic_msg, texts=['Hello!'])
fixture('F05-bom', 'a byte order mark first', 'TS-sse:248', 'message', '﻿' + sse(*basic), message=basic_msg,
        texts=['Hello!'])
fixture('F06-comments', 'comment lines (": keep-alive") and id: and retry: lines interleaved: ignored', 'TS-sse:264-267',
        'message', ': keep-alive\n' + sse(*basic[:3]) + 'id: 7\nretry: 3000\n: comment\n\n' + sse(*basic[3:]),
        message=basic_msg, texts=['Hello!'])
split = ('event: content_block_delta\ndata: {"type": "content_block_delta", "index": 0,\n'
         'data: "delta": {"type": "text_delta", "text": "Hello"}}\n\n')
fixture('F07-multiline-data', 'one event\'s JSON split over two data: lines at a token boundary: joined with "\\n"',
        'TS-sse:254, PY-sse:401', 'message', sse(*basic[:3]) + split + sse(*basic[4:]), message=basic_msg, texts=['Hello!'])
multi = [start(), block(0, T('')), text(0, 'A 5 — rep set: 3 × 5 at 102.5 kg'), text(0, ' \U0001F4AA'), stop(0),
         mdelta('end_turn'), MSTOP]
fixture('F08-multibyte', 'multibyte characters ("—" U+2014, "×" U+00D7, an emoji) and CRLF: every chunk '
        'boundary, inside a character and between a CR and its LF, gives the same message', 'L-think:837-895; TS-sse:240,278',
        'message', sse(*multi, nl='\r\n'), message=message([T('A 5 — rep set: 3 × 5 at 102.5 kg \U0001F4AA')]),
        texts=['A 5 — rep set: 3 × 5 at 102.5 kg \U0001F4AA'])
fixture('F09-last-stop-no-blank', 'the final message_stop without the trailing blank line: accepted', 'wire-rules B7',
        'message', sse(*basic)[:-1], message=basic_msg, texts=['Hello!'])
fixture('F09b-last-stop-no-line-end', 'the final message_stop with no line end at all: accepted', 'wire-rules B7',
        'message', sse(*basic)[:-2], message=basic_msg, texts=['Hello!'])
fixture('F10-last-block-stop-no-blank', 'a content_block_stop with no trailing blank line ends the stream: incomplete',
        'wire-rules B7, F1', 'incomplete', sse(*basic[:5]) + ev('content_block_stop', stop(0))[:-1], texts=['Hello!'])
bad = sse(*basic[:3]).encode() + b'event: content_block_delta\ndata: {"type": "content_block_delta", "index": 0, ' \
    b'"delta": {"type": "text_delta", "text": "Hel\xc3\x28lo"}}\n\n' + sse(*basic[5:]).encode()
FIX['F11-invalid-utf8'] = {'about': 'invalid UTF-8 inside a text delta: a protocol error (never U+FFFD)',
                           'cite': 'wire-rules B1', 'status': 200, 'contentType': 'text/event-stream',
                           'sseBase64': base64.b64encode(bad).decode(), 'outcome': 'incomplete'}

# ── State machine ────────────────────────────────────────────────────────────────────────────────────────────────────
fixture('F12-eof-after-block', 'EOF after content_block_stop (no message_delta, no message_stop)', 'wire-rules F1, F3',
        'incomplete', sse(*basic[:6]), texts=['Hello!'])
fixture('F13-eof-in-block', 'EOF inside an open block', 'wire-rules F1, F3', 'incomplete', sse(*basic[:4]), texts=['Hello'])
fixture('F14-second-start', 'a second message_start', 'TS-beta:684-687', 'incomplete', sse(*basic[:4], start(), *basic[4:]),
        texts=['Hello'])
fixture('F15-delta-unstarted', 'a delta for an index never started', 'wire-rules C5', 'incomplete',
        sse(*basic[:4], text(1, 'x'), *basic[4:]), texts=['Hello'])
fixture('F16-start-out-of-order', 'content_block_start with index != count', 'wire-rules C4', 'incomplete',
        sse(start(), block(1, T('')), text(1, 'Hi'), stop(1), mdelta('end_turn'), MSTOP))
fixture('F17-unknown-event', 'an unknown event between blocks: ignored', 'L-str:350-352; TS-beta:836-837', 'message',
        sse(*basic[:6], {'type': 'future_event', 'note': 'x'}, *basic[6:]), message=basic_msg, texts=['Hello!'])
fut = {'type': 'future_block', 'payload': {'a': 1, 'b': [True, None]}}
fixture('F18-unknown-block', 'an unknown block type with an unknown delta: the block kept as it started, the delta ignored '
        '(the page drops the block)', 'wire-rules D6', 'message',
        sse(start(), block(0, fut), delta(0, {'type': 'future_delta', 'x': 1}), stop(0), block(1, T('')), text(1, 'Done.'),
            stop(1), mdelta('end_turn'), MSTOP),
        message=message([fut, T('Done.')]), texts=['Done.'])
fixture('F19-unknown-delta', 'an unknown delta type on a text block: ignored', 'wire-rules C5, D7', 'message',
        sse(*basic[:4], delta(0, {'type': 'future_delta', 'text': 'NOT THIS'}), *basic[4:]), message=basic_msg,
        texts=['Hello!'])
fixture('F20-two-message-deltas', 'two message_delta events (output 10, then end_turn + output 20): the last wins',
        'L-str:330', 'message',
        sse(*basic[:6], {'type': 'message_delta', 'delta': {}, 'usage': {'output_tokens': 10}},
            mdelta('end_turn', {'output_tokens': 20}), MSTOP),
        message=message([T('Hello!')], usage={'input_tokens': 25, 'output_tokens': 20}), texts=['Hello!'])
u0 = {'input_tokens': 2679, 'cache_creation_input_tokens': 0, 'cache_read_input_tokens': 0, 'output_tokens': 3,
      'service_tier': 'standard'}
u1 = {'input_tokens': 10682, 'cache_creation_input_tokens': 0, 'cache_read_input_tokens': 0, 'output_tokens': 510,
      'server_tool_use': {'web_search_requests': 1}}
fixture('F21-cumulative-usage', 'cumulative usage: message_delta\'s input 10682 replaces message_start\'s 2679 (never '
        '13361); keys only message_start carries survive', 'L-str:1434, 1508; TS-beta:714-742', 'message',
        sse(start(usage=u0), block(0, T('')), text(0, 'Found it.'), stop(0), mdelta('end_turn', u1), MSTOP),
        message=message([T('Found it.')], usage=dict(u1, service_tier='standard')), texts=['Found it.'])
fixture('F22-delta-no-usage', 'a message_delta with no usage: message_start\'s usage stays', 'L-think:871', 'message',
        sse(start(usage={'input_tokens': 30, 'output_tokens': 1}), block(0, T('')), text(0, 'Ok.'), stop(0),
            mdelta('end_turn', False), MSTOP),
        message=message([T('Ok.')], usage={'input_tokens': 30, 'output_tokens': 1}), texts=['Ok.'])

# ── Blocks ───────────────────────────────────────────────────────────────────────────────────────────────────────────
TH0 = {'type': 'thinking', 'thinking': '', 'signature': ''}
fixture('F23-thinking-omitted', 'thinking under display omitted: an empty thinking_delta, then a signature_delta: kept '
        'byte for byte, never live', 'L-think:878-895; L-str:388', 'message',
        sse(start(), block(0, TH0), delta(0, {'type': 'thinking_delta', 'thinking': ''}),
            delta(0, {'type': 'signature_delta', 'signature': SIG}), stop(0), block(1, T('')), text(1, 'Bench went up.'),
            stop(1), mdelta('end_turn'), MSTOP),
        message=message([{'type': 'thinking', 'thinking': '', 'signature': SIG}, T('Bench went up.')]),
        texts=['Bench went up.'])
fixture('F24-thinking-summarized', 'summarized thinking in several deltas: their exact concatenation', 'L-api:4431',
        'message',
        sse(start(), block(0, TH0), delta(0, {'type': 'thinking_delta', 'thinking': 'Let me look at '}),
            delta(0, {'type': 'thinking_delta', 'thinking': 'the last 3 × 5 — '}),
            delta(0, {'type': 'thinking_delta', 'thinking': '"heavy" day.\n'}),
            delta(0, {'type': 'signature_delta', 'signature': 'first'}), delta(0, {'type': 'signature_delta', 'signature': SIG}),
            stop(0), block(1, T('')), text(1, 'Go up.'), stop(1), mdelta('end_turn'), MSTOP),
        message=message([{'type': 'thinking', 'thinking': 'Let me look at the last 3 × 5 — "heavy" day.\n',
                          'signature': SIG}, T('Go up.')]), texts=['Go up.'])
fixture('F25-thinking-unsigned', 'a thinking block stopped with no signature: incomplete', 'wire-rules D2', 'incomplete',
        sse(start(), block(0, TH0), delta(0, {'type': 'thinking_delta', 'thinking': 'x'}), stop(0), block(1, T('')),
            text(1, 'Hi.'), stop(1), mdelta('end_turn'), MSTOP), texts=['Hi.'])
RED = {'type': 'redacted_thinking', 'data': 'EmwKAhgBEgy3va3pzix/LafPsn4aDFIT2Xlxh0L5L8rLVyIwxtE3rAFBa8cr3qpPkNRj2YfWXGmKDxH4mPnZ5sQ7vB5URj'}
fixture('F26-redacted-thinking', 'a redacted_thinking block whole between thinking and text: kept as it started',
        'L-str:329; wire-rules D3', 'message',
        sse(start(), block(0, TH0), delta(0, {'type': 'signature_delta', 'signature': SIG}), stop(0), block(1, RED), stop(1),
            block(2, T('')), text(2, 'Done.'), stop(2), mdelta('end_turn'), MSTOP),
        message=message([{'type': 'thinking', 'thinking': '', 'signature': SIG}, RED, T('Done.')]), texts=['Done.'])
TOOL = {'type': 'tool_use', 'id': 'toolu_01T1x1fJ34qAmk2tNTrN7Up6', 'name': 'get_weather', 'input': {}}


def pj(i, s):
    return delta(i, {'type': 'input_json_delta', 'partial_json': s})


weather_parts = ['', '{"location":', ' "San Fra', 'ncisco, CA"', ', "unit": "fah', 'renheit"}']
weather_raw = ''.join(weather_parts)
fixture('F27-tool-use', 'tool_use: partial_json "" then pieces: the input object, its raw text spliced (key order kept)',
        'L-str:961-981', 'message',
        sse(start(), block(0, T('')), text(0, 'Okay, checking.'), stop(0), block(1, TOOL), *[pj(1, p) for p in weather_parts],
            stop(1), mdelta('tool_use', {'output_tokens': 89}), MSTOP),
        message=message([T('Okay, checking.'), dict(TOOL, input={'location': 'San Francisco, CA', 'unit': 'fahrenheit'})],
                        'tool_use', usage={'input_tokens': 25, 'output_tokens': 89}),
        inputs=[weather_raw], texts=['Okay, checking.'])
fixture('F28-tool-no-deltas', 'tool_use with no deltas: input {} (the block\'s own)', 'TS-beta:819-833', 'message',
        sse(start(), block(0, TOOL), stop(0), mdelta('tool_use'), MSTOP),
        message=message([TOOL], 'tool_use'), inputs=['{}'])
fixture('F28b-tool-empty-buffer', 'tool_use whose only delta is "": input {}', 'L-str:964', 'message',
        sse(start(), block(0, TOOL), pj(0, ''), stop(0), mdelta('tool_use'), MSTOP),
        message=message([TOOL], 'tool_use'), inputs=['{}'])
TOOL2 = {'type': 'tool_use', 'id': 'toolu_02', 'name': 'log_run', 'input': {}}
fixture('F29-parallel-tools', 'two tool_use blocks in a row (parallel calls): both', 'L-str:908-987', 'message',
        sse(start(), block(0, TOOL), pj(0, '{"location": "Paris"}'), stop(0), block(1, TOOL2), pj(1, '{"distance": 5'),
            pj(1, ', "date": "2026-11-20"}'), stop(1), mdelta('tool_use'), MSTOP),
        message=message([dict(TOOL, input={'location': 'Paris'}), dict(TOOL2, input={'distance': 5, 'date': '2026-11-20'})],
                        'tool_use'),
        inputs=['{"location": "Paris"}', '{"distance": 5, "date": "2026-11-20"}'])
fixture('F30-tool-invalid', 'a tool buffer that does not parse, stop_reason tool_use: incomplete (never {})',
        'wire-rules D4', 'incomplete',
        sse(start(), block(0, TOOL), pj(0, '{"location": "Par'), stop(0), mdelta('tool_use'), MSTOP))
RW = {'type': 'tool_use', 'id': 'toolu_03', 'name': 'update_routine_weeks', 'input': {}}
fixture('F31-max-tokens-in-tool', 'max_tokens inside a tool_use, buffer {"week": 3: repaired to {"week": 3}',
        'wire-rules G9; L-stop:886-887', 'message',
        sse(start(), block(0, T('')), text(0, 'Writing it.'), stop(0), block(1, RW), pj(1, '{"week": 3'), stop(1),
            mdelta('max_tokens', {'output_tokens': 16384}), MSTOP),
        message=message([T('Writing it.'), dict(RW, input={'week': 3})], 'max_tokens',
                        usage={'input_tokens': 25, 'output_tokens': 16384}),
        inputs=['{"week": 3}'], texts=['Writing it.'])
fixture('F31b-max-tokens-cut-string', 'max_tokens inside a tool input string: the cut member dropped, the rest closed',
        'wire-rules G9 (jiter partial mode)', 'message',
        sse(start(), block(0, RW), pj(0, '{"week": 3, "weeks": [{"wk": 1, "bName": "Base'), stop(0),
            mdelta('max_tokens'), MSTOP),
        message=message([dict(RW, input={'week': 3, 'weeks': [{'wk': 1}]})], 'max_tokens'),
        inputs=['{"week": 3, "weeks": [{"wk": 1}]}'])
odd = '{"weight": 102.5, "rpe": 0.1, "big": 1e2, "zero": -0, "id": 9007199254740993, "name": "Café", ' \
      '"accent": "\\u00e9", "path": "a\\/b", "z": 1, "a": 2}'
fixture('F32-numbers-and-escapes', 'numbers and escapes in a tool input (102.5, 0.1, 1e2, -0, 9007199254740993, "é", '
        '"\\u00e9", "\\/"): spliced as written, so JSON.parse reads what the non-streamed text gives (values and key order)',
        'wire-rules D4, I-8', 'message',
        sse(start(), block(0, TOOL), pj(0, odd[:23]), pj(0, odd[23:61]), pj(0, odd[61:]), stop(0), mdelta('tool_use'), MSTOP),
        message=message([dict(TOOL, input=json.loads(odd))], 'tool_use'), inputs=[odd])
fixture('F33-empty-text-block', 'an empty text block (start and stop, no delta) before a tool_use: left out',
        'wire-rules D8; L-ref:744', 'message',
        sse(start(), block(0, T('')), stop(0), block(1, TOOL), pj(1, '{"location": "Oslo"}'), stop(1), mdelta('tool_use'), MSTOP),
        message=message([dict(TOOL, input={'location': 'Oslo'})], 'tool_use'), inputs=['{"location": "Oslo"}'])
CIT = {'type': 'char_location', 'cited_text': 'Squat 3 x 5', 'document_index': 0, 'document_title': 'Log',
       'start_char_index': 0, 'end_char_index': 11}
fixture('F34-citations', 'a citations_delta on a text block: the citations array grows', 'TS-beta:757-774', 'message',
        sse(start(), block(0, T('')), text(0, 'You squatted '), delta(0, {'type': 'citations_delta', 'citation': CIT}),
            text(0, 'twice.'), stop(0), mdelta('end_turn'), MSTOP),
        message=message([{'type': 'text', 'text': 'You squatted twice.', 'citations': [CIT]}]), texts=['You squatted twice.'])
fixture('F35-progress-thinking', 'a progress-update thinking block (empty under omitted) right before a tool_use: whole, '
        'nothing live', 'L-think:897-918; model-migration.md:2189-2191', 'message',
        sse(start(), block(0, TH0), delta(0, {'type': 'thinking_delta', 'thinking': ''}),
            delta(0, {'type': 'signature_delta', 'signature': SIG}), stop(0), block(1, RW), pj(1, '{"week": 1}'), stop(1),
            mdelta('tool_use'), MSTOP),
        message=message([{'type': 'thinking', 'thinking': '', 'signature': SIG}, dict(RW, input={'week': 1})], 'tool_use'),
        inputs=['{"week": 1}'], texts=[])
fixture('F36-interrupted-stand-in', 'the interrupted-work stand-in as the last block (empty under omitted) on max_tokens',
        'L-think:1087', 'message',
        sse(start(), block(0, T('')), text(0, 'Here is week 1'), stop(0), block(1, TH0),
            delta(1, {'type': 'signature_delta', 'signature': SIG}), stop(1), mdelta('max_tokens'), MSTOP),
        message=message([T('Here is week 1'), {'type': 'thinking', 'thinking': '', 'signature': SIG}], 'max_tokens'),
        texts=['Here is week 1'])

# ── Errors ───────────────────────────────────────────────────────────────────────────────────────────────────────────


def err(t, message='x', code=None):
    e = {'type': t, 'message': message}
    if code:
        e['details'] = {'error_code': code}
    return {'type': 'error', 'error': e}


over = err('overloaded_error', 'Overloaded')
fixture('F37-error-after-text', 'an error event after some text (overloaded_error): 529 with the event\'s data as the body; '
        'the live text goes (the transport retracts it)', 'L-str:341-348', 'apiError',
        sse(*basic[:4]) + ev('error', over), errorStatus=529, errorBody=dumps(over), texts=['Hello'])
fixture('F38-error-before-start', 'an error event before message_start: rate_limit_error is 429', 'wire-rules F2',
        'apiError', sse(err('rate_limit_error', 'Rate limited')), errorStatus=429,
        errorBody=dumps(err('rate_limit_error', 'Rate limited')))
fixture('F39-error-code-spend', 'error.details.error_code enforced_spend_limit_reached: 429', 'L-api:4461-4575', 'apiError',
        sse(start(), err('invalid_request_error', 'Spend limit', 'enforced_spend_limit_reached')), errorStatus=429,
        errorBody=dumps(err('invalid_request_error', 'Spend limit', 'enforced_spend_limit_reached')))
fixture('F39b-error-code-cmek', 'error_code cmek_key_unreachable: 503 (the page retries it)', 'L-api:4461-4575', 'apiError',
        sse(start(), err('api_error', 'Key unreachable', 'cmek_key_unreachable')), errorStatus=503,
        errorBody=dumps(err('api_error', 'Key unreachable', 'cmek_key_unreachable')))
fixture('F39c-error-code-compaction', 'error_code compaction_unavailable: 529', 'L-api:4461-4575', 'apiError',
        sse(start(), err('api_error', 'Try again', 'compaction_unavailable')), errorStatus=529,
        errorBody=dumps(err('api_error', 'Try again', 'compaction_unavailable')))
fixture('F39d-error-unknown-type', 'an unknown error type: 500', 'wire-rules F2', 'apiError',
        sse(start(), err('future_error', 'New')), errorStatus=500, errorBody=dumps(err('future_error', 'New')))
fixture('F40-error-empty-data', '"event: error" with empty data: 500 with an empty body', 'TS-sse:67-90', 'apiError',
        sse(start()) + 'event: error\ndata: \n\n', errorStatus=500, errorBody='')
body429 = dumps({'type': 'error', 'error': {'type': 'rate_limit_error', 'message': 'Number of requests has exceeded your rate limit'},
                 'request_id': 'req_011CSHoEeqs5C35K2UUqR7Fy'})
fixture('F41-non-200-429', 'a 429 before the stream, retry-after 7 and a JSON body: handed as it came (the page waits 7 s)',
        'L-err:11-37', 'asIs', status=429, content_type='application/json', body=body429,
        headers={'retry-after': '7', 'request-id': 'req_011CSHoEeqs5C35K2UUqR7Fy'})
body400 = dumps({'type': 'error', 'error': {'type': 'invalid_request_error',
                                            'message': 'Unexpected value(s) `server-side-fallback-2026-07-01` for the `anthropic-beta` header'}})
fixture('F42-non-200-fallback-beta', 'a 400 whose message names the fallback beta: handed as it came (the page resends '
        'without fallbacks)', 'S2 main.swift:102', 'asIs', status=400, content_type='application/json', body=body400)
whole = dumps(message([T('Stand-in reply.')]))
fixture('F43-json-200', 'a 200 with content type application/json (coach-stub.py): handed as it came', 'wire-rules A3',
        'asIs', content_type='application/json', body=whole)

# ── Refusal and fallback (DESIGN D3) ─────────────────────────────────────────────────────────────────────────────────
details = {'type': 'refusal', 'category': 'cyber', 'explanation': 'This request asks for help with something we decline.'}
fixture('F44-refusal-before-output', 'a refusal before any output, no fallback: the documented shape, passed through',
        'L-ref:172-192', 'message',
        sse(start(), mdelta('refusal', {'output_tokens': 0}, stop_details=details), MSTOP),
        message=message([], 'refusal', usage={'input_tokens': 25, 'output_tokens': 0}, stop_details=details), texts=[])
FB = {'type': 'fallback', 'from': {'model': SONNET}, 'to': {'model': SONNET5}, 'trigger': {'type': 'refusal', 'category': 'cyber'}}
iters = [{'type': 'message', 'model': SONNET, 'input_tokens': 25, 'output_tokens': 0},
         {'type': 'fallback_message', 'model': SONNET5, 'input_tokens': 25, 'output_tokens': 15}]
fixture('F45-fallback-before-output', 'a pre-output decline with fallback: message_start names the fallback model, the '
        'fallback block first, the rest the fallback model\'s; equal to the non-streamed answer, passed through',
        'L-ref:668-712, 737-740', 'message',
        sse(start(model=SONNET5), block(0, FB), stop(0), block(1, T('')), text(1, 'Here is how.'), stop(1),
            mdelta('end_turn', {'output_tokens': 15, 'iterations': iters}), MSTOP),
        message=message([FB, T('Here is how.')], model=SONNET5, usage={'input_tokens': 25, 'output_tokens': 15, 'iterations': iters}),
        texts=['Here is how.'])
sticky = [{'type': 'fallback_message', 'model': SONNET5, 'input_tokens': 25, 'output_tokens': 15}]
fixture('F46-sticky', 'a sticky turn: message_start names the fallback model, no fallback block: as received',
        'L-ref:714, 762-772', 'message',
        sse(start(model=SONNET5), block(0, T('')), text(0, 'Sure.'), stop(0),
            mdelta('end_turn', {'output_tokens': 15, 'iterations': sticky}), MSTOP),
        message=message([T('Sure.')], model=SONNET5, usage={'input_tokens': 25, 'output_tokens': 15, 'iterations': sticky}),
        texts=['Sure.'])
fixture('F47-refusal-after-text', 'a refusal after text, no fallback ("Your squat has clim"): D3, re-issued without stream',
        'L-ref:210; DESIGN D3', 'reissue',
        sse(start(), block(0, T('')), text(0, 'Your squat has clim'), stop(0), mdelta('refusal', stop_details=details), MSTOP),
        reissue='refusal-after-output', texts=['Your squat has clim'])
fixture('F48-fallback-after-output', 'a mid-output fallback (thinking and a text partial, then the fallback block at index 2): '
        'D3 decided as the block starts, nothing read after it', 'L-ref:742-750; DESIGN D3', 'reissue',
        sse(start(), block(0, TH0), delta(0, {'type': 'signature_delta', 'signature': SIG}), stop(0), block(1, T('')),
            text(1, 'Port scanning works by'), stop(1), block(2, FB), stop(2), block(3, T('')), text(3, ' sending packets'),
            stop(3), mdelta('end_turn', {'output_tokens': 15, 'iterations': iters}, ), MSTOP),
        reissue='fallback-after-output', texts=['Port scanning works by'])
fixture('F48b-fallback-after-empty-text', 'a fallback block after an empty text block only: no output before it, passed '
        'through with the empty block left out', 'DESIGN D3; wire-rules D8', 'message',
        sse(start(model=SONNET5), block(0, T('')), stop(0), block(1, FB), stop(1), block(2, T('')), text(2, 'Here.'), stop(2),
            mdelta('end_turn'), MSTOP),
        message=message([FB, T('Here.')], model=SONNET5), texts=['Here.'])
fixture('F49-refusal-open-tool', 'a decline while a tool_use is open (fallbacks sent, no fallback block): D3, re-issued '
        'without stream', 'L-ref:753; DESIGN D3', 'reissue',
        sse(start(), block(0, TH0), delta(0, {'type': 'signature_delta', 'signature': SIG}), stop(0), block(1, T('')),
            text(1, 'Building it now.'), stop(1), block(2, RW), pj(2, '{"weeks": ['), stop(2),
            mdelta('refusal', stop_details=details), MSTOP),
        reissue='refusal-after-output', texts=['Building it now.'])
fixture('F50-whole-chain-refused', 'the whole chain refused before output (a fallback block, then a refusal): passed '
        'through (the page drops the fallback block)', 'L-ref:712', 'message',
        sse(start(model=SONNET5), block(0, FB), stop(0), mdelta('refusal', stop_details=details), MSTOP),
        message=message([FB], 'refusal', model=SONNET5, stop_details=details), texts=[])
fixture('F51-haiku-refusal-in-tool', 'a Haiku request (no fallbacks) refused mid tool_use: D3 as any refusal after output',
        'DESIGN D3', 'reissue',
        sse(start(model=HAIKU), block(0, RW), pj(0, '{"weeks": [{"wk"'), stop(0), mdelta('refusal'), MSTOP),
        reissue='refusal-after-output', texts=[])
# core-1 (D3): a thinking block is output. Sonnet 5.5's adaptive thinking opens most replies with one, so a decline that
# comes after it is a decline after output: the declined model's signed thinking must never reach the page's echo.
thought = [block(0, TH0), delta(0, {'type': 'thinking_delta', 'thinking': 'The owner asks about port scans.'}),
           delta(0, {'type': 'signature_delta', 'signature': SIG}), stop(0)]
fixture('F62-fallback-after-thinking', 'a fallback block after a signed, stopped thinking block and nothing else: thinking '
        'is output, so D3 is decided as the block starts (the declined model\'s thinking never handed)', 'DESIGN D3',
        'reissue', sse(start(), *thought, block(1, FB), stop(1), block(2, T('')), text(2, 'Here is how.'), stop(2),
                       mdelta('end_turn', {'output_tokens': 15, 'iterations': iters}), MSTOP),
        reissue='fallback-after-output', texts=[])
fixture('F63-refusal-after-thinking', 'a refusal after a signed, stopped thinking block and nothing else: thinking is '
        'output, so D3, re-issued without stream', 'DESIGN D3', 'reissue',
        sse(start(), *thought, mdelta('refusal', stop_details=details), MSTOP),
        reissue='refusal-after-output', texts=[])
f52 = sse(*basic)
fixture('F52-cancel-mid-stream', 'Stop mid-stream: nothing is decided by the bytes read so far (the transport cancels and '
        'delivers nothing more)', 'wire-rules F4', 'pending', f52, prefix=len(sse(*basic[:4]).encode()), texts=['Hello'])
fixture('F53-after-stop-ignored', 'anything after message_stop is ignored (an error event included)', 'TS-beta:545',
        'message', sse(*basic) + ev('error', over), message=basic_msg, texts=['Hello!'])
fixture('F53b-after-stop-not-utf8', 'a line that is not UTF-8 after message_stop: the message stands (build 64, S1)',
        'FIXES-DESIGN S1', 'message', sseBase64=base64.b64encode(sse(*basic).encode() + b'data: \xc3\x28\n\n').decode(),
        message=basic_msg, texts=['Hello!'])
fixture('F53c-error-then-not-utf8', 'an error event, then a line that is not UTF-8 in the same read: the error stands '
        '(build 64, S1)', 'FIXES-DESIGN S1', 'apiError',
        sseBase64=base64.b64encode(sse(*basic[:4]).encode() + ev('error', over).encode() + b'data: \xc3\x28\n\n').decode(),
        errorStatus=529, errorBody=dumps(over), texts=['Hello'])

# ── A block that message_stop leaves open (DESIGN section 8, F-A; the real API's max_tokens cut, recorded-13) ─────────
# The API ended a max_tokens cut inside a tool input with message_delta + message_stop and NO content_block_stop for the
# open tool_use (R1, 2026-11-24). message_stop closes what is open: a tool input through the cut-input repair (max_tokens
# or model_context_window_exceeded only), a text block with its text, a thinking block with no signature left out (it
# cannot be echoed). F31's shape (a content_block_stop there) stays a second accepted form.
fixture('F54-open-text-at-stop', 'max_tokens with the text block still open (no content_block_stop): message_stop '
        'closes it, the text kept', 'DESIGN section 8 F-A', 'message',
        sse(start(), block(0, T('')), text(0, 'Week 1: squat 3 × 5,'), text(0, ' bench 3 × 8'), mdelta('max_tokens'), MSTOP),
        message=message([T('Week 1: squat 3 × 5, bench 3 × 8')], 'max_tokens'), texts=['Week 1: squat 3 × 5, bench 3 × 8'])
fixture('F55-open-tool-at-stop', 'max_tokens inside a tool input with the block still open, its buffer whole top-level '
        'members and no closing brace (the recorded shape, then a ping): closed, the members kept in their order',
        'R1 13-cut-stream; DESIGN section 8 F-A', 'message',
        sse(start(), block(0, TH0), delta(0, {'type': 'thinking_delta', 'thinking': 'Plan the weeks.'}),
            delta(0, {'type': 'signature_delta', 'signature': SIG}), stop(0), block(1, RW),
            pj(1, '{"dayNames": {"Push": "Upper"}'), pj(1, ', "weekPlan": ["Push", "Rest"]'), PING,
            mdelta('max_tokens', {'output_tokens': 16384}), MSTOP),
        message=message([{'type': 'thinking', 'thinking': 'Plan the weeks.', 'signature': SIG},
                         dict(RW, input={'dayNames': {'Push': 'Upper'}, 'weekPlan': ['Push', 'Rest']})], 'max_tokens',
                        usage={'input_tokens': 25, 'output_tokens': 16384}),
        inputs=['{"dayNames": {"Push": "Upper"}, "weekPlan": ["Push", "Rest"]}'], texts=[])
fixture('F56-open-thinking-unsigned-at-stop', 'max_tokens with a thinking block still open and unsigned: left out of the '
        'message (it cannot be echoed), the rest kept', 'DESIGN section 8 F-A', 'message',
        sse(start(), block(0, T('')), text(0, 'Here is the plan.'), stop(0), block(1, TH0),
            delta(1, {'type': 'thinking_delta', 'thinking': 'Now the weeks'}), mdelta('max_tokens'), MSTOP),
        message=message([T('Here is the plan.')], 'max_tokens'), texts=['Here is the plan.'])
fixture('F57-open-thinking-signed-at-stop', 'a thinking block still open whose signature came: closed and kept, signed',
        'DESIGN section 8 F-A', 'message',
        sse(start(), block(0, TH0), delta(0, {'type': 'thinking_delta', 'thinking': 'x'}),
            delta(0, {'type': 'signature_delta', 'signature': SIG}), mdelta('max_tokens'), MSTOP),
        message=message([{'type': 'thinking', 'thinking': 'x', 'signature': SIG}], 'max_tokens'), texts=[])
fixture('F58-open-tool-whole-at-stop', 'a tool_use still open whose buffer parses, stop_reason tool_use: closed by '
        'message_stop, the input as its deltas spelled it', 'DESIGN section 8 F-A', 'message',
        sse(start(), block(0, RW), pj(0, '{"week": 1, '), pj(0, '"z": 2}'), mdelta('tool_use'), MSTOP),
        message=message([dict(RW, input={'week': 1, 'z': 2})], 'tool_use'), inputs=['{"week": 1, "z": 2}'])
fixture('F59-open-tool-cut-not-max-tokens', 'a tool_use still open whose buffer does not parse under stop_reason tool_use: '
        'incomplete (only max_tokens and model_context_window_exceeded repair a cut input; never {})',
        'DESIGN section 8 F-A; wire-rules D4', 'incomplete',
        sse(start(), block(0, RW), pj(0, '{"week": 3'), mdelta('tool_use'), MSTOP))
fixture('F60-open-tool-no-deltas-at-stop', 'a tool_use still open with no input_json_delta at max_tokens: closed, the '
        'block\'s own input', 'DESIGN section 8 F-A; TS-beta:819-833', 'message',
        sse(start(), block(0, TOOL), mdelta('max_tokens'), MSTOP), message=message([TOOL], 'max_tokens'), inputs=['{}'])
fixture('F61-open-tool-context-window', 'model_context_window_exceeded inside a tool input with the block still open: '
        'repaired as at max_tokens', 'DESIGN section 8 F-A; wire-rules G9', 'message',
        sse(start(), block(0, T('')), text(0, 'Writing it.'), stop(0), block(1, RW), pj(1, '{"week": 2, "weeks": [{"wk": 1}'),
            mdelta('model_context_window_exceeded'), MSTOP),
        message=message([T('Writing it.'), dict(RW, input={'week': 2, 'weeks': [{'wk': 1}]})], 'model_context_window_exceeded'),
        inputs=['{"week": 2, "weeks": [{"wk": 1}]}'], texts=['Writing it.'])

# ── The content-type rows (DESIGN section 3) ─────────────────────────────────────────────────────────────────────────
fixture('CT1-sse-charset', 'content type "text/event-stream; charset=utf-8": a stream', 'DESIGN section 2', 'message',
        sse(*basic), content_type='text/event-stream; charset=utf-8', message=basic_msg, texts=['Hello!'])
fixture('CT2-sse-mixed-case', 'content type "Text/Event-Stream;charset=UTF-8": a stream', 'DESIGN section 2', 'message',
        sse(*basic), content_type='Text/Event-Stream;charset=UTF-8', message=basic_msg, texts=['Hello!'])
fixture('CT3-no-type', 'no content type: a stream', 'DESIGN section 2', 'message', sse(*basic), content_type=None,
        message=basic_msg, texts=['Hello!'])
fixture('CT4-json-charset', 'content type "application/json; charset=utf-8": handed as it came', 'DESIGN section 2', 'asIs',
        content_type='application/json; charset=utf-8', body=whole)
fixture('CT5-problem-json', 'content type "application/problem+json": handed as it came', 'DESIGN section 2', 'asIs',
        content_type='application/problem+json', body=dumps({'type': 'about:blank', 'title': 'x'}))
fixture('CT6-html', 'content type "text/html" with a page: read as a stream, not a complete one: incomplete',
        'DESIGN section 2', 'incomplete', content_type='text/html',
        sse='<!DOCTYPE html>\n<html><head><title>Gateway</title></head>\n<body>Bad gateway</body></html>\n')


def main():
    check = '--check' in sys.argv
    os.makedirs(OUT, exist_ok=True)
    stale = []
    for name, f in sorted(FIX.items()):
        text_out = json.dumps(f, ensure_ascii=False, indent=1) + '\n'
        path = os.path.join(OUT, name + '.json')
        if check:
            try:
                with open(path, encoding='utf-8') as fh:
                    if fh.read() != text_out:
                        stale.append(name)
            except FileNotFoundError:
                stale.append(name)
        else:
            with open(path, 'w', encoding='utf-8') as fh:
                fh.write(text_out)
    if check:
        extra = sorted(set(n[:-5] for n in os.listdir(OUT) if n.endswith('.json') and not n.startswith('recorded-')) - set(FIX))
        changed = []
        for name, sha in sorted(RECORDED.items()):
            try:
                with open(os.path.join(OUT, name + '.json'), 'rb') as fh:
                    if hashlib.sha256(fh.read()).hexdigest() != sha:
                        changed.append(name + ' (changed)')
            except FileNotFoundError:
                changed.append(name + ' (missing)')
        unpinned = sorted(set(n[:-5] for n in os.listdir(OUT) if n.endswith('.json') and n.startswith('recorded-')) - set(RECORDED))
        changed += [n + ' (not pinned)' for n in unpinned]
        if stale or extra:
            print('stream fixtures out of date: ' + ', '.join(stale + extra))
        if changed:
            print('recorded stream fixtures not as pinned: ' + ', '.join(changed))
        if stale or extra or changed:
            sys.exit(1)
        print('stream fixtures: %d up to date, %d recorded as pinned' % (len(FIX), len(RECORDED)))
    else:
        print('wrote %d stream fixtures to %s' % (len(FIX), os.path.normpath(OUT)))


if __name__ == '__main__':
    main()
