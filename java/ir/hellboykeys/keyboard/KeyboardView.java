package ir.hellboykeys.keyboard;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Rect;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.media.AudioManager;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.AttributeSet;
import android.util.Log;
import android.view.HapticFeedbackConstants;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowInsets;

import java.util.ArrayList;
import java.util.List;

/**
 * The whole HellboyKeys keyboard: iOS-style key grid rendered directly on a Canvas.
 *
 * Geometry is derived from an iOS 17.2 system keyboard screenshot measured at a 390pt-wide
 * reference: letter key 33 x 45.2pt, gap 6pt, side inset 3pt, row pitch 56.2pt,
 * corner radius 5pt, 1pt bottom key shadow, 44pt prediction bar and the Face ID strip
 * under the keys that carries the globe (left) and dictation microphone (right).
 */
public class KeyboardView extends View {
    private static final String TAG = "HellboyKeys";

    // ---- pages
    public static final int PAGE_LETTERS = 0;
    public static final int PAGE_NUMBERS = 1;
    public static final int PAGE_SYMBOLS = 2;
    public static final int PAGE_EMOJI = 3;

    // ---- languages
    public static final int LANG_EN = 0;
    public static final int LANG_FA = 1;

    // ---- voice overlay states
    public static final int VOICE_IDLE = 0;
    public static final int VOICE_PREPARING = 1;
    public static final int VOICE_LISTENING = 2;
    public static final int VOICE_WORKING = 3;
    public static final int VOICE_MESSAGE = 4;

    public interface Listener {
        void onCommit(String text);
        void onSpace();
        void onBackspace();
        void onEnter();
        void onShiftChanged(boolean shifted);
        void onLanguageSwitch();
        void onSuggestion(String word);
        void onVoiceMicDown();
        void onVoiceMicUp(long heldMs);
        void onVoiceStop();
        void onVoiceCancel();
        void onVoicePermissionNeeded();
    }

    private Listener listener;

    // ---- geometry (px)
    private int viewW, viewH;
    private int bottomInset;
    private float u;          // px per reference point (pt)
    private float contentW, xOff;
    private float suggestH, rowsTop, keyH, rowPitch, stripTop, stripH, baseH;
    private float gap, side, keyW;

    // ---- paints & fonts
    private final Paint pFill = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint pText = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint pStroke = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint pSep = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Rect tmpBounds = new Rect();
    private final Path tmpPath = new Path();
    private Typeface tfEnMed, tfEnSemi, tfEnReg, tfFaMed, tfFaSemi, tfFaReg;
    private Typeface lastTypeface;

    // ---- state
    private Theme theme = Theme.LIGHT;
    private boolean darkRequested;
    private int language = LANG_EN;
    private int page = PAGE_LETTERS;
    private int shiftLevel;      // 0 off, 1 one-shot, 2 caps lock
    private boolean autoShift;
    private long lastShiftTap;
    private boolean haptic = true, sound = true;
    private AudioManager audioManager;

    private final List<Key> keys = new ArrayList<>(64);
    private Key activeKey;
    private Key spaceKey, shiftKey, backspaceKey, emojiKey;
    private String[] suggestions = new String[]{"", "", ""};
    private int pressedSuggestion = -1;

    // ---- popup / alternates
    private long popupT0;
    private boolean popupVisible;
    private boolean altOpen;
    private int altIndex;
    private int altCount;
    private float altLeft, altCellW, altTotalW;
    private float altAnchorX;
    private float lastTouchX;
    private String[] altLabels;
    private final RectF altRect = new RectF();

    private final Handler handler = new Handler(Looper.getMainLooper());
    private int repeatCount;
    private long downTime;
    private boolean micHeld;
    private long micDownTime;
    private int stripPressed; // 1 globe, 2 mic
    private int overlayBtnPressed; // 1 cancel, 2 stop

    // ---- voice panel
    private int voiceState = VOICE_IDLE;
    private String voiceStatus = "";
    private boolean voiceStatusError;
    private String voicePartial = "";
    private boolean voiceTapMode;
    private final float[] levels = new float[31];
    private final RectF cancelRect = new RectF();
    private final RectF stopRect = new RectF();
    private final RectF globeZone = new RectF();
    private final RectF micZone = new RectF();
    private boolean voiceAnimRunning;

    // ---- space flash (language switch feedback like iOS)
    private String spaceFlash;
    private long spaceFlashUntil;

    // ---- draw stats
    private long drawCount, drawNanos;

    private static final String[] EMOJIS = {
            "\uD83D\uDE00", "\uD83D\uDE01", "\uD83D\uDE02", "\uD83E\uDD23", "\uD83D\uDE0A", "\uD83D\uDE0D",
            "\uD83D\uDE18", "\uD83D\uDE0E", "\uD83E\uDD29", "\uD83E\uDD73", "\uD83D\uDE22", "\uD83D\uDE2D",
            "\uD83D\uDE21", "\uD83E\uDD14", "\uD83D\uDE42", "\uD83D\uDE34", "\uD83D\uDC4D", "\uD83D\uDE4F",
            "\uD83D\uDD25", "\u2764\uFE0F", "\uD83D\uDCAF", "\uD83C\uDF89", "\u2728\uFE0F", "\uD83D\uDE80"
    };

    private final Runnable repeatRunnable = new Runnable() {
        @Override
        public void run() {
            if (activeKey != null && activeKey.type == Key.T_BACKSPACE) {
                doBackspace();
                repeatCount++;
                long delay;
                if (repeatCount < 8) delay = 85;
                else delay = 45;
                if (repeatCount > 20) doBackspace();
                handler.postDelayed(this, delay);
            }
        }
    };

    private final Runnable longPressRunnable = new Runnable() {
        @Override
        public void run() {
            if (activeKey != null && activeKey.alts != null && activeKey.alts.length > 0) {
                openAlts(activeKey, lastTouchX);
            }
        }
    };

    private final Runnable voiceAnimRunnable = new Runnable() {
        @Override
        public void run() {
            if (voiceState == VOICE_IDLE) {
                voiceAnimRunning = false;
                return;
            }
            invalidate();
            handler.postDelayed(this, 64);
        }
    };

    public KeyboardView(Context context) {
        this(context, null);
    }

