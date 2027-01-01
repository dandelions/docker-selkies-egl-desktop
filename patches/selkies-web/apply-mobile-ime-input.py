from pathlib import Path

path = Path("web/selkies-web-core/lib/input.ts")
source = path.read_text()

keydown_marker = """    _handleKeyDown(event: KeyboardEvent): void {
        this._noteKeyPress(event);
"""
keydown_replacement = """    _handleKeyDown(event: KeyboardEvent): void {
        // The Android Gboard assist field must receive native key events. The
        // input/composition listeners below carry its committed text; stopping
        // keydown here can drop the first Pinyin character after the keyboard opens.
        if (this.keyboardInputAssist && event.target === this.keyboardInputAssist &&
            event.key !== 'Backspace' && event.key !== 'Delete') return;
        this._noteKeyPress(event);
"""
if "The Android Gboard assist field must receive native key events." not in source:
    if keydown_marker not in source:
        raise SystemExit("_handleKeyDown marker not found")
    source = source.replace(keydown_marker, keydown_replacement, 1)

keyup_marker = """    _handleKeyUp(event: KeyboardEvent): void {
        if (this._targetHasClass(event.target, WHITELIST_CLASS)) {
"""
keyup_replacement = """    _handleKeyUp(event: KeyboardEvent): void {
        // Keep the Android Gboard assist field's native keyup path intact.
        if (this.keyboardInputAssist && event.target === this.keyboardInputAssist &&
            event.key !== 'Backspace' && event.key !== 'Delete') return;
        if (this._targetHasClass(event.target, WHITELIST_CLASS)) {
"""
if "Keep the Android Gboard assist field's native keyup path intact." not in source:
    if keyup_marker not in source:
        raise SystemExit("_handleKeyUp marker not found")
    source = source.replace(keyup_marker, keyup_replacement, 1)

assist_path = Path("web/selkies-web-core/lib/virtual-keyboard.ts")
assist_source = assist_path.read_text()
assist_marker = """  field.type = 'search';
"""
assist_replacement = """  field.type = 'text';
"""
if "field.type = 'text';" not in assist_source:
    if assist_marker not in assist_source:
        raise SystemExit("keyboard assist type marker not found")
    assist_source = assist_source.replace(assist_marker, assist_replacement, 1)

path.write_text(source)
assist_path.write_text(assist_source)
