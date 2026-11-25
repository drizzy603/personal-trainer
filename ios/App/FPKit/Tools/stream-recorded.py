#!/usr/bin/env python3
"""Build 63's recorded stream fixtures: Tests/FPCoreTests/Fixtures/stream/recorded-*.json.

Usage (from the repository root): python3 ios/App/FPKit/Tools/stream-recorded.py <recording folder>

The recording folder is the owner's R1 run (2026-11-24, page 20261119-5 on the demo seed; kept outside the repository):
for each request NN-name it holds NN-name.response.sse (the bytes as they came), NN-name.chunks.json (the sizes they came
in), NN-name.message.json (what FPCore at 05a0a35 put together, equal to the recorder's JS reference) and a
NN-name.meta.json (status and response headers). This tool reads only the first three, and for request 13 the
non-streamed answer to the same request (14-cut-plain.response.json); it never reads a request or a meta file, and no
header reaches a fixture (the content type is written as the literal every recorded stream carried, CT1's).

Sanitizing, before anything is written: every message id (msg_...), tool_use id (toolu_...) and thinking signature is
replaced by a made-up value of the same length and alphabet (the prefix up to its "_" kept, the rest random letters and
digits; a signature's base64 characters random, its "=" padding kept), from a seeded generator that never sees the
originals. A replacement has the same byte length, so the recorded chunk sizes still cut the sanitized bytes where they
cut the recorded ones. The tool checks that every original is gone from what it writes and that the lengths hold.

Each fixture's expected message is checked twice before it is written:
  - this tool's own reassembly of the sanitized stream (wire-rules C-F, with DESIGN section 8's F-A: a block that
    message_stop leaves open is closed by it) equals the sanitized recorded message (01, 02, 04, 09);
  - for 13 (a max_tokens cut inside update_routine_weeks's input, no content_block_stop for that block), whose recorded
    run gave no message, the reassembly carries stop_reason max_tokens, the block types of the non-streamed answer
    (14-cut-plain) and an update_routine_weeks input equal to its input as a value (the two complete members).
"""
import json
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'Tests', 'FPCoreTests', 'Fixtures', 'stream')
CONTENT_TYPE = 'text/event-stream; charset=utf-8'

RECORDED = [
    ('01-chat-text-r1', 'recorded-01-chat-text', 'a Sonnet chat turn answered in text (no tool, no thinking)'),
    ('02-chat-tool-r1', 'recorded-02-chat-tool', 'a Sonnet chat turn that calls one tool (log_bodyweight), stop_reason tool_use'),
    ('04-chat-edit-r1', 'recorded-04-chat-edit', 'a Sonnet chat turn with a signed thinking block, then a tool (set_exercise_weight)'),
    ('09-intake-r1', 'recorded-09-intake',
     'setup\'s first round: 468 KB, 3,113 input_json_delta events, a 24.6 KB update_routine_weeks input, a thinking '
     'signature of 15,228 characters'),
    ('13-cut-stream', 'recorded-13-cut-in-tool',
     'setup\'s first round cut by max_tokens inside update_routine_weeks\'s input: input_json_delta, ping, message_delta '
     '{stop_reason: max_tokens}, message_stop, and NO content_block_stop for the open tool_use (DESIGN section 8, F-A): '
     'complete, the open input closed (its whole top-level members, as the non-streamed answer 14-cut-plain carries)'),
]

ID = re.compile(r'\b(msg|toolu|srvtoolu)_[A-Za-z0-9]+')
SIG = re.compile(r'"signature"\s*:\s*"([A-Za-z0-9+/=]+)"')
ALNUM = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'
B64 = ALNUM + '+/'


def made_up(original, rng):
    if original.startswith(('msg_', 'toolu_', 'srvtoolu_')):
        head, _, rest = original.partition('_')
        return head + '_' + ''.join(rng.choice(ALNUM) for _ in rest)
    body = original.rstrip('=')
    return ''.join(rng.choice(B64) for _ in body) + original[len(body):]


def originals(text):
    """The ids and signatures in the text, in order of first appearance."""
    out = []
    for m in ID.finditer(text):
        if m.group(0) not in out:
            out.append(m.group(0))
    for m in SIG.finditer(text):
        if m.group(1) not in out:
            out.append(m.group(1))
    return out


def sanitize(texts, seed):
    """The same replacements applied to every text: (the sanitized texts, how many values were replaced)."""
    rng = random.Random(seed)
    found = []
    for t in texts:
        for o in originals(t):
            if o not in found:
                found.append(o)
    mapping = []
    for o in found:
        while True:
            r = made_up(o, rng)
            if r != o and all(r not in t for t in texts):
                break
        assert len(r) == len(o) and len(r.encode()) == len(o.encode())
        mapping.append((o, r))
    out = []
    for t in texts:
        s = t
        for o, r in sorted(mapping, key=lambda p: -len(p[0])):
            s = s.replace(o, r)
        assert len(s.encode()) == len(t.encode()), 'a replacement changed the length'
        for o, _ in mapping:
            assert o not in s, 'an original survived'
        out.append(s)
    return out, len(mapping)


def events(sse):
    """The stream's events (these recordings: LF line ends, one data line per event)."""
    for block in sse.split('\n\n'):
        name, data = None, []
        for line in block.split('\n'):
            if line.startswith('event:'):
                name = line[6:].lstrip(' ')
            elif line.startswith('data:'):
                data.append(line[5:][1:] if line[5:].startswith(' ') else line[5:])
        if data:
            yield name, json.loads('\n'.join(data))


