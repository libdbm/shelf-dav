import 'dart:io' show HttpStatus;

import 'package:file/memory.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_dav/shelf_dav.dart';
import 'package:test/test.dart';

/// A 204 No Content response must not carry a body (RFC 9110, section 15.3.5).
/// A client reads no body after a 204, so a body left on a kept-alive
/// connection is read as the start of the next response.
void main() {
  late MemoryFileSystem fs;
  late ShelfDAV dav;

  setUp(() {
    fs = MemoryFileSystem();
    final root = fs.directory('/webdav')..createSync();
    fs.file('/webdav/a.txt').writeAsStringSync('a');
    fs.file('/webdav/b.txt').writeAsStringSync('b');
    fs.directory('/webdav/folder').createSync();
    dav = ShelfDAV.withConfig(
      DAVConfig(prefix: '/dav', root: root, enableLocking: true),
    );
  });

  tearDown(() async {
    await dav.close();
  });

  Future<void> expectEmpty204(final Response response) async {
    expect(response.statusCode, equals(HttpStatus.noContent));
    expect(await response.readAsString(), isEmpty);
  }

  test('DELETE of a file answers 204 without a body', () async {
    await expectEmpty204(
      await dav.handler(
        Request('DELETE', Uri.parse('http://localhost/dav/a.txt')),
      ),
    );
  });

  test('DELETE of a collection answers 204 without a body', () async {
    await expectEmpty204(
      await dav.handler(
        Request('DELETE', Uri.parse('http://localhost/dav/folder/')),
      ),
    );
  });

  test('COPY onto an existing file answers 204 without a body', () async {
    await expectEmpty204(
      await dav.handler(
        Request(
          'COPY',
          Uri.parse('http://localhost/dav/a.txt'),
          headers: {
            'Destination': 'http://localhost/dav/b.txt',
            'Overwrite': 'T',
          },
        ),
      ),
    );
  });

  test('UNLOCK answers 204 without a body', () async {
    final locked = await dav.handler(
      Request(
        'LOCK',
        Uri.parse('http://localhost/dav/a.txt'),
        body: '''<?xml version="1.0" encoding="utf-8" ?>
<D:lockinfo xmlns:D='DAV:'>
  <D:lockscope><D:exclusive/></D:lockscope>
  <D:locktype><D:write/></D:locktype>
</D:lockinfo>''',
      ),
    );
    expect(locked.statusCode, equals(HttpStatus.ok));

    await expectEmpty204(
      await dav.handler(
        Request(
          'UNLOCK',
          Uri.parse('http://localhost/dav/a.txt'),
          headers: {'Lock-Token': locked.headers['Lock-Token']!},
        ),
      ),
    );
  });
}