    public KeyboardView(Context context, AttributeSet attrs) {
        super(context, attrs);
        pFill.setStyle(Paint.Style.FILL);
        pText.setTextAlign(Paint.Align.CENTER);
        pStroke.setStyle(Paint.Style.STROKE);
        pStroke.setStrokeCap(Paint.Cap.ROUND);
        pStroke.setStrokeJoin(Paint.Join.ROUND);
        pSep.setStyle(Paint.Style.STROKE);
        pSep.setStrokeCap(Paint.Cap.ROUND);
        audioManager = (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
        loadFonts(context);
        setFocusable(false);
        setFocusableInTouchMode(false);
    }

    private void loadFonts(Context ctx) {
        try {
            tfEnMed = Typeface.createFromAsset(ctx.getAssets(), "fonts/Inter-Medium.ttf");
            tfEnSemi = Typeface.createFromAsset(ctx.getAssets(), "fonts/Inter-SemiBold.ttf");
            tfEnReg = Typeface.createFromAsset(ctx.getAssets(), "fonts/Inter-Regular.ttf");
            tfFaMed = Typeface.createFromAsset(ctx.getAssets(), "fonts/Vazirmatn-Medium.ttf");
            tfFaSemi = Typeface.createFromAsset(ctx.getAssets(), "fonts/Vazirmatn-SemiBold.ttf");
            tfFaReg = Typeface.createFromAsset(ctx.getAssets(), "fonts/Vazirmatn-Regular.ttf");
        } catch (Throwable t) {
            Log.w(TAG, "font load failed", t);
            tfEnMed = tfEnSemi = tfEnReg = tfFaMed = tfFaSemi = tfFaReg = Typeface.DEFAULT;
        }
    }

    // ------------------------------------------------------------------ public API

    public void setListener(Listener l) {
        listener = l;
    }

    public void setFeedback(boolean haptic, boolean sound) {
        this.haptic = haptic;
        this.sound = sound;
    }

    public void setTheme(Theme t, boolean dark) {
        this.theme = t;
        this.darkRequested = dark;
        invalidate();
    }

    public int getLanguage() {
        return language;
    }

    public void setLanguage(int lang) {
        if (lang != LANG_EN && lang != LANG_FA) return;
        if (this.language == lang && page == PAGE_LETTERS) return;
        this.language = lang;
        this.page = PAGE_LETTERS;
        this.shiftLevel = 0;
        this.autoShift = false;
        clearTransient();
        rebuildKeys();
        invalidate();
    }

    public void setInitialPage(int p) {
        page = p;
        clearTransient();
        rebuildKeys();
        invalidate();
    }

    public boolean isShifted() {
        if (language != LANG_EN) return false;
        return shiftLevel == 2 || shiftLevel == 1 || (shiftLevel == 0 && autoShift);
    }

    /** Called by the service whenever the text context changes (sentence start etc.). */
    public void setAutoShift(boolean v) {
        if (language != LANG_EN) v = false;
        if (autoShift != v) {
            autoShift = v;
            if (page == PAGE_LETTERS) rebuildKeys();
            invalidate();
        }
    }

    public void setSuggestions(String[] s) {
        String a = s != null && s.length > 0 && s[0] != null ? s[0] : "";
        String b = s != null && s.length > 1 && s[1] != null ? s[1] : "";
        String c = s != null && s.length > 2 && s[2] != null ? s[2] : "";
        if (a.equals(suggestions[0]) && b.equals(suggestions[1]) && c.equals(suggestions[2])) return;
        suggestions[0] = a;
        suggestions[1] = b;
        suggestions[2] = c;
        pressedSuggestion = -1;
        invalidate();
    }

    public void showSpaceFlash(String text) {
        spaceFlash = text;
        spaceFlashUntil = SystemClock.uptimeMillis() + 1300;
        invalidate();
        handler.postDelayed(new Runnable() {
            @Override
            public void run() {
                invalidate();
            }
        }, 1350);
    }

    public void resetForNewInput() {
        shiftLevel = 0;
        autoShift = false;
        clearTransient();
        if (page != PAGE_LETTERS) page = PAGE_LETTERS;
        rebuildKeys();
        invalidate();
    }

    // ---- voice overlay API (called by the service on the main thread)
    public void setVoiceState(int state, String status, boolean error) {
        voiceState = state;
        voiceStatus = status == null ? "" : status;
        voiceStatusError = error;
        if (state == VOICE_IDLE) {
            voicePartial = "";
            voiceTapMode = false;
            overlayBtnPressed = 0;
        }
        if (state != VOICE_IDLE && !voiceAnimRunning) {
            voiceAnimRunning = true;
            handler.post(voiceAnimRunnable);
        }
        invalidate();
    }

    public int getVoiceState() {
        return voiceState;
    }

    public void setVoiceTapMode(boolean tap) {
        voiceTapMode = tap;
        invalidate();
    }

    public void setVoicePartial(String text) {
        voicePartial = text == null ? "" : text;
        invalidate();
    }

    public void pushVoiceLevel(float level) {
        if (level < 0) level = 0;
        if (level > 1) level = 1;
        System.arraycopy(levels, 1, levels, 0, levels.length - 1);
        levels[levels.length - 1] = level;
        invalidate();
    }

    public boolean isVoiceActive() {
        return voiceState != VOICE_IDLE;
    }

    // ------------------------------------------------------------------ measuring

    private void computeMetrics(int width) {
        float density = getResources().getDisplayMetrics().density;
        float maxContent = 470f * density;
        contentW = Math.min(width, maxContent);
        xOff = (width - contentW) / 2f;
        u = contentW / 390f;
        gap = 6f * u;
        side = 3f * u;
        keyW = 33f * u;
        suggestH = 44f * u;
        rowsTop = 48f * u;
        keyH = 45.2f * u;
        rowPitch = 56.2f * u;
        stripTop = rowsTop + 3f * rowPitch + keyH + 5f * u;
        stripH = 26f * u;
        baseH = stripTop + stripH;
    }

    @Override
    protected void onMeasure(int widthMeasureSpec, int heightMeasureSpec) {
        int w = MeasureSpec.getSize(widthMeasureSpec);
        computeMetrics(w);
        viewW = w;
        int h = Math.round(baseH + bottomInset);
        setMeasuredDimension(w, h);
    }

    @Override
    protected void onSizeChanged(int w, int h, int oldw, int oldh) {
        super.onSizeChanged(w, h, oldw, oldh);
        viewW = w;
        viewH = h;
        computeMetrics(w);
        rebuildKeys();
    }

    @Override
    public WindowInsets onApplyWindowInsets(WindowInsets insets) {
        int b = insets.getSystemWindowInsetBottom();
        if (b != bottomInset) {
            bottomInset = b;
            requestLayout();
        }
        return insets;
    }

    // ------------------------------------------------------------------ layout building

    private void clearTransient() {
        popupVisible = false;
        altOpen = false;
        activeKey = null;
        pressedSuggestion = -1;
        overlayBtnPressed = 0;
        micHeld = false;
        stripPressed = 0;
        handler.removeCallbacks(longPressRunnable);
        handler.removeCallbacks(repeatRunnable);
    }

    private Key newKey(int type, String label, String text, boolean modifier, boolean wide) {
        Key k = new Key();
        k.type = type;
        k.label = label;
        k.text = text;
        k.modifier = modifier;
        k.wide = wide;
        return k;
    }

    private void place(Key k, float l, float t, float w, float h) {
        k.set(l, t, l + w, t + h, 5f * u);
    }

    private static boolean hasFa(String s) {
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if ((c >= 0x0600 && c <= 0x06FF) || c == 0x200C) return true;
        }
        return false;
    }