def close_input(buf):
    """A tool input cut at its end by max_tokens, as the API streams one: whole top-level members, the object unclosed."""
    for tail in ('', '}'):
        try:
            v = json.loads(buf + tail)
        except ValueError:
            continue
        if isinstance(v, dict):
            return v, buf + tail
    raise SystemExit('a cut tool input this tool cannot close (not the recorded shape)')


def reassemble(sse):
    """The non-streamed message the stream stands for, its tool inputs' raw text, its live text."""
    message, blocks, stopped = None, [], False
    for name, d in events(sse):
        t = d.get('type')
        if t == 'message_start':
            message = d['message']
        elif t == 'content_block_start':
            assert d['index'] == len(blocks)
            blocks.append({'start': dict(d['content_block']), 'text': '', 'thinking': '', 'sig': None, 'buf': None,
                           'stopped': False})
            b = blocks[-1]
            b['text'] = b['start'].get('text', '') if b['start']['type'] == 'text' else ''
            if b['start']['type'] == 'thinking':
                b['thinking'] = b['start'].get('thinking', '')
                b['sig'] = b['start'].get('signature') or None
        elif t == 'content_block_delta':
            b, delta = blocks[d['index']], d['delta']
            if delta['type'] == 'text_delta':
                b['text'] += delta['text']
            elif delta['type'] == 'thinking_delta':
                b['thinking'] += delta['thinking']
            elif delta['type'] == 'signature_delta':
                b['sig'] = delta['signature']
            elif delta['type'] == 'input_json_delta':
                b['buf'] = (b['buf'] or '') + delta['partial_json']
        elif t == 'content_block_stop':
            blocks[d['index']]['stopped'] = True
        elif t == 'message_delta':
            for k in ('stop_reason', 'stop_sequence', 'stop_details'):
                if k in d['delta']:
                    message[k] = d['delta'][k]
            if d['delta'].get('container') is not None:
                message['container'] = d['delta']['container']
            for k, v in (d.get('usage') or {}).items():
                if v is not None:
                    message['usage'][k] = v
        elif t == 'message_stop':
            stopped = True
    assert stopped, 'no message_stop: not a complete stream'
    content, inputs = [], []
    for b in blocks:
        s = dict(b['start'])
        kind = s['type']
        if kind == 'text':
            if not b['text']:
                continue
            s['text'] = b['text']
        elif kind == 'thinking':
            if not b['sig']:
                assert not b['stopped'], 'a stopped thinking block with no signature: not a complete stream'
                continue   # F-A: an open thinking block with no signature is left out
            s['thinking'], s['signature'] = b['thinking'], b['sig']
        elif kind == 'tool_use':
            if b['buf'] is not None and b['buf'].strip():
                if b['stopped']:
                    s['input'], raw = json.loads(b['buf']), b['buf']
                else:
                    assert message['stop_reason'] in ('max_tokens', 'model_context_window_exceeded')
                    s['input'], raw = close_input(b['buf'])
            else:
                raw = json.dumps(s.get('input', {}))
            inputs.append(raw)
        content.append(s)
    message['content'] = content
    texts = [b['text'] for b in blocks if b['start']['type'] == 'text' and b['text']]
    return message, inputs, texts, any(not b['stopped'] for b in blocks)


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    folder = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    for i, (src, name, about) in enumerate(RECORDED):
        with open(os.path.join(folder, src + '.response.sse'), 'rb') as fh:
            raw = fh.read()
        sse = raw.decode('utf-8')
        with open(os.path.join(folder, src + '.chunks.json')) as fh:
            chunks = json.load(fh)
        assert sum(chunks) == len(raw), 'the chunk sizes do not add up to the bytes'
        texts_in = [sse]
        recorded_message = os.path.join(folder, src + '.message.json')
        has_message = os.path.exists(recorded_message)
        if has_message:
            with open(recorded_message, encoding='utf-8') as fh:
                texts_in.append(fh.read())
        clean, replaced = sanitize(texts_in, seed=6300 + i)
        message, inputs, texts, closed = reassemble(clean[0])
        if has_message:
            want = json.loads(clean[1])
            assert message == want and list(message) == list(want), src + ': the reassembly differs from the recorded message'
            assert not closed
        else:
            with open(os.path.join(folder, '14-cut-plain.response.json'), encoding='utf-8') as fh:
                plain = json.load(fh)
            assert closed, src + ': no block left open'
            assert message['stop_reason'] == plain['stop_reason'] == 'max_tokens'
            assert [b['type'] for b in message['content']] == [b['type'] for b in plain['content']]
            cut = [b for b in message['content'] if b.get('name') == 'update_routine_weeks']
            ref = [b for b in plain['content'] if b.get('name') == 'update_routine_weeks']
            assert len(cut) == len(ref) == 1 and cut[0]['input'] == ref[0]['input'], src + ': the closed input differs'
        f = {'about': about + ' (recorded)',
             'cite': 'R1, the owner\'s recording run of 2026-11-24 (request ' + src + '), sanitized: ' + str(replaced) +
                     ' ids and signatures replaced at the same length; Tools/stream-recorded.py',
             'status': 200, 'contentType': CONTENT_TYPE, 'sse': clean[0], 'chunks': chunks, 'outcome': 'message',
             'message': message, 'inputs': inputs, 'texts': texts}
        out = json.dumps(f, ensure_ascii=False, indent=1) + '\n'
        for o in originals(sse) + (originals(texts_in[1]) if has_message else []):
            assert o not in out, 'an original reached the fixture'
        with open(os.path.join(OUT, name + '.json'), 'w', encoding='utf-8') as fh:
            fh.write(out)
        print('%s: %d bytes in %d chunks, %d values replaced, %d blocks%s' % (
            name, len(raw), len(chunks), replaced, len(message['content']), ', an open block closed' if closed else ''))


if __name__ == '__main__':
    main()
