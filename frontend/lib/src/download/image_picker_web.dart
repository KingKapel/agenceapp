import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

void pickImage(void Function(Uint8List bytes, String fileName) onPicked) {
  final input = web.HTMLInputElement()..type = 'file';
  input.accept = 'image/*';
  input.style.display = 'none';
  web.document.body?.appendChild(input);

  input.onchange = (web.Event event) {
    if (input.files != null && input.files!.length > 0) {
      final file = input.files!.item(0)!;
      final fileReader = web.FileReader();
      fileReader.readAsDataURL(file);
      fileReader.onloadend = (web.Event _) {
        final result = fileReader.result as JSString;
        final dataUrl = result.toDart;
        final base64String = dataUrl.split(',').last;
        final bytes = base64Decode(base64String);
        onPicked(bytes, file.name);
      }.toJS;
    }
  }.toJS;

  input.click();
  input.remove();
}
