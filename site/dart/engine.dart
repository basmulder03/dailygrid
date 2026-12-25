/// The engine as a classic Web Worker: each message is one request of
/// `api.dart`, and each gets one answer.
library;

import 'dart:convert';
import 'dart:js_interop';

import 'api.dart';

@JS('self.onmessage')
external set _onMessage(JSFunction listener);

@JS('self.postMessage')
external void _postMessage(JSAny? message);

@JS('JSON.stringify')
external String _stringify(JSAny? value);

@JS('JSON.parse')
external JSAny? _parse(String json);

extension type _MessageEvent(JSObject _) implements JSObject {
  external JSAny? get data;
}

void main() {
  _onMessage = ((_MessageEvent event) {
    final request = jsonDecode(_stringify(event.data));
    _postMessage(_parse(jsonEncode(handle(request))));
  }).toJS;
}
