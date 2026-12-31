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
        if (this.keyboardInputAssist && event.target === this.keyboardInputAssist) return;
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
        if (this.keyboardInputAssist && event.target === this.keyboardInputAssist) return;
        if (this._targetHasClass(event.target, WHITELIST_CLASS)) {
"""
if "Keep the Android Gboard assist field's native keyup path intact." not in source:
    if keyup_marker not in source:
        raise SystemExit("_handleKeyUp marker not found")
    source = source.replace(keyup_marker, keyup_replacement, 1)

mobile_marker = """        const value = field.value || "";
        if (this.isComposing && !value) return;
        this._assistTyped = this._streamTextDiff(this._assistTyped, value);
        if (!this.isComposing) this._resetAssist();
"""
mobile_replacement = """        const value = field.value || "";
        // Gboard can emit insertCompositionText before compositionstart reaches
        // this handler. Keep the preedit alive until compositionend; clearing
        // it here aborts the first Pinyin syllable after the keyboard opens.
        const assistComposition = this._assistComposing || event.isComposing === true ||
            event.inputType === 'insertCompositionText' || event.inputType === 'deleteCompositionText';
        if (assistComposition) {
            this.isComposing = true;
            this._assistComposing = true;
        }
        if (this.isComposing && !value) return;
        this._assistTyped = this._streamTextDiff(this._assistTyped, value);
        if (!this.isComposing && !assistComposition) this._resetAssist();
"""
if "const assistComposition = this._assistComposing" not in source:
    if mobile_marker not in source:
        raise SystemExit("_handleMobileInput marker not found")
    source = source.replace(mobile_marker, mobile_replacement, 1)

focus_marker = """    /** Focus change on the assist field: the dashboards empty it without an input event, and a blur abandons a composition without an end. */
    _assistFocusChange(): void {
        if (this._assistComposing) {
            this._assistComposing = false;
            this.isComposing = false;
        }
        this._assistTyped = "";
    }
"""
focus_replacement = """    /** Focus change on the assist field: only blur abandons a composition. */
    _assistFocusChange(event: FocusEvent): void {
        if (event.type === 'focus') return;
        if (this._assistComposing) {
            this._assistComposing = false;
            this.isComposing = false;
        }
        this._assistTyped = "";
    }
"""
if "only blur abandons a composition" not in source:
    if focus_marker not in source:
        raise SystemExit("_assistFocusChange marker not found")
    source = source.replace(focus_marker, focus_replacement, 1)

path.write_text(source)
