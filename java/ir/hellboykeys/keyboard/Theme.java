package ir.hellboykeys.keyboard;

/**
 * Keyboard palette. Light and dark modes are close replicas of the iOS system keyboard
 * (measured from an iOS 17.2 keyboard screenshot: bg #D0D3DA, white keys, #AAB0BB
 * modifiers, #87898E 1pt key shadows, 5pt corner radius). Hellboy orange (#FF7A18) is
 * used only as a subtle accent on the action (return) key, the active shift arrow and
 * the voice button / recording panel.
 */
public final class Theme {
    public final boolean dark;
    public final int bg;
    public final int key;
    public final int keyShadow;
    public final int modifier;
    public final int modifierShadow;
    public final int keyPressed;
    public final int modifierPressed;
    public final int text;
    public final int icon;
    public final int stripIcon;
    public final int sep;
    public final int accent;
    public final int accentPressed;
    public final int onAccent;
    public final int danger;
    public final int ok;
    public final int popupShadow;
    public final int panelHint;

    private Theme(boolean dark, int bg, int key, int keyShadow, int modifier, int modifierShadow,
                  int keyPressed, int modifierPressed, int text, int icon, int stripIcon, int sep,
                  int accent, int accentPressed, int onAccent, int danger, int ok, int popupShadow,
                  int panelHint) {
        this.dark = dark;
        this.bg = bg;
        this.key = key;
        this.keyShadow = keyShadow;
        this.modifier = modifier;
        this.modifierShadow = modifierShadow;
        this.keyPressed = keyPressed;
        this.modifierPressed = modifierPressed;
        this.text = text;
        this.icon = icon;
        this.stripIcon = stripIcon;
        this.sep = sep;
        this.accent = accent;
        this.accentPressed = accentPressed;
        this.onAccent = onAccent;
        this.danger = danger;
        this.ok = ok;
        this.popupShadow = popupShadow;
        this.panelHint = panelHint;
    }

    public static final Theme LIGHT = new Theme(
            false,
            0xFFD0D3DA, // keyboard background (measured from iOS 17 light keyboard)
            0xFFFFFFFF, // letter key
            0xFF87898E, // 1pt bottom key shadow
            0xFFAAB0BB, // modifier key (shift / delete / 123 / emoji)
            0xFF87898E, // modifier shadow
            0xFFB7BCC5, // letter key while pressed
            0xFFC4C8D0, // modifier while pressed
            0xFF000000, // key label
            0xFF101214, // icon on white keys
            0xFF757A84, // globe / mic icons in the bottom strip
            0x243C3C43, // suggestion separators
            0xFFFF7A18, // Hellboy orange accent (return key, active shift, voice)
            0xFFE8680E, // accent pressed
            0xFF111518, // text on accent (charcoal)
            0xFFFF453A, // recording / error red
            0xFF34C759, // success
            0x33000000, // popup soft shadow
            0xFF6E737C  // panel hint text
    );

    public static final Theme DARK = new Theme(
            true,
            0xFF1B1C1F, // iOS dark keyboard background, nudged to Hellboy charcoal
            0xFF6B6B6D, // letter key
            0xFF0B0B0C, // 1pt bottom key shadow
            0xFF47474A, // modifier key
            0xFF0B0B0C, // modifier shadow
            0xFF8A8A8E, // letter key while pressed
            0xFF5D5D61, // modifier while pressed
            0xFFFFFFFF, // key label
            0xFFFFFFFF, // icon on white keys
            0xFF8E8E93, // globe / mic icons in the bottom strip
            0x24FFFFFF, // suggestion separators
            0xFFFF7A18, // Hellboy orange accent
            0xFFE8680E, // accent pressed
            0xFF111518, // text on accent
            0xFFFF453A, // recording / error red
            0xFF30D158, // success
            0x66000000, // popup soft shadow
            0xFF9A9FA8  // panel hint text
    );

    public static Theme of(boolean dark) {
        return dark ? DARK : LIGHT;
    }
}
