/// B4-1 end-to-end: seed real PDF + mp3 + mp4 into VFS via dstu_create,
/// resolve blob paths, then fetch through the HTTP 206 protocol endpoints
/// and validate magic bytes / Range support — the exact path the Flutter
/// PdfStreamReader and MediaStreamPlayer take at runtime.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ds_flutter_client/client.dart';
import 'package:ds_flutter_client/app/protocol_stream.dart';

Future<void> main(List<String> args) async {
  final base = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final client = DsProtocolClient(base);
  await client.connect();
  await client.invoke('plugin:app|version', null); // sanity
  var pass = true;

  // 1. Generate minimal valid PDF (hand-written) + ffmpeg mp3/mp4 if missing.
  await _ensure('/tmp/b4e2e.pdf', _minimalPdf());
  await _run('ffmpeg -y -loglevel error -f lavfi -i sine=frequency=440:duration=3 '
      '-codec:a libmp3lame -b:a 48k /tmp/b4e2e.mp3');
  await _run('ffmpeg -y -loglevel error -f lavfi -i testsrc=duration=3:size=320x240:rate=15 '
      '-f lavfi -i sine=frequency=330:duration=3 -c:v libx264 -pix_fmt yuv420p '
      '-c:a aac -shortest /tmp/b4e2e.mp4');

  // 2. Seed via dstu_create (idempotent by content hash — blob dedup).
  const seeds = [
    ('B4 验证.pdf', 'application/pdf', '/tmp/b4e2e.pdf'),
    ('B4 验证.mp3', 'audio/mpeg', '/tmp/b4e2e.mp3'),
    ('B4 验证.mp4', 'video/mp4', '/tmp/b4e2e.mp4'),
  ];
  final blobPaths = <String, String>{};
  for (final (name, mime, file) in seeds) {
    final b64 = base64Encode(File(file).readAsBytesSync());
    final r = await client.invoke('dstu_create', {
      'path': '/',
      'options': {
        'type': 'file',
        'name': name,
        'fileBase64': b64,
        'metadata': {'mimeType': mime},
      },
    });
    stdout.writeln('seed $name: ok=${r.ok} err=${r.error}');
    if (!r.ok) {
      pass = false;
      continue;
    }
    final node = r.decoded as Map;
    final id = node['id'] as String;
    final blob = await client.invoke('vfs_get_file_blob_path', {'id': id});
    if (blob.ok && blob.decoded is String) {
      blobPaths[name] = blob.decoded as String;
      stdout.writeln('  blob: ${blob.decoded}');
    } else {
      stdout.writeln('  blob resolve FAILED: ${blob.error}');
      pass = false;
    }
  }

  // 3. HTTP 206 endpoint fetch + magic bytes + Range semantics.
  final httpBase = httpBaseFromWs(base);
  final hc = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  Future<(int, String, Uint8List)> fetch(String url, {String? range}) async {
    final req = await hc.getUrl(Uri.parse(url));
    if (range != null) req.headers.set(HttpHeaders.rangeHeader, range);
    final resp = await req.close();
    final body = await resp.fold<Uint8List>(
        Uint8List(0), (acc, c) => Uint8List.fromList(<int>[...acc, ...c]));
    return (resp.statusCode, resp.headers.value('content-type') ?? '', body);
  }

  // PDF via pdfstream (the PdfStreamReader path).
  final pdfPath = blobPaths['B4 验证.pdf'];
  if (pdfPath != null) {
    final url = buildStreamUrl(httpBase, 'pdfstream', pdfPath);
    final (st, ct, body) = await fetch(url);
    final magic = body.length >= 5 && body[0] == 0x25 && body[1] == 0x50;
    final ok = st == 200 && ct.startsWith('application/pdf') && magic;
    stdout.writeln('pdfstream: status=$st type=$ct bytes=${body.length} pdfMagic=$magic → ${ok ? "OK" : "FAIL"}');
    if (!ok) pass = false;
    // Range (what streaming players rely on).
    final (st2, _, body2) = await fetch(url, range: 'bytes=0-99');
    final ok2 = st2 == 206 && body2.length == 100;
    stdout.writeln('pdfstream Range 0-99: status=$st2 len=${body2.length} → ${ok2 ? "OK" : "FAIL"}');
    if (!ok2) pass = false;
  }

  // mp3 via filestream (the MediaStreamPlayer audio path).
  final mp3Path = blobPaths['B4 验证.mp3'];
  if (mp3Path != null) {
    final url = buildStreamUrl(httpBase, 'filestream', mp3Path);
    final (st, ct, body) = await fetch(url);
    final ok = st == 200 && ct.startsWith('audio/mpeg') && body.length > 1000;
    stdout.writeln('filestream mp3: status=$st type=$ct bytes=${body.length} → ${ok ? "OK" : "FAIL"}');
    if (!ok) pass = false;
    final (st2, _, body2) = await fetch(url, range: 'bytes=0-1023');
    final ok2 = st2 == 206 && body2.length == 1024;
    stdout.writeln('filestream mp3 Range: status=$st2 len=${body2.length} → ${ok2 ? "OK" : "FAIL"}');
    if (!ok2) pass = false;
  }

  // mp4 via filestream (the MediaStreamPlayer video path).
  final mp4Path = blobPaths['B4 验证.mp4'];
  if (mp4Path != null) {
    final url = buildStreamUrl(httpBase, 'filestream', mp4Path);
    final (st, ct, body) = await fetch(url);
    final ok = st == 200 && ct.startsWith('video/mp4') && body.length > 1000;
    stdout.writeln('filestream mp4: status=$st type=$ct bytes=${body.length} → ${ok ? "OK" : "FAIL"}');
    if (!ok) pass = false;
    // HEAD probe (player availability check).
    final head = await hc.headUrl(Uri.parse(url));
    final hresp = await head.close();
    final okH = hresp.statusCode == 200 &&
        (hresp.headers.value('accept-ranges') ?? '').contains('bytes');
    stdout.writeln('filestream mp4 HEAD: status=${hresp.statusCode} acceptRanges=${hresp.headers.value("accept-ranges")} → ${okH ? "OK" : "FAIL"}');
    if (!okH) pass = false;
  }

  stdout.writeln(pass ? 'B4-1 E2E: PASS' : 'B4-1 E2E: FAIL');
  await client.close();
  exit(pass ? 0 : 1);
}

String httpBaseFromWs(String ws) {
  final uri = Uri.parse(ws);
  return 'http://${uri.host}:${uri.port}';
}

Future<void> _ensure(String path, List<int> bytes) async {
  final f = File(path);
  if (!f.existsSync()) await f.writeAsBytes(bytes);
}

Future<void> _run(String cmd) async {
  final pr = Process.run('bash', ['-c', cmd]);
  final r = await pr;
  if (r.exitCode != 0) {
    stdout.writeln('cmd failed ($cmd): ${r.stderr}');
  }
}

List<int> _minimalPdf() => utf8.encode('%PDF-1.4\n'
    '1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n'
    '2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n'
    '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 300 144]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>endobj\n'
    '4 0 obj<</Length 44>>stream\nBT /F1 20 Tf 20 80 Td (B4 E2E PDF OK) Tj ET\nendstream\nendobj\n'
    '5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj\n'
    'trailer<</Size 6/Root 1 0 R>>\n'
    '%%EOF\n');
