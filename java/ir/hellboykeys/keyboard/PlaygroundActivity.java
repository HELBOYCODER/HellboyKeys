package ir.hellboykeys.keyboard;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.text.Editable;
import android.text.InputType;
import android.text.TextWatcher;
import android.util.Log;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.inputmethod.InputMethodManager;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.util.Locale;

/**
 * In-app keyboard playground: hosts the exact KeyboardView + VoiceEngine + text logic used by
 * HellboyKeysImeService, wired to an EditText. It exists so the keyboard UI, touch handling,
 * suggestions, voice overlay and timing can be exercised (and screenshotted) on devices or
 * emulators that cannot bind third-party IMEs (e.g. TinyDroid).
 */
public class PlaygroundActivity extends Activity implements KeyboardView.Listener {
    private static final String TAG = "HellboyTest";
    private static final int REQ_MIC = 51;

    private Prefs prefs;
    private SuggestionEngine sugg;
    private KeyboardView kb;
    private EditText et;
    private TextView header;
    private LinearLayout rootView;
    private View spacerView;
    private Theme theme;
    private boolean dark;
    private int currentLang = KeyboardView.LANG_EN;

    private final Handler handler = new Handler(Looper.getMainLooper());
    private boolean voiceTapMode, pendingStop;

    private int dp(float v) {
        return Math.round(TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, getResources().getDisplayMetrics()));
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        prefs = new Prefs(this);
        sugg = new SuggestionEngine(this, prefs);

        Intent it = getIntent();
        String langExtra = it.getStringExtra("lang");
        if ("fa".equals(langExtra)) currentLang = KeyboardView.LANG_FA;
        else if ("en".equals(langExtra)) currentLang = KeyboardView.LANG_EN;
        else {
            int p = prefs.language();
            currentLang = p >= 0 ? p : systemLanguage();
        }
        String themeExtra = it.getStringExtra("theme");
        if ("dark".equals(themeExtra)) prefs.setThemeMode(2);
        else if ("light".equals(themeExtra)) prefs.setThemeMode(1);
        String dv = it.getStringExtra("debugvoice");
        if (dv != null) prefs.setDebugVoiceSample("on".equals(dv) ? "auto" : null);

