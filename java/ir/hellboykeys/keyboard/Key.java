package ir.hellboykeys.keyboard;

import android.graphics.RectF;

/** One key of the keyboard. Rects are recomputed in pixels by KeyboardView on layout. */
final class Key {
    static final int T_CHAR = 0;
    static final int T_SHIFT = 1;
    static final int T_BACKSPACE = 2;
    static final int T_RETURN = 3;
    static final int T_SPACE = 4;
    static final int T_TO_NUMBERS = 5;
    static final int T_TO_SYMBOLS = 6;
    static final int T_TO_LETTERS = 7;
    static final int T_EMOJI = 8;
    static final int T_EMOJI_ITEM = 9;

    int type = T_CHAR;
    String label = "";
    String text = "";          // committed text for T_CHAR / T_EMOJI_ITEM
    String[] alts;             // long-press alternates: index 0 is the key itself for letters
    String altCommit;          // optional separate commit text for a single-alt popup (ZWNJ)
    boolean modifier;          // drawn with modifier background (shift, delete, 123, emoji)
    boolean wide;              // wider key (shift/delete)
    boolean isLetter;          // latin/persian letter (gets key popup when pressed)
    boolean emojiItem;
    final RectF rect = new RectF();
    float radius;

    boolean pressed;
    boolean shiftActive;
    int pressedPointerId = -1;

    void set(float l, float t, float r, float b, float radius) {
        rect.set(l, t, r, b);
        this.radius = radius;
    }

    boolean contains(float x, float y) {
        return x >= rect.left && x <= rect.right && y >= rect.top && y <= rect.bottom;
    }
}
