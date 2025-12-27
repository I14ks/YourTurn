import 'dart:html' as html;

html.EventListener? _prevListener;

void enableContextMenuBlock() {
  // Avoid adding multiple listeners
  disableContextMenuBlock();
  _prevListener = (html.Event e) {
    e.preventDefault();
  };
  html.document.addEventListener('contextmenu', _prevListener!);
}

void disableContextMenuBlock() {
  if (_prevListener != null) {
    html.document.removeEventListener('contextmenu', _prevListener!);
    _prevListener = null;
  }
}