        buildUi();
        applyTheme();
        kb.setLanguage(currentLang);
        kb.setFeedback(prefs.haptic(), prefs.sound());
        if (it.hasExtra("text")) {
            et.setText(it.getStringExtra("text"));
            et.setSelection(et.getText().length());
        }
        updateAutoShift();
        updateSuggestions();
        updateHeader();
    }

    private int systemLanguage() {
        Locale loc = getResources().getConfiguration().getLocales().get(0);
        return "fa".equals(loc.getLanguage()) ? KeyboardView.LANG_FA : KeyboardView.LANG_EN;
    }

    private void buildUi() {
        LinearLayout root = new LinearLayout(this);
        rootView = root;
        root.setOrientation(LinearLayout.VERTICAL);
        root.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        root.setBackgroundColor(0xFF111518);
        root.setFitsSystemWindows(true);

        // compact control bar
        LinearLayout bar = new LinearLayout(this);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setPadding(dp(6), dp(4), dp(6), dp(2));
        Button bLang = smallButton("زبان");
        bLang.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                onLanguageSwitch();
            }
        });
        Button bTheme = smallButton("تم");
        bTheme.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                int m = prefs.themeMode();
                int next = m == 0 ? 2 : (m == 2 ? 1 : 0);
                prefs.setThemeMode(next);
                applyTheme();
                updateHeader();
            }
        });
        Button bBench = smallButton("سرعت");
        bBench.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                runBenchmark();
            }
        });
        bar.addView(bLang);
        bar.addView(bTheme);
        bar.addView(bBench);
        header = new TextView(this);
        header.setTextSize(11);
        header.setTextColor(0xFF8A929A);
        header.setPadding(dp(4), 0, 0, 0);
        bar.addView(header, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(bar);

        // EditText
        et = new EditText(this);
        et.setHint("اینجا تایپ کن…");
        et.setHintTextColor(0xFF7E868E);
        et.setTextColor(Color.WHITE);
        et.setTextSize(19);
        et.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE
                | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES);
        et.setGravity(Gravity.TOP | Gravity.START);
        et.setShowSoftInputOnFocus(false);
        et.setFocusable(true);
        et.setFocusableInTouchMode(true);
        et.setBackgroundResource(0);
        et.setPadding(dp(14), dp(10), dp(14), dp(6));
        et.setLayoutDirection(currentLang == KeyboardView.LANG_FA
                ? View.LAYOUT_DIRECTION_RTL : View.LAYOUT_DIRECTION_LTR);
        et.addTextChangedListener(new TextWatcher() {
            @Override
            public void beforeTextChanged(CharSequence s, int start, int count, int after) {
            }

            @Override
            public void onTextChanged(CharSequence s, int start, int before, int count) {
            }

            @Override
            public void afterTextChanged(Editable s) {
                String t = s.toString();
                Log.d(TAG, "TEXT=" + t.replace("\n", "\\n") + " len=" + t.length());
                updateAutoShift();
                updateSuggestions();
            }
        });
        LinearLayout.LayoutParams elp = new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(110));
        root.addView(et, elp);

        // spacer
        View spacer = new View(this);
        spacerView = spacer;
        spacer.setBackgroundColor(0xFF111518);
        root.addView(spacer, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f));
        kb = new KeyboardView(this);
        kb.setListener(this);
        root.addView(kb, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT));
        setContentView(root);

        // focus the field so typing works immediately
        et.requestFocus();
        et.post(new Runnable() {
            @Override
            public void run() {
                et.requestFocus();
                et.setSelection(et.getText().length());
                InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
                if (imm != null) imm.hideSoftInputFromWindow(et.getWindowToken(), 0);
            }
        });
    }

    private Button smallButton(String t) {
        Button b = new Button(this);
        b.setText(t);
        b.setAllCaps(false);
        b.setTextSize(12);
        b.setMinWidth(dp(52));
        b.setMinimumWidth(dp(52));
        b.setPadding(dp(10), dp(2), dp(10), dp(2));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, dp(36));
        lp.setMargins(dp(2), 0, dp(2), 0);
        b.setLayoutParams(lp);
        return b;
    }

    private void updateHeader() {
        String langName = currentLang == KeyboardView.LANG_FA ? "فارسی" : "English";
        String th = prefs.themeMode() == 0 ? "خودکار" : (prefs.themeMode() == 1 ? "روشن" : "تیره");
        header.setText("HellboyKeys · " + langName + " · " + th + " · بازیگوشی کیبورد (بدون نیاز به فعال‌سازی IME)");
    }

    private void applyTheme() {
        int mode = prefs.themeMode();
        if (mode == 1) dark = false;
        else if (mode == 2) dark = true;
        else dark = (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        theme = Theme.of(dark);
        if (kb != null) kb.setTheme(theme, dark);
        // host app area follows the keyboard theme so light/dark previews look like a real app
        int hostBg = dark ? 0xFF111518 : 0xFFF2F2F7;
        if (rootView != null) rootView.setBackgroundColor(hostBg);
        if (spacerView != null) spacerView.setBackgroundColor(hostBg);
        if (et != null) {
            et.setTextColor(dark ? Color.WHITE : 0xFF111518);
            et.setHintTextColor(dark ? 0xFF7E868E : 0xFF8A8E96);
        }
        if (header != null) header.setTextColor(dark ? 0xFF8A929A : 0xFF6B7280);
        try {
            getWindow().setStatusBarColor(hostBg);
            getWindow().setNavigationBarColor(hostBg);
            getWindow().getDecorView().setSystemUiVisibility(dark ? 0
                    : View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
        } catch (Throwable ignored) {
        }
    }

    // ------------------------------------------------------------ text port

    private String textBefore(int n) {
        Editable e = et.getText();
        int sel = et.getSelectionStart();
        if (sel < 0) sel = e.length();
        int start = Math.max(0, sel - n);
        return e.subSequence(start, sel).toString();
    }

    private void commit(String s) {
        Editable e = et.getText();
        int sel = et.getSelectionStart();
        if (sel < 0) sel = e.length();
        e.replace(Math.min(sel, e.length()), Math.min(Math.max(sel, 0), e.length()), s);
        int pos = Math.min(e.length(), sel + s.length());
        et.setSelection(pos);
    }

    private void deleteCodePoints(int n) {
        Editable e = et.getText();
        int sel = et.getSelectionStart();
        if (sel < 0) sel = e.length();
        if (sel == 0) return;
        int start = sel;
        for (int i = 0; i < n && start > 0; i++) start = Character.offsetByCodePoints(e, start, -1);
        e.replace(start, sel, "");
        et.setSelection(start);
    }

    private static boolean isWordChar(char ch, int lang) {
        if (ch == '\'' || ch == '\u200C') return true;
        if (lang == KeyboardView.LANG_FA) return (ch >= 0x0600 && ch <= 0x06FF) || (ch >= 0xFB50 && ch <= 0xFEFF);
        return Character.isLetter(ch);
    }

    private String currentWordPrefix() {
        String b = textBefore(48);
        int i = b.length(), count = 0;
        while (i > 0 && count < 32) {
            char ch = b.charAt(i - 1);
            if (!isWordChar(ch, currentLang)) break;
            i--;
            count++;
        }
        return b.substring(i);
    }

    private void updateAutoShift() {
        if (kb == null) return;
        if (currentLang != KeyboardView.LANG_EN) {
            kb.setAutoShift(false);
            return;
        }
        String b = textBefore(4);
        int i = b.length() - 1;
        while (i >= 0 && (b.charAt(i) == ' ' || b.charAt(i) == '\u00A0')) i--;
        boolean auto;
        if (i < 0) auto = true;
        else {
            char c = b.charAt(i);
            auto = (c == '.' || c == '!' || c == '?' || c == '\n');
        }
        kb.setAutoShift(auto);
    }

    private void updateSuggestions() {
        if (kb == null) return;
        String prefix = currentWordPrefix();
        kb.setSuggestions(sugg.suggest(currentLang, prefix));
    }

    private void afterEdit() {
        updateAutoShift();
        updateSuggestions();
    }

    // ------------------------------------------------------------ Listener

    @Override
    public void onCommit(String text) {
        commit(text);
        Log.d(TAG, "IME commit [" + text + "]");
        afterEdit();
    }

    @Override
    public void onSpace() {
        String b = textBefore(2);
        if (b.length() == 2 && b.charAt(1) == ' ' && Character.isLetterOrDigit(b.charAt(0))) {
            deleteCodePoints(1);
            commit(". ");
            Log.d(TAG, "IME double-space -> '. '");
        } else {
            String prefix = currentWordPrefix();
            if (prefix.length() >= 2) sugg.learn(currentLang, prefix);
            commit(" ");
            Log.d(TAG, "IME space");
        }
        afterEdit();
    }

    @Override
    public void onBackspace() {
        deleteCodePoints(1);
        afterEdit();
    }

    @Override
    public void onEnter() {
        commit("\n");
        Log.d(TAG, "IME enter");
        afterEdit();
    }

    @Override
    public void onShiftChanged(boolean shifted) {
        Log.d(TAG, "shift=" + shifted);
    }

    @Override
    public void onLanguageSwitch() {
        currentLang = currentLang == KeyboardView.LANG_FA ? KeyboardView.LANG_EN : KeyboardView.LANG_FA;
        prefs.setLanguage(currentLang);
        kb.setLanguage(currentLang);
        kb.showSpaceFlash(currentLang == KeyboardView.LANG_FA ? "فارسی" : "English");
        et.setLayoutDirection(currentLang == KeyboardView.LANG_FA ? View.LAYOUT_DIRECTION_RTL : View.LAYOUT_DIRECTION_LTR);
        updateHeader();
        Log.d(TAG, "language -> " + (currentLang == KeyboardView.LANG_FA ? "fa" : "en"));
        afterEdit();
    }

    @Override
    public void onSuggestion(String word) {
        if (word == null || word.isEmpty()) return;
        String prefix = currentWordPrefix();
        if (!prefix.isEmpty()) deleteCodePoints(prefix.length());
        commit(word + " ");
        sugg.learn(currentLang, word);
        Log.d(TAG, "suggestion -> " + word);
        afterEdit();
    }

    // ------------------------------------------------------------ voice

    private String tr(String fa, String en) {
        return currentLang == KeyboardView.LANG_FA ? fa : en;
    }

    @Override
    public void onVoiceMicDown() {
        if (VoiceEngine.get(this).isRunning()) return;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
                && checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            kb.setVoiceState(KeyboardView.VOICE_MESSAGE, tr("دسترسی میکروفون داده نشده است", "Microphone permission is not granted"), true);
            hideVoiceMessage(2800);
            requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, REQ_MIC);
            return;
        }
        voiceTapMode = false;
        pendingStop = false;
        String ds = prefs.debugVoiceSample();
        String want = currentLang == KeyboardView.LANG_FA ? "fa" : "en";
        boolean debugSample = ds != null && (ds.equals(want) || ds.equals("auto"));
        kb.setVoiceTapMode(false);
        kb.setVoicePartial("");
        kb.setVoiceState(KeyboardView.VOICE_PREPARING, tr("آماده‌سازی موتور صوت…", "Preparing speech engine…"), false);
        Log.d(TAG, "voice start lang=" + want + " debugSample=" + debugSample);
        VoiceEngine.get(this).start(currentLang, debugSample, cb);
    }

    @Override
    public void onVoiceMicUp(long heldMs) {
        if (!VoiceEngine.get(this).isRunning() || kb == null) return;
        int st = kb.getVoiceState();
        if (st == KeyboardView.VOICE_LISTENING || st == KeyboardView.VOICE_PREPARING) {
            if (heldMs < 350 && !voiceTapMode) {
                voiceTapMode = true;
                kb.setVoiceTapMode(true);
                Log.d(TAG, "voice tap mode");
            } else {
                stopVoiceNow();
            }
        }
    }

    @Override
    public void onVoiceStop() {
        stopVoiceNow();
    }

    @Override
    public void onVoiceCancel() {
        VoiceEngine.get(this).requestCancel();
        pendingStop = false;
        voiceTapMode = false;
        kb.setVoiceState(KeyboardView.VOICE_IDLE, "", false);
        Log.d(TAG, "voice cancelled");
    }

    @Override
    public void onVoicePermissionNeeded() {
    }

    private void stopVoiceNow() {
        pendingStop = false;
        int st = kb.getVoiceState();
        if (st == KeyboardView.VOICE_LISTENING) {
            VoiceEngine.get(this).requestStop();
            kb.setVoiceState(KeyboardView.VOICE_WORKING, tr("در حال تبدیل به متن…", "Transcribing…"), false);
            Log.d(TAG, "voice stop requested");
        } else if (st == KeyboardView.VOICE_PREPARING) {
            pendingStop = true;
        }
    }

    private void hideVoiceMessage(long delay) {
        handler.postDelayed(new Runnable() {
            @Override
            public void run() {
                if (kb != null && kb.getVoiceState() == KeyboardView.VOICE_MESSAGE) {
                    kb.setVoiceState(KeyboardView.VOICE_IDLE, "", false);
                    afterEdit();
                }
            }
        }, delay);
    }

    private final VoiceEngine.Callback cb = new VoiceEngine.Callback() {
        @Override
        public void onPreparing(boolean cached) {
            Log.d(TAG, "voice preparing cached=" + cached);
            if (!cached && kb.getVoiceState() == KeyboardView.VOICE_PREPARING) {
                kb.setVoiceState(KeyboardView.VOICE_PREPARING, tr("آماده‌سازی موتور صوت (بار اول)…", "Preparing speech engine (first run)…"), false);
            }
        }

        @Override
        public void onListening() {
            Log.d(TAG, "voice listening");
            if (pendingStop) {
                pendingStop = false;
                VoiceEngine.get(PlaygroundActivity.this).requestStop();
                kb.setVoiceState(KeyboardView.VOICE_WORKING, tr("در حال تبدیل به متن…", "Transcribing…"), false);
                Log.d(TAG, "voice stop requested (pending)");
                return;
            }
            kb.setVoiceState(KeyboardView.VOICE_LISTENING, tr("در حال شنیدن…", "Listening…"), false);
            kb.setVoiceTapMode(voiceTapMode);
        }

        @Override
        public void onPartial(String text) {
            kb.setVoicePartial(text);
        }

        @Override
        public void onLevel(float level) {
            kb.pushVoiceLevel(level);
        }

        @Override
        public void onFinal(String text) {
            Log.d(TAG, "ASR_RESULT: " + text);
            kb.setVoiceState(KeyboardView.VOICE_IDLE, "", false);
            commit(text);
            Log.d(TAG, "IME commit [" + text + "] (voice)");
            afterEdit();
            voiceTapMode = false;
        }

        @Override
        public void onCancelled() {
            kb.setVoiceState(KeyboardView.VOICE_IDLE, "", false);
            afterEdit();
        }

        @Override
        public void onError(String message) {
            Log.w(TAG, "voice error: " + message);
            kb.setVoiceState(KeyboardView.VOICE_MESSAGE, message, true);
            hideVoiceMessage(2600);
            voiceTapMode = false;
        }
    };

    // ------------------------------------------------------------ benchmark

    private void runBenchmark() {
        if (kb == null || kb.getWidth() == 0) return;
        try {
            // 1) draw cost on a software canvas
            Bitmap bmp = Bitmap.createBitmap(kb.getWidth(), kb.getHeight(), Bitmap.Config.ARGB_8888);
            Canvas c = new Canvas(bmp);
            for (int i = 0; i < 5; i++) kb.draw(c);
            long t0 = System.nanoTime();
            int frames = 30;
            for (int i = 0; i < frames; i++) kb.draw(c);
            long drawNs = System.nanoTime() - t0;
            bmp.recycle();

            // 2) dispatch cost: synthetic taps on the 'e'/'r' area (row0 keys 3 and 4)
            int x = Math.round(kb.getWidth() * 0.33f);
            int y = Math.round(kb.getHeight() * 0.25f);
            long down = SystemClock.uptimeMillis();
            int taps = 15;
            long s0 = System.nanoTime();
            for (int i = 0; i < taps; i++) {
                MotionEvent d = MotionEvent.obtain(down, down + i * 2, MotionEvent.ACTION_DOWN, x, y, 0);
                kb.dispatchTouchEvent(d);
                d.recycle();
                MotionEvent u = MotionEvent.obtain(down, down + i * 2 + 1, MotionEvent.ACTION_UP, x, y, 0);
                kb.dispatchTouchEvent(u);
                u.recycle();
            }
            long dispNs = System.nanoTime() - s0;
            String msg = String.format(Locale.US,
                    "BENCH drawAvg=%.2fms dispatchAvg=%.3fms taps=%d",
                    drawNs / (double) frames / 1e6, dispNs / (double) taps / 1e6, taps);
            Log.d(TAG, msg);
            header.setText(msg);
        } catch (Throwable t) {
            Log.e(TAG, "benchmark failed", t);
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_MIC && grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            Log.d(TAG, "mic permission granted");
        }
    }
}