    private static String faDigits(String s) {
        StringBuilder sb = new StringBuilder(s.length());
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c >= '0' && c <= '9') sb.append((char) ('\u06F0' + (c - '0')));
            else sb.append(c);
        }
        return sb.toString();
    }

    private String altStringFor(Key k) {
        if (k.alts == null) return null;
        return null;
    }

    private void rebuildKeys() {
        keys.clear();
        spaceKey = shiftKey = backspaceKey = emojiKey = null;
        if (viewW == 0) return;
        if (page == PAGE_LETTERS && language == LANG_FA) buildPersianLetters();
        else if (page == PAGE_LETTERS) buildEnglishLetters();
        else if (page == PAGE_NUMBERS) buildNumbers();
        else if (page == PAGE_SYMBOLS) buildSymbols();
        else buildEmoji();

        // strip hit zones
        globeZone.set(xOff, stripTop - 6f * u, xOff + 58f * u, baseH);
        micZone.set(xOff + contentW - 58f * u, stripTop - 6f * u, xOff + contentW, baseH);
    }

    private void addCharRow(String chars, boolean letters) {
        int n = chars.length();
        float total = contentW - 2f * side;
        float kw = (total - (n - 1) * gap) / n;
        float y = rowsTop;
        float x = xOff + side;
        for (int i = 0; i < n; i++) {
            char ch = chars.charAt(i);
            String s = String.valueOf(ch);
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            k.isLetter = letters;
            k.alts = alternatesFor(s, letters);
            place(k, x, y, kw, keyH);
            keys.add(k);
            x += kw + gap;
        }
    }

    private String[] alternatesFor(String label, boolean englishLetter) {
        if (!englishLetter) {
            switch (label) {
                case "ا": return new String[]{"ا", "آ", "أ", "إ"};
                case "ی": return new String[]{"ی", "ئ"};
                case "ک": return new String[]{"ک", "ك"};
                case "ه": return new String[]{"ه", "ة"};
                case "و": return new String[]{"و", "ؤ"};
                case ".": return new String[]{".", "…"};
                default: return null;
            }
        }
        String lower = label.toLowerCase();
        String acc = null;
        switch (lower) {
            case "a": acc = "á à â ä æ"; break;
            case "e": acc = "é è ê ë"; break;
            case "i": acc = "í ì î ï"; break;
            case "o": acc = "ó ò ô ö ø"; break;
            case "u": acc = "ú ù û ü"; break;
            case "c": acc = "ç"; break;
            case "n": acc = "ñ"; break;
            case "s": acc = "ß"; break;
            case "y": acc = "ý ÿ"; break;
            default: return null;
        }
        String[] rest = acc.split(" ");
        String base = isShifted() ? label.toUpperCase() : lower;
        String[] out = new String[rest.length + 1];
        out[0] = base;
        for (int i = 0; i < rest.length; i++) {
            out[i + 1] = isShifted() ? rest[i].toUpperCase() : rest[i];
        }
        return out;
    }

    private void addBottomRow(String numbersLabel, boolean withEmojiKey, boolean withBackspace) {
        float y = rowsTop + 3f * rowPitch;
        float x = xOff + side;
        float wLeft = 47.5f * u;
        Key left = newKey(Key.T_TO_NUMBERS, numbersLabel, "", true, false);
        place(left, x, y, wLeft, keyH);
        keys.add(left);
        x += wLeft + gap;
        if (withEmojiKey) {
            emojiKey = newKey(Key.T_EMOJI, "", "", true, false);
            place(emojiKey, x, y, wLeft, keyH);
            keys.add(emojiKey);
            x += wLeft + gap;
        }
        float wRight = withBackspace ? 44.9f * u : 97.4f * u;
        float rightStart = xOff + contentW - side - wRight;
        // space
        spaceKey = newKey(Key.T_SPACE, language == LANG_FA ? "فاصله" : "space", " ", false, false);
        if (language == LANG_FA) {
            spaceKey.alts = new String[]{"نیم‌فاصله"};
            spaceKey.altCommit = "\u200C";
        }
        place(spaceKey, x, y, rightStart - gap - x, keyH);
        keys.add(spaceKey);
        if (withBackspace) {
            backspaceKey = newKey(Key.T_BACKSPACE, "", "", true, true);
            place(backspaceKey, xOff + contentW - side - wRight, y, wRight, keyH);
            keys.add(backspaceKey);
            float retX = xOff + contentW - side - 97.4f * u;
            Key ret = newKey(Key.T_RETURN, language == LANG_FA ? "بازگشت" : "return", "\n", true, false);
            place(ret, retX, y, 97.4f * u, keyH);
            // space must end before return
            spaceKey.set(spaceKey.rect.left, y, retX - gap, y + keyH, 5f * u);
            keys.add(ret);
        } else {
            Key ret = newKey(Key.T_RETURN, language == LANG_FA ? "بازگشت" : "return", "\n", true, false);
            place(ret, xOff + contentW - side - wRight, y, wRight, keyH);
            keys.add(ret);
        }
    }

    private void buildEnglishLetters() {
        boolean up = isShifted();
        float y0 = rowsTop;
        // row 0: q w e r t y u i o p
        String r0 = "qwertyuiop";
        float x = xOff + side;
        for (int i = 0; i < r0.length(); i++) {
            String lower = String.valueOf(r0.charAt(i));
            String s = up ? lower.toUpperCase() : lower;
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            k.isLetter = true;
            k.alts = alternatesFor(s, true);
            place(k, x, y0, keyW, keyH);
            keys.add(k);
            x += keyW + gap;
        }
        // row 1: a s d f g h j k l (centered)
        String r1 = "asdfghjkl";
        float total1 = 9 * keyW + 8 * gap;
        x = xOff + (contentW - total1) / 2f;
        float y1 = rowsTop + rowPitch;
        for (int i = 0; i < r1.length(); i++) {
            String lower = String.valueOf(r1.charAt(i));
            String s = up ? lower.toUpperCase() : lower;
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            k.isLetter = true;
            k.alts = alternatesFor(s, true);
            place(k, x, y1, keyW, keyH);
            keys.add(k);
            x += keyW + gap;
        }
        // row 2: shift, z x c v b n m, delete
        float y2 = rowsTop + 2f * rowPitch;
        float wideW = 44.9f * u;
        shiftKey = newKey(Key.T_SHIFT, "", "", true, true);
        shiftKey.shiftActive = isShifted();
        place(shiftKey, xOff + side, y2, wideW, keyH);
        keys.add(shiftKey);
        String r2 = "zxcvbnm";
        float total2 = 7 * keyW + 6 * gap;
        x = xOff + (contentW - total2) / 2f;
        for (int i = 0; i < r2.length(); i++) {
            String lower = String.valueOf(r2.charAt(i));
            String s = up ? lower.toUpperCase() : lower;
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            k.isLetter = true;
            k.alts = alternatesFor(s, true);
            place(k, x, y2, keyW, keyH);
            keys.add(k);
            x += keyW + gap;
        }
        Key del = newKey(Key.T_BACKSPACE, "", "", true, true);
        place(del, xOff + contentW - side - wideW, y2, wideW, keyH);
        backspaceKey = del;
        keys.add(del);
        // row 3
        addBottomRow("123", true, false);
    }

    private void buildPersianLetters() {
        // row 0: 12 letters
        String r0 = "ضصثقفغعهخحجچ";
        float kw0 = (contentW - 2f * side - 11f * gap) / 12f;
        float x = xOff + side;
        for (int i = 0; i < r0.length(); i++) {
            String s = String.valueOf(r0.charAt(i));
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            k.isLetter = true;
            k.alts = alternatesFor(s, false);
            place(k, x, rowsTop, kw0, keyH);
            keys.add(k);
            x += kw0 + gap;
        }
        // row 1: 11 letters
        String r1 = "شسیبلاتنمکگ";
        float kw1 = (contentW - 2f * side - 10f * gap) / 11f;
        x = xOff + side;
        float y1 = rowsTop + rowPitch;
        for (int i = 0; i < r1.length(); i++) {
            String s = String.valueOf(r1.charAt(i));
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            k.isLetter = true;
            k.alts = alternatesFor(s, false);
            place(k, x, y1, kw1, keyH);
            keys.add(k);
            x += kw1 + gap;
        }
        // row 2: 10 keys + delete
        String r2 = "ظطژزرذدپو.";
        float y2 = rowsTop + 2f * rowPitch;
        float delW = 44.9f * u;
        float kw2 = (contentW - 2f * side - delW - 10f * gap) / 10f;
        x = xOff + side;
        for (int i = 0; i < r2.length(); i++) {
            String s = String.valueOf(r2.charAt(i));
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            k.isLetter = s.charAt(0) >= 0x0600;
            k.alts = alternatesFor(s, false);
            place(k, x, y2, kw2, keyH);
            keys.add(k);
            x += kw2 + gap;
        }
        Key del = newKey(Key.T_BACKSPACE, "", "", true, true);
        place(del, xOff + contentW - side - delW, y2, delW, keyH);
        backspaceKey = del;
        keys.add(del);
        // row 3
        addBottomRow(faDigits("123"), true, false);
    }

    private void buildNumbers() {
        boolean fa = language == LANG_FA;
        float y0 = rowsTop;
        String r0 = "1234567890";
        float x = xOff + side;
        for (int i = 0; i < r0.length(); i++) {
            String s = String.valueOf(r0.charAt(i));
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            place(k, x, y0, keyW, keyH);
            keys.add(k);
            x += keyW + gap;
        }
        String[] r1 = fa
                ? new String[]{"-", "/", ":", "؛", "(", ")", "$", "@", "«", "»"}
                : new String[]{"-", "/", ":", ";", "(", ")", "$", "&", "@", "\""};
        float y1 = rowsTop + rowPitch;
        x = xOff + side;
        for (String s : r1) {
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            place(k, x, y1, keyW, keyH);
            keys.add(k);
            x += keyW + gap;
        }
        // row 2: [#+=] + 5 punctuation + delete
        float y2 = rowsTop + 2f * rowPitch;
        float wideW = 44.9f * u;
        Key sym = newKey(Key.T_TO_SYMBOLS, "#+=", "", true, true);
        place(sym, xOff + side, y2, wideW, keyH);
        keys.add(sym);
        String[] mid = fa
                ? new String[]{".", "،", "؟", "!", ","}
                : new String[]{".", ",", "?", "!", "'"};
        float totalMid = 5 * keyW + 4 * gap;
        x = xOff + (contentW - totalMid) / 2f;
        for (String s : mid) {
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            k.alts = alternatesFor(s, false);
            place(k, x, y2, keyW, keyH);
            keys.add(k);
            x += keyW + gap;
        }
        Key del = newKey(Key.T_BACKSPACE, "", "", true, true);
        place(del, xOff + contentW - side - wideW, y2, wideW, keyH);
        backspaceKey = del;
        keys.add(del);
        // row 3: [ABC] space return
        addLettersBottomRow();
    }

    private void buildSymbols() {
        boolean fa = language == LANG_FA;
        String[] r0 = {"[", "]", "{", "}", "#", "%", "^", "*", "+", "="};
        float x = xOff + side;
        for (String s : r0) {
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            place(k, x, rowsTop, keyW, keyH);
            keys.add(k);
            x += keyW + gap;
        }
        String[] r1 = {"_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"};
        x = xOff + side;
        float y1 = rowsTop + rowPitch;
        for (String s : r1) {
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            place(k, x, y1, keyW, keyH);
            keys.add(k);
            x += keyW + gap;
        }
        float y2 = rowsTop + 2f * rowPitch;
        float wideW = 44.9f * u;
        Key num = newKey(Key.T_TO_NUMBERS, fa ? faDigits("123") : "123", "", true, true);
        place(num, xOff + side, y2, wideW, keyH);
        keys.add(num);
        String[] mid = fa
                ? new String[]{".", "،", "؟", "!", "٬"}
                : new String[]{".", ",", "?", "!", "'"};
        float totalMid = 5 * keyW + 4 * gap;
        x = xOff + (contentW - totalMid) / 2f;
        for (String s : mid) {
            Key k = newKey(Key.T_CHAR, s, s, false, false);
            k.alts = alternatesFor(s, false);
            place(k, x, y2, keyW, keyH);
            keys.add(k);
            x += keyW + gap;
        }
        Key del = newKey(Key.T_BACKSPACE, "", "", true, true);
        place(del, xOff + contentW - side - wideW, y2, wideW, keyH);
        backspaceKey = del;
        keys.add(del);
        addLettersBottomRow();
    }

    private void addLettersBottomRow() {
        float y = rowsTop + 3f * rowPitch;
        float x = xOff + side;
        Key abc = newKey(Key.T_TO_LETTERS, language == LANG_FA ? "ابج" : "ABC", "", true, false);
        float wAbc = 88f * u;
        place(abc, x, y, wAbc, keyH);
        keys.add(abc);
        x += wAbc + gap;
        float wRet = 97.4f * u;
        float retX = xOff + contentW - side - wRet;
        spaceKey = newKey(Key.T_SPACE, language == LANG_FA ? "فاصله" : "space", " ", false, false);
        if (language == LANG_FA) {
            spaceKey.alts = new String[]{"نیم‌فاصله"};
            spaceKey.altCommit = "\u200C";
        }
        place(spaceKey, x, y, retX - gap - x, keyH);
        keys.add(spaceKey);
        Key ret = newKey(Key.T_RETURN, language == LANG_FA ? "بازگشت" : "return", "\n", true, false);
        place(ret, retX, y, wRet, keyH);
        keys.add(ret);
    }

    private void buildEmoji() {
        int cols = 6, rows = 4;
        float gridLeft = xOff + side;
        float cellW = (contentW - 2f * side) / cols;
        float gridTop = rowsTop;
        float gridH = 3f * rowPitch - 2f * u;
        float cellH = gridH / rows;
        for (int i = 0; i < EMOJIS.length && i < cols * rows; i++) {
            int r = i / cols, c = i % cols;
            Key k = newKey(Key.T_EMOJI_ITEM, EMOJIS[i], EMOJIS[i], false, false);
            k.emojiItem = true;
            k.set(gridLeft + c * cellW, gridTop + r * cellH,
                    gridLeft + (c + 1) * cellW, gridTop + (r + 1) * cellH, 8f * u);
            keys.add(k);
        }
        // bottom row: ABC, space, delete
        float y = rowsTop + 3f * rowPitch;
        float x = xOff + side;
        float wAbc = 47.5f * u;
        Key abc = newKey(Key.T_TO_LETTERS, language == LANG_FA ? "ابج" : "ABC", "", true, false);
        place(abc, x, y, wAbc, keyH);
        keys.add(abc);
        x += wAbc + gap;
        float wideW = 44.9f * u;
        float delX = xOff + contentW - side - wideW;
        spaceKey = newKey(Key.T_SPACE, language == LANG_FA ? "فاصله" : "space", " ", false, false);
        place(spaceKey, x, y, delX - gap - x, keyH);
        keys.add(spaceKey);
        Key del = newKey(Key.T_BACKSPACE, "", "", true, true);
        place(del, delX, y, wideW, keyH);
        backspaceKey = del;
        keys.add(del);
    }

    // ------------------------------------------------------------------ drawing

    @Override
    protected void onDraw(Canvas canvas) {
        long t0 = System.nanoTime();
        canvas.drawColor(theme.bg);
        if (voiceState != VOICE_IDLE) {
            drawVoicePanel(canvas);
            drawStrip(canvas);
        } else {
            drawSuggestions(canvas);
            for (int i = 0; i < keys.size(); i++) {
                drawKey(canvas, keys.get(i));
            }
            drawPopups(canvas);
            drawStrip(canvas);
        }
        drawNanos += System.nanoTime() - t0;
        drawCount++;
        if (drawCount % 150 == 0) {
            Log.d(TAG, "draw avg " + String.format(java.util.Locale.US, "%.2f", (drawNanos / (double) drawCount) / 1e6)
                    + " ms over " + drawCount + " frames");
            drawNanos = 0;
            drawCount = 0;
        }
    }

    private void setTextPaint(Typeface tf, float size, int color) {
        if (lastTypeface != tf) {
            pText.setTypeface(tf);
            lastTypeface = tf;
        }
        pText.setTextSize(size);
        pText.setColor(color);
    }

    private void drawCenteredText(Canvas c, String s, float cx, float cy) {
        if (s == null || s.isEmpty()) return;
        pText.getTextBounds(s, 0, s.length(), tmpBounds);
        float baseline = cy - (tmpBounds.top + tmpBounds.bottom) / 2f;
        c.drawText(s, cx, baseline, pText);
    }

    private void drawKey(Canvas c, Key k) {
        float r = k.radius;
        if (k.emojiItem) {
            if (k.pressed) {
                pFill.setColor(0x22FF7A18);
                c.drawRoundRect(k.rect.left, k.rect.top, k.rect.right, k.rect.bottom, r, r, pFill);
            }
            setTextPaint(Typeface.DEFAULT, 30f * u, theme.text);
            drawCenteredText(c, k.label, k.rect.centerX(), k.rect.centerY());
            return;
        }
        float sh = 1f * u;
        int body, shadow;
        boolean accent = k.type == Key.T_RETURN;
        boolean shiftOn = k.type == Key.T_SHIFT && k.shiftActive;
        if (accent) {
            body = k.pressed ? theme.accentPressed : theme.accent;
            shadow = 0x55E8680E;
        } else if (shiftOn) {
            body = k.pressed ? theme.keyPressed : theme.key;
            shadow = theme.keyShadow;
        } else if (k.modifier) {
            body = k.pressed ? theme.modifierPressed : theme.modifier;
            shadow = theme.modifierShadow;
        } else {
            body = k.pressed ? theme.keyPressed : theme.key;
            shadow = theme.keyShadow;
        }
        pFill.setColor(shadow);
        c.drawRoundRect(k.rect.left, k.rect.top + sh, k.rect.right, k.rect.bottom + sh, r, r, pFill);
        pFill.setColor(body);
        c.drawRoundRect(k.rect.left, k.rect.top, k.rect.right, k.rect.bottom, r, r, pFill);

        float cx = k.rect.centerX();
        float cy = k.rect.centerY();
        switch (k.type) {
            case Key.T_CHAR: {
                boolean fa = hasFa(k.label);
                if (fa) {
                    setTextPaint(k.isLetter ? tfFaMed : tfFaMed, (k.isLetter ? 21.5f : 20.5f) * u, theme.text);
                } else {
                    setTextPaint(k.isLetter ? tfEnReg : tfEnMed, (k.isLetter ? 25f : 22.5f) * u, theme.text);
                }
                drawCenteredText(c, k.label, cx, cy - 0.2f * u);
                break;
            }
            case Key.T_TO_NUMBERS:
            case Key.T_TO_SYMBOLS:
            case Key.T_TO_LETTERS: {
                boolean fa = hasFa(k.label);
                setTextPaint(fa ? tfFaMed : tfEnMed, (fa ? 15.5f : 16.5f) * u, theme.text);
                drawCenteredText(c, k.label, cx, cy);
                break;
            }
            case Key.T_SPACE: {
                String lbl = k.label;
                boolean flash = spaceFlash != null && SystemClock.uptimeMillis() < spaceFlashUntil;
                if (flash) lbl = spaceFlash;
                boolean fa = hasFa(lbl);
                setTextPaint(fa ? tfFaMed : (flash ? tfEnSemi : tfEnMed), 16.5f * u, theme.text);
                drawCenteredText(c, lbl, cx, cy);
                break;
            }
            case Key.T_RETURN: {
                boolean fa = hasFa(k.label);
                setTextPaint(fa ? tfFaSemi : tfEnSemi, (fa ? 16f : 16.5f) * u, theme.onAccent);
                drawCenteredText(c, k.label, cx, cy);
                break;
            }
            case Key.T_SHIFT: {
                drawShiftIcon(c, k);
                break;
            }
            case Key.T_BACKSPACE: {
                drawDeleteIcon(c, k);
                break;
            }
            case Key.T_EMOJI: {
                drawSmileyIcon(c, k);
                break;
            }
            default:
                break;
        }
    }

    private void drawShiftIcon(Canvas c, Key k) {
        float cx = k.rect.centerX();
        float cy = k.rect.centerY();
        boolean caps = shiftLevel == 2;
        boolean active = k.shiftActive;
        float dy = caps ? -1.5f * u : 0f;
        tmpPath.reset();
        tmpPath.moveTo(cx, cy - 9.5f * u + dy);
        tmpPath.lineTo(cx + 11f * u, cy + 2.5f * u + dy);
        tmpPath.lineTo(cx + 5.8f * u, cy + 2.5f * u + dy);
        tmpPath.lineTo(cx + 5.8f * u, cy + 9.2f * u + dy);
        tmpPath.lineTo(cx - 5.8f * u, cy + 9.2f * u + dy);
        tmpPath.lineTo(cx - 5.8f * u, cy + 2.5f * u + dy);
        tmpPath.lineTo(cx - 11f * u, cy + 2.5f * u + dy);
        tmpPath.close();
        if (active) {
            pFill.setColor(theme.accent);
            c.drawPath(tmpPath, pFill);
            if (caps) {
                pStroke.setColor(theme.accent);
                pStroke.setStrokeWidth(1.9f * u);
                c.drawLine(cx - 5f * u, cy + 12.2f * u, cx + 5f * u, cy + 12.2f * u, pStroke);
            }
        } else {
            pStroke.setColor(theme.icon);
            pStroke.setStrokeWidth(1.6f * u);
            c.drawPath(tmpPath, pStroke);
        }
    }

    private void drawDeleteIcon(Canvas c, Key k) {
        float cx = k.rect.centerX();
        float cy = k.rect.centerY();
        float w = 22f * u, h = 15f * u;
        float l = cx - w / 2f, t = cy - h / 2f, r = cx + w / 2f, b = cy + h / 2f;
        tmpPath.reset();
        tmpPath.moveTo(r - 1.2f * u, t);
        tmpPath.lineTo(l + 7.5f * u, t);
        tmpPath.lineTo(l + 0.8f * u, cy);
        tmpPath.lineTo(l + 7.5f * u, b);
        tmpPath.lineTo(r - 1.2f * u, b);
        tmpPath.lineTo(r, b - 1.4f * u);
        tmpPath.lineTo(r, t + 1.4f * u);
        tmpPath.close();
        pStroke.setColor(theme.icon);
        pStroke.setStrokeWidth(1.6f * u);
        c.drawPath(tmpPath, pStroke);
        float xs = 3.1f * u;
        float xcx = cx + 1.2f * u;
        c.drawLine(xcx - xs, cy - xs, xcx + xs, cy + xs, pStroke);
        c.drawLine(xcx + xs, cy - xs, xcx - xs, cy + xs, pStroke);
    }

    private void drawSmileyIcon(Canvas c, Key k) {
        float cx = k.rect.centerX();
        float cy = k.rect.centerY();
        pStroke.setColor(theme.icon);
        pStroke.setStrokeWidth(1.7f * u);
        c.drawCircle(cx, cy, 9.2f * u, pStroke);
        pFill.setColor(theme.icon);
        c.drawCircle(cx - 3.3f * u, cy - 2.6f * u, 1.3f * u, pFill);
        c.drawCircle(cx + 3.3f * u, cy - 2.6f * u, 1.3f * u, pFill);
        tmpPath.reset();
        int save = c.save();
        c.translate(cx, cy + 1.2f * u);
        pStroke.setStrokeWidth(1.6f * u);
        c.drawArc(-5.2f * u, -4.6f * u, 5.2f * u, 4.0f * u, 20f, 140f, false, pStroke);
        c.restoreToCount(save);
    }

    private void drawSuggestions(Canvas c) {
        String[] s = suggestions;
        boolean any = !s[0].isEmpty() || !s[1].isEmpty() || !s[2].isEmpty();
        if (!any) return;
        float colW = contentW / 3f;
        boolean rtl = language == LANG_FA;
        for (int i = 0; i < 3; i++) {
            if (s[i].isEmpty()) continue;
            int col = rtl ? 2 - i : i;
            float cx = xOff + colW * col + colW / 2f;
            if (pressedSuggestion == i) {
                pFill.setColor(0x1A808080);
                c.drawRoundRect(xOff + colW * col + 4f * u, 6f * u, xOff + colW * (col + 1) - 4f * u, suggestH - 6f * u,
                        8f * u, 8f * u, pFill);
            }
            boolean fa = hasFa(s[i]);
            setTextPaint(fa ? tfFaMed : tfEnMed, 17f * u, theme.text);
            drawCenteredText(c, s[i], cx, suggestH / 2f);
        }
        pSep.setColor(theme.sep);
        pSep.setStrokeWidth(0.8f * u);
        for (int i = 1; i < 3; i++) {
            float x = xOff + colW * i;
            c.drawLine(x, 13f * u, x, suggestH - 13f * u, pSep);
        }
    }

    private void drawPopups(Canvas c) {
        if (activeKey == null) return;
        long now = SystemClock.uptimeMillis();
        float bh = 54f * u;
        if (altOpen) {
            // alternate strip bubble
            float bottom = activeKey.rect.top - 1f * u;
            float top = bottom - bh;
            altRect.set(altLeft, top, altLeft + altTotalW, bottom);
            float p = Math.min(1f, (now - popupT0) / 90f);
            int save = c.save();
            float sc = 0.9f + 0.1f * easeOut(p);
            c.scale(sc, sc, activeKey.rect.centerX(), bottom);
            pFill.setColor(theme.popupShadow);
            c.drawRoundRect(altRect.left + 0f, altRect.top + 4f * u, altRect.right, altRect.bottom + 4f * u, 12f * u, 12f * u, pFill);
            pFill.setColor(theme.key);
            c.drawRoundRect(altRect.left, altRect.top, altRect.right, altRect.bottom, 12f * u, 12f * u, pFill);
            // selected cell highlight
            float selL = altLeft + altIndex * altCellW;
            pFill.setColor(0x40FF7A18);
            c.drawRoundRect(selL + 2f * u, altRect.top + 2f * u, selL + altCellW - 2f * u, altRect.bottom - 2f * u,
                    10f * u, 10f * u, pFill);
            if (altCount > 1) {
                pSep.setColor(theme.sep);
                pSep.setStrokeWidth(0.8f * u);
                for (int i = 1; i < altCount; i++) {
                    float x = altLeft + i * altCellW;
                    c.drawLine(x, altRect.top + 9f * u, x, altRect.bottom - 9f * u, pSep);
                }
            }
            // every alternate of the strip is shown; the selected one is highlighted
            for (int i = 0; i < altCount; i++) {
                String lbl = altLabels[i];
                boolean fa = hasFa(lbl);
                if (lbl.length() > 3) {
                    setTextPaint(fa ? tfFaMed : tfEnMed, 15.5f * u, theme.text);
                } else {
                    setTextPaint(fa ? tfFaMed : tfEnMed, (fa ? 30f : 32f) * u, theme.text);
                }
                float cellCx = altLeft + i * altCellW + altCellW / 2f;
                drawCenteredText(c, lbl, cellCx, altRect.centerY());
            }
            c.restoreToCount(save);
            if (p < 1f) postInvalidateOnAnimation();
            return;
        }
        if (!popupVisible) return;
        if (activeKey.type != Key.T_CHAR) return;
        String label = activeKey.label;
        if (altOpen) return;
        float bw = Math.max(activeKey.rect.width() * 1.5f, 44f * u);
        float cx = activeKey.rect.centerX();
        cx = Math.max(xOff + bw / 2f + 2f * u, Math.min(xOff + contentW - bw / 2f - 2f * u, cx));
        float bottom = activeKey.rect.top - 1f * u;
        float top = bottom - bh;
        float l = cx - bw / 2f, r = cx + bw / 2f;
        float p = Math.min(1f, (now - popupT0) / 90f);
        int save = c.save();
        float sc = 0.9f + 0.1f * easeOut(p);
        c.scale(sc, sc, cx, bottom);
        pFill.setColor(theme.popupShadow);
        c.drawRoundRect(l, top + 4f * u, r, bottom + 4f * u, 12f * u, 12f * u, pFill);
        pFill.setColor(theme.key);
        c.drawRoundRect(l, top, r, bottom, 12f * u, 12f * u, pFill);
        boolean fa = hasFa(label);
        setTextPaint(fa ? tfFaMed : tfEnMed, (fa ? 31f : 34f) * u, theme.text);
        drawCenteredText(c, label, cx, top + bh / 2f);
        c.restoreToCount(save);
        if (p < 1f) postInvalidateOnAnimation();
    }

    private static float easeOut(float p) {
        float q = 1f - p;
        return 1f - q * q * q;
    }

    private void drawStrip(Canvas c) {
        float cy = stripTop + stripH / 2f - 1f * u;
        float gx = xOff + 24f * u;
        float mx = xOff + contentW - 24f * u;
        // globe (dimmed while the voice panel is open)
        int globeColor = voiceState != VOICE_IDLE ? (theme.stripIcon & 0x00FFFFFF) | 0x55000000 : theme.stripIcon;
        if (stripPressed == 1) globeColor = theme.accent;
        drawGlobe(c, gx, cy, 9.2f * u, globeColor);
        // microphone
        boolean listening = voiceState == VOICE_LISTENING || voiceState == VOICE_PREPARING;
        if (listening) {
            long t = SystemClock.uptimeMillis();
            float pulse = (t % 1000) / 1000f;
            pFill.setColor((theme.accent & 0x00FFFFFF) | ((int) (70 * (1f - pulse)) << 24));
            c.drawCircle(mx, cy, (1f - pulse) * 17f * u + 10f * u, pFill);
            pFill.setColor((theme.accent & 0x00FFFFFF) | 0x33);
            c.drawCircle(mx, cy, 14f * u, pFill);
            drawMic(c, mx, cy, theme.accent, true);
        } else {
            drawMic(c, mx, cy, micHeld ? theme.accent : theme.stripIcon, micHeld);
        }
    }

    private void drawGlobe(Canvas c, float cx, float cy, float r, int color) {
        pStroke.setColor(color);
        pStroke.setStrokeWidth(1.5f * u);
        c.drawCircle(cx, cy, r, pStroke);
        c.drawOval(cx - r * 0.45f, cy - r, cx + r * 0.45f, cy + r, pStroke);
        c.drawLine(cx - r, cy, cx + r, cy, pStroke);
        c.drawLine(cx - r * 0.82f, cy - r * 0.58f, cx + r * 0.82f, cy - r * 0.58f, pStroke);
        c.drawLine(cx - r * 0.82f, cy + r * 0.58f, cx + r * 0.82f, cy + r * 0.58f, pStroke);
    }

    private void drawMic(Canvas c, float cx, float cy, int color, boolean filled) {
        // capsule
        pStroke.setColor(color);
        pStroke.setStrokeWidth(1.7f * u);
        float cw = 6.6f * u, ch = 12.5f * u;
        float top = cy - 9.5f * u;
        if (filled) {
            pFill.setColor(color);
            c.drawRoundRect(cx - cw / 2f, top, cx + cw / 2f, top + ch, cw / 2f, cw / 2f, pFill);
        } else {
            c.drawRoundRect(cx - cw / 2f, top, cx + cw / 2f, top + ch, cw / 2f, cw / 2f, pStroke);
        }
        // cradle (bottom half circle)
        c.drawArc(cx - 7.2f * u, top + 1f * u, cx + 7.2f * u, top + 16.5f * u, 0f, 180f, false, pStroke);
        // stem + base
        c.drawLine(cx, top + 16.5f * u, cx, cy + 10.5f * u, pStroke);
        c.drawLine(cx - 4.2f * u, cy + 10.5f * u, cx + 4.2f * u, cy + 10.5f * u, pStroke);
    }

    private void drawVoicePanel(Canvas c) {
        float cx = xOff + contentW / 2f;
        // status line
        boolean faStatus = hasFa(voiceStatus);
        Typeface stf = faStatus ? tfFaMed : tfEnMed;
        setTextPaint(stf, 16f * u, voiceStatusError ? theme.danger : theme.text);
        drawCenteredText(c, voiceStatus, cx, 34f * u);
        if (voiceState == VOICE_WORKING) {
            // spinner to the right of status text
            float sx = cx + Math.min(contentW * 0.36f, measureText(voiceStatus, stf, 16f * u) / 2f + 16f * u);
            float start = (SystemClock.uptimeMillis() % 900) * 360f / 900f;
            pStroke.setColor(theme.accent);
            pStroke.setStrokeWidth(2.2f * u);
            c.drawArc(sx - 7f * u, 27f * u, sx + 7f * u, 41f * u, start, 100f, false, pStroke);
        }
        // partial text / hint
        String txt = voicePartial;
        if (voiceState == VOICE_MESSAGE) {
            txt = "";
        }
        boolean faTxt = hasFa(txt);
        if (txt.isEmpty()) {
            String hint = voiceState == VOICE_LISTENING
                    ? (language == LANG_FA ? "حرف بزنید…" : "Speak now…")
                    : "";
            setTextPaint(tfFaMed, 19f * u, theme.panelHint);
            drawCenteredText(c, hint, cx, 112f * u);
        } else {
            // trim to fit panel width
            String shown = txt;
            setTextPaint(faTxt ? tfFaMed : tfEnMed, 20f * u, theme.text);
            float maxW = contentW - 36f * u;
            while (shown.length() > 4 && measureText(shown, pText.getTypeface(), 20f * u) > maxW) {
                shown = shown.substring(0, shown.length() - 2);
                shown = shown + "…";
            }
            drawCenteredText(c, shown, cx, 112f * u);
        }
        // waveform (31 bars)
        if (voiceState == VOICE_LISTENING || voiceState == VOICE_PREPARING) {
            int n = levels.length;
            float barW = 3.4f * u, barGap = 3.2f * u;
            float totalW = n * barW + (n - 1) * barGap;
            float startX = cx - totalW / 2f;
            float baseY = 190f * u;
            float maxH = 44f * u;
            long t = SystemClock.uptimeMillis();
            pFill.setColor(theme.accent);
            for (int i = 0; i < n; i++) {
                float lv = levels[i];
                float breathe = 0.06f + 0.05f * (float) Math.sin((t / 260.0) + i * 0.55);
                float h = Math.max(4f * u, (lv * 0.9f + breathe) * maxH);
                if (h > maxH) h = maxH;
                float x = startX + i * (barW + barGap);
                c.drawRoundRect(x, baseY - h / 2f, x + barW, baseY + h / 2f, barW / 2f, barW / 2f, pFill);
            }
        } else if (voiceState == VOICE_WORKING) {
            // three dots animation
            long t = SystemClock.uptimeMillis();
            for (int i = 0; i < 3; i++) {
                float a = 0.25f + 0.75f * (float) (0.5 + 0.5 * Math.sin(t / 180.0 - i * 1.1));
                int alpha = (int) (255 * a);
                pFill.setColor((theme.accent & 0x00FFFFFF) | (alpha << 24));
                float x = cx + (i - 1) * 16f * u;
                c.drawCircle(x, 180f * u, 4.2f * u, pFill);
            }
        }
        // hint + buttons
        if (voiceState == VOICE_LISTENING || voiceState == VOICE_PREPARING) {
            String hint;
            if (voiceTapMode && voiceState == VOICE_LISTENING) {
                hint = language == LANG_FA ? "برای پایان «توقف» را بزنید" : "Tap Stop to finish";
            } else {
                hint = language == LANG_FA ? "برای پایان، انگشت را رها کنید" : "Release to stop";
            }
            boolean fa = hasFa(hint);
            setTextPaint(fa ? tfFaReg : tfEnReg, 13.5f * u, theme.panelHint);
            drawCenteredText(c, hint, cx, 226f * u);
        }
        if (voiceTapMode && (voiceState == VOICE_PREPARING || voiceState == VOICE_LISTENING || voiceState == VOICE_WORKING)) {
            float bw = 112f * u, bh = 34f * u;
            float cy = 248f * u;
            cancelRect.set(cx - bw - 6f * u, cy - bh / 2f, cx - 6f * u, cy + bh / 2f);
            stopRect.set(cx + 6f * u, cy - bh / 2f, cx + 6f * u + bw, cy + bh / 2f);
            pFill.setColor(overlayBtnPressed == 1 ? theme.modifierPressed : theme.modifier);
            c.drawRoundRect(cancelRect.left, cancelRect.top, cancelRect.right, cancelRect.bottom, bh / 2f, bh / 2f, pFill);
            pFill.setColor(overlayBtnPressed == 2 ? theme.accentPressed : theme.accent);
            c.drawRoundRect(stopRect.left, stopRect.top, stopRect.right, stopRect.bottom, bh / 2f, bh / 2f, pFill);
            setTextPaint(tfFaMed, 15f * u, theme.text);
            drawCenteredText(c, "لغو", cancelRect.centerX(), cancelRect.centerY());
            setTextPaint(tfFaMed, 15f * u, theme.onAccent);
            drawCenteredText(c, "توقف", stopRect.centerX(), stopRect.centerY());
        } else {
            cancelRect.setEmpty();
            stopRect.setEmpty();
        }
    }

    private boolean englishStatus = false;

    private boolean isEnglishStatus() {
        return englishStatus;
    }

    public void setVoiceStatusLanguage(boolean english) {
        englishStatus = english;
    }

    private float measureText(String s, Typeface tf, float size) {
        if (s == null) return 0;
        pText.setTypeface(tf == null ? tfEnMed : tf);
        pText.setTextSize(size);
        return pText.measureText(s);
    }

    // ------------------------------------------------------------------ touch handling

    private Key hitKey(float x, float y) {
        float slop = 2.5f * u;
        for (int i = 0; i < keys.size(); i++) {
            Key k = keys.get(i);
            if (y >= k.rect.top - slop && y <= k.rect.bottom + slop
                    && x >= k.rect.left - (k.emojiItem ? 0 : slop) && x <= k.rect.right + (k.emojiItem ? 0 : slop)) {
                return k;
            }
        }
        return null;
    }

    private int suggestionAt(float x, float y) {
        if (y > suggestH) return -1;
        float colW = contentW / 3f;
        int col = (int) Math.floor((x - xOff) / colW);
        if (col < 0 || col > 2) return -1;
        int i = language == LANG_FA ? 2 - col : col;
        return suggestions[i].isEmpty() ? -1 : i;
    }

    private void feedback(boolean heavy) {
        if (haptic) {
            performHapticFeedback(heavy ? HapticFeedbackConstants.LONG_PRESS : HapticFeedbackConstants.KEYBOARD_TAP,
                    HapticFeedbackConstants.FLAG_IGNORE_GLOBAL_SETTING);
        }
        if (sound && audioManager != null) {
            try {
                audioManager.playSoundEffect(heavy ? AudioManager.FX_KEYPRESS_STANDARD : AudioManager.FX_KEY_CLICK, 0.55f);
            } catch (Throwable ignored) {
            }
        }
    }

    private void doBackspace() {
        if (listener != null) listener.onBackspace();
    }

    private void openAlts(Key k, float anchorX) {
        altOpen = true;
        altIndex = 0;
        altAnchorX = anchorX;
        altLabels = k.alts;
        altCount = altLabels.length;
        boolean singleSpace = k.altCommit != null && altCount == 1;
        if (singleSpace) {
            altCellW = Math.max(96f * u, measureText(altLabels[0], tfFaMed, 15.5f * u) + 32f * u);
        } else {
            altCellW = Math.max(k.rect.width() * 1.06f, 36f * u);
        }
        altTotalW = altCellW * altCount;
        if (altTotalW > contentW - 8f * u) {
            altTotalW = contentW - 8f * u;
            altCellW = altTotalW / altCount;
        }
        altLeft = k.rect.centerX() - altTotalW / 2f;
        altLeft = Math.max(xOff + 4f * u, Math.min(xOff + contentW - 4f * u - altTotalW, altLeft));
        feedback(true);
        invalidate();
    }

    private void commitAlt() {
        if (activeKey == null || altLabels == null) return;
        if (activeKey.altCommit != null) {
            if (listener != null) listener.onCommit(activeKey.altCommit);
            feedback(false);
            return;
        }
        String out = altLabels[altIndex];
        if (language == LANG_EN && isShifted() && activeKey.isLetter) out = out.toUpperCase();
        if (listener != null) listener.onCommit(out);
        feedback(false);
        if (language == LANG_EN && shiftLevel == 1 && activeKey.isLetter) {
            shiftLevel = 0;
            postDelayed(new Runnable() {
                @Override
                public void run() {
                    if (page == PAGE_LETTERS) rebuildKeys();
                    invalidate();
                }
            }, 0);
        }
    }

    private void cancelActiveKey() {
        if (activeKey != null) activeKey.pressed = false;
        activeKey = null;
        popupVisible = false;
        altOpen = false;
        handler.removeCallbacks(longPressRunnable);
        handler.removeCallbacks(repeatRunnable);
        invalidate();
    }

    private void performKeyUp(Key k) {
        switch (k.type) {
            case Key.T_CHAR:
            case Key.T_EMOJI_ITEM: {
                if (listener != null) listener.onCommit(k.text);
                feedback(k.modifier);
                boolean needRebuild = false;
                if (language == LANG_EN && k.isLetter && shiftLevel == 1) {
                    shiftLevel = 0;
                    needRebuild = true;
                }
                if (needRebuild) {
                    rebuildKeys();
                }
                break;
            }
            case Key.T_SPACE: {
                if (listener != null) listener.onSpace();
                feedback(k.modifier);
                break;
            }
            case Key.T_RETURN: {
                feedback(true);
                if (listener != null) listener.onEnter();
                break;
            }
            case Key.T_SHIFT: {
                long now = SystemClock.uptimeMillis();
                if (now - lastShiftTap < 320 && shiftLevel == 1) {
                    shiftLevel = 2;
                } else if (shiftLevel == 0) {
                    shiftLevel = 1;
                } else if (shiftLevel == 1) {
                    shiftLevel = 2;
                } else {
                    shiftLevel = 0;
                }
                lastShiftTap = now;
                feedback(true);
                rebuildKeys();
                if (listener != null) listener.onShiftChanged(isShifted());
                break;
            }
            case Key.T_TO_NUMBERS: {
                page = PAGE_NUMBERS;
                clearTransient();
                rebuildKeys();
                feedback(true);
                break;
            }
            case Key.T_TO_SYMBOLS: {
                page = PAGE_SYMBOLS;
                clearTransient();
                rebuildKeys();
                feedback(true);
                break;
            }
            case Key.T_TO_LETTERS: {
                page = PAGE_LETTERS;
                clearTransient();
                rebuildKeys();
                feedback(true);
                break;
            }
            case Key.T_EMOJI: {
                page = PAGE_EMOJI;
                clearTransient();
                rebuildKeys();
                feedback(true);
                break;
            }
            default:
                break;
        }
        invalidate();
    }

    private void keyDown(Key k, long now) {
        activeKey = k;
        k.pressed = true;
        downTime = now;
        popupT0 = now;
        altOpen = false;
        popupVisible = (k.type == Key.T_CHAR);
        repeatCount = 0;
        if (k.type == Key.T_BACKSPACE) {
            doBackspace();
            handler.postDelayed(repeatRunnable, 420);
            feedback(true);
        } else {
            if (k.alts != null && k.alts.length > 0) {
                handler.postDelayed(longPressRunnable, 320);
            }
            feedback(k.modifier || k.type == Key.T_RETURN || k.type == Key.T_SPACE);
        }
        // a key press resets the space flash
        spaceFlash = null;
        invalidate();
    }

    @Override
    public boolean onTouchEvent(MotionEvent e) {
        int action = e.getActionMasked();
        float x = e.getX(), y = e.getY();
        lastTouchX = x;
        long now = SystemClock.uptimeMillis();

        if (action == MotionEvent.ACTION_DOWN) {
            if (voiceState != VOICE_IDLE) {
                // overlay controls
                if (voiceTapMode && (voiceState == VOICE_PREPARING || voiceState == VOICE_LISTENING || voiceState == VOICE_WORKING)) {
                    if (cancelRect.contains(x, y)) {
                        overlayBtnPressed = 1;
                        invalidate();
                        return true;
                    }
                    if (stopRect.contains(x, y)) {
                        overlayBtnPressed = 2;
                        invalidate();
                        return true;
                    }
                }
                if (micZone.contains(x, y) && voiceState == VOICE_LISTENING && voiceTapMode) {
                    micHeld = true;
                    micDownTime = now;
                    stripPressed = 2;
                    invalidate();
                    return true;
                }
                overlayBtnPressed = 0;
                return true;
            }
            // suggestions
            int si = suggestionAt(x, y);
            if (si >= 0) {
                pressedSuggestion = si;
                invalidate();
                return true;
            }
            // strip
            if (globeZone.contains(x, y)) {
                stripPressed = 1;
                invalidate();
                return true;
            }
            if (micZone.contains(x, y)) {
                micHeld = true;
                micDownTime = now;
                stripPressed = 2;
                feedback(true);
                if (listener != null) listener.onVoiceMicDown();
                invalidate();
                return true;
            }
            Key k = hitKey(x, y);
            if (k != null) {
                keyDown(k, now);
            }
            return true;
        }

        if (action == MotionEvent.ACTION_MOVE) {
            if (voiceState != VOICE_IDLE) {
                if (micHeld) {
                    if (y < stripTop - 34f * u) {
                        micHeld = false;
                        stripPressed = 0;
                        if (listener != null) listener.onVoiceCancel();
                    }
                } else if (overlayBtnPressed != 0) {
                    boolean still = overlayBtnPressed == 1 ? cancelRect.contains(x, y) : stopRect.contains(x, y);
                    if (!still) {
                        overlayBtnPressed = 0;
                        invalidate();
                    }
                }
                return true;
            }
            if (pressedSuggestion >= 0) {
                int si = suggestionAt(x, y);
                if (si != pressedSuggestion) {
                    pressedSuggestion = si >= 0 ? si : pressedSuggestion;
                    if (si < 0) pressedSuggestion = -1;
                    invalidate();
                }
                return true;
            }
            if (stripPressed == 1 && !globeZone.contains(x, y)) {
                stripPressed = 0;
                invalidate();
            }
            if (micHeld) {
                if (y < stripTop - 34f * u) {
                    micHeld = false;
                    stripPressed = 0;
                    if (listener != null) listener.onVoiceCancel();
                    invalidate();
                }
                return true;
            }
            if (activeKey != null) {
                if (altOpen) {
                    int idx = Math.round((x - altAnchorX) / altCellW);
                    if (idx < 0) idx = 0;
                    if (idx >= altCount) idx = altCount - 1;
                    if (idx != altIndex) {
                        altIndex = idx;
                        invalidate();
                    }
                } else {
                    float slop = 6f * u;
                    if (x < activeKey.rect.left - slop || x > activeKey.rect.right + slop
                            || y < activeKey.rect.top - slop || y > activeKey.rect.bottom + slop) {
                        cancelActiveKey();
                    }
                }
            }
            return true;
        }

        if (action == MotionEvent.ACTION_UP) {
            if (voiceState != VOICE_IDLE) {
                if (micHeld) {
                    micHeld = false;
                    stripPressed = 0;
                    if (listener != null) listener.onVoiceMicUp(now - micDownTime);
                    invalidate();
                    return true;
                }
                if (overlayBtnPressed == 1 && cancelRect.contains(x, y)) {
                    overlayBtnPressed = 0;
                    if (listener != null) listener.onVoiceCancel();
                    invalidate();
                    return true;
                }
                if (overlayBtnPressed == 2 && stopRect.contains(x, y)) {
                    overlayBtnPressed = 0;
                    if (listener != null) listener.onVoiceStop();
                    invalidate();
                    return true;
                }
                overlayBtnPressed = 0;
                return true;
            }
            if (pressedSuggestion >= 0) {
                int si = suggestionAt(x, y);
                int chosen = pressedSuggestion;
                pressedSuggestion = -1;
                if (si == chosen && chosen >= 0 && listener != null) {
                    feedback(false);
                    listener.onSuggestion(suggestions[chosen]);
                }
                invalidate();
                return true;
            }
            if (stripPressed == 1) {
                stripPressed = 0;
                if (globeZone.contains(x, y)) {
                    feedback(true);
                    if (listener != null) listener.onLanguageSwitch();
                }
                invalidate();
                return true;
            }
            if (micHeld) {
                micHeld = false;
                stripPressed = 0;
                if (listener != null) listener.onVoiceMicUp(now - micDownTime);
                invalidate();
                return true;
            }
            if (activeKey != null) {
                Key k = activeKey;
                handler.removeCallbacks(longPressRunnable);
                handler.removeCallbacks(repeatRunnable);
                if (altOpen) {
                    int idx = Math.round((x - altAnchorX) / altCellW);
                    if (idx < 0) idx = 0;
                    if (idx >= altCount) idx = altCount - 1;
                    altIndex = idx;
                    commitAlt();
                    k.pressed = false;
                    activeKey = null;
                    popupVisible = false;
                    altOpen = false;
                    invalidate();
                    return true;
                }
                k.pressed = false;
                activeKey = null;
                popupVisible = false;
                float slop = 8f * u;
                boolean inside = x >= k.rect.left - slop && x <= k.rect.right + slop
                        && y >= k.rect.top - slop && y <= k.rect.bottom + slop;
                if (inside) {
                    performKeyUp(k);
                } else {
                    invalidate();
                }
                return true;
            }
            return true;
        }

        if (action == MotionEvent.ACTION_CANCEL) {
            if (micHeld) {
                micHeld = false;
                stripPressed = 0;
                if (listener != null) listener.onVoiceCancel();
            }
            stripPressed = 0;
            overlayBtnPressed = 0;
            pressedSuggestion = -1;
            cancelActiveKey();
            return true;
        }
        return super.onTouchEvent(e);
    }

    @Override
    protected void onDetachedFromWindow() {
        super.onDetachedFromWindow();
        handler.removeCallbacks(repeatRunnable);
        handler.removeCallbacks(longPressRunnable);
        handler.removeCallbacks(voiceAnimRunnable);
        voiceAnimRunning = false;
    }
}
