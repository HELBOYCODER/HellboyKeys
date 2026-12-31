package ir.hellboykeys.keyboard;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.text.InputType;
import android.util.Log;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;
import android.view.inputmethod.InputMethodManager;

import java.util.Locale;

/** HellboyKeys Android IME service: iOS-like bilingual (English / Persian) keyboard + offline voice. */
public class HellboyImeService extends android.inputmethodservice.InputMethodService implements KeyboardView.Listener {
    private static final String TAG = "HellboyKeys";
    private static volatile HellboyImeService instance;

    private KeyboardView kb;
    private Prefs prefs;
    private SuggestionEngine sugg;
    private Theme theme;
    private int currentLang = KeyboardView.LANG_EN;

    // ---- voice session state
    private boolean voiceTapMode;
    private boolean pendingStop;
    private boolean voiceWasListening;
    private final Handler handler = new Handler(Looper.getMainLooper());

    public static void reloadFromPrefs() {
        final HellboyImeService s = instance;
        if (s == null) return;
        s.handler.post(new Runnable() {
            @Override
            public void run() {
                s.applyThemeAndFeedback();
                if (s.kb != null) {
                    int lang = s.prefs.language();
                    if (lang >= 0) {
                        s.currentLang = lang;
                        s.kb.setLanguage(lang);
                    }
                    s.kb.invalidate();
                }
            }
        });
    }

    @Override
    public void onCreate() {
        super.onCreate();
        instance = this;
        prefs = new Prefs(this);
        sugg = new SuggestionEngine(this, prefs);
        int lang = prefs.language();
        currentLang = lang >= 0 ? lang : systemLanguage();
        if (lang < 0) prefs.setLanguage(currentLang);
        applyThemeAndFeedback();
    }

    @Override
    public void onDestroy() {
        if (instance == this) instance = null;
        handler.removeCallbacksAndMessages(null);
        if (VoiceEngine.get(this).isRunning()) VoiceEngine.get(this).requestCancel();
        super.onDestroy();
    }

    private int systemLanguage() {
        Locale loc = getResources().getConfiguration().getLocales().get(0);
        return "fa".equals(loc.getLanguage()) ? KeyboardView.LANG_FA : KeyboardView.LANG_EN;
    }

    private void applyThemeAndFeedback() {
        boolean dark;
        int mode = prefs.themeMode();
        if (mode == 1) dark = false;
        else if (mode == 2) dark = true;
        else dark = (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        theme = Theme.of(dark);
        if (kb != null) {
            kb.setTheme(theme, dark);
            kb.setFeedback(prefs.haptic(), prefs.sound());
        }
    }

    @Override
    public View onCreateInputView() {
        kb = new KeyboardView(this);
        kb.setListener(this);
        applyThemeAndFeedback();
        kb.setLanguage(currentLang);
        return kb;
    }

    @Override
    public void onStartInput(EditorInfo attribute, boolean restarting) {
        super.onStartInput(attribute, restarting);
        if (VoiceEngine.get(this).isRunning()) {
            VoiceEngine.get(this).requestCancel();
        }
        pendingStop = false;
        voiceTapMode = false;
        voiceWasListening = false;
    }

    @Override
    public void onStartInputView(EditorInfo info, boolean restarting) {
        super.onStartInputView(info, restarting);
        if (kb == null) return;
        applyThemeAndFeedback();
        int lang = prefs.language();
        currentLang = lang >= 0 ? lang : currentLang;
        kb.setVoiceState(KeyboardView.VOICE_IDLE, "", false);
        kb.resetForNewInput();
        kb.setLanguage(currentLang);
        kb.setVoiceStatusLanguage(currentLang == KeyboardView.LANG_EN);
        int inputType = info != null ? info.inputType : InputType.TYPE_CLASS_TEXT;
        int cls = inputType & InputType.TYPE_MASK_CLASS;
        if (cls == InputType.TYPE_CLASS_NUMBER || cls == InputType.TYPE_CLASS_PHONE
                || cls == InputType.TYPE_CLASS_DATETIME) {
            kb.setInitialPage(KeyboardView.PAGE_NUMBERS);
        }
        updateAutoShift();
        updateSuggestions();
    }

    @Override
    public void onFinishInputView(boolean finishingInput) {
        if (kb != null && kb.isVoiceActive()) {
            if (VoiceEngine.get(this).isRunning()) VoiceEngine.get(this).requestCancel();
            kb.setVoiceState(KeyboardView.VOICE_IDLE, "", false);
        }
        pendingStop = false;
        voiceTapMode = false;
        super.onFinishInputView(finishingInput);
    }

    @Override
    public void onFinishInput() {
        super.onFinishInput();
    }

    @Override
    public void onUpdateSelection(int oldSelStart, int oldSelEnd, int newSelStart, int newSelEnd,
                                  int candidatesStart, int candidatesEnd) {
        super.onUpdateSelection(oldSelStart, oldSelEnd, newSelStart, newSelEnd, candidatesStart, candidatesEnd);
        if (newSelStart != oldSelStart || newSelEnd != oldSelEnd) {
            updateAutoShift();
            updateSuggestions();
        }
    }

    @Override
    public void onConfigurationChanged(Configuration newConfig) {
        super.onConfigurationChanged(newConfig);
        applyThemeAndFeedback();
    }

    @Override
    public boolean onEvaluateFullscreenMode() {
        return false;
    }

    // ------------------------------------------------------------------ text plumbing

    private InputConnection ic() {
        return getCurrentInputConnection();
    }

    private String textBefore(int n) {
        InputConnection c = ic();
        if (c == null) return "";
        CharSequence cs = c.getTextBeforeCursor(n, 0);
        return cs == null ? "" : cs.toString();
    }

    private void commitText(String s) {
        InputConnection c = ic();
        if (c != null && s != null) c.commitText(s, 1);
    }

    private static boolean isWordChar(char ch, int lang) {
        if (ch == '\'' || ch == '\u200C') return true;
        if (lang == KeyboardView.LANG_FA) {
            return (ch >= 0x0600 && ch <= 0x06FF) || (ch >= 0xFB50 && ch <= 0xFEFF);
        }
        return Character.isLetter(ch);
    }

    private String currentWordPrefix() {
        String b = textBefore(48);
        int i = b.length();
        int count = 0;
        while (i > 0 && count < 32) {
            char ch = b.charAt(i - 1);
            if (!isWordChar(ch, currentLang)) break;
            i--;
            count++;
        }
        return b.substring(i);
    }

    private boolean isTextEditorForAutoCap() {
        EditorInfo ei = getCurrentInputEditorInfo();
        if (ei == null) return true;
        int t = ei.inputType;
        int cls = t & InputType.TYPE_MASK_CLASS;
        if (cls != InputType.TYPE_CLASS_TEXT) return false;
        int var = t & InputType.TYPE_MASK_VARIATION;
        if (var == InputType.TYPE_TEXT_VARIATION_PASSWORD
                || var == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD
                || var == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD
                || var == InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS
                || var == InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS
                || var == InputType.TYPE_TEXT_VARIATION_URI) return false;
        return true;
    }

    private void updateAutoShift() {
        if (kb == null) return;
        if (currentLang != KeyboardView.LANG_EN) {
            kb.setAutoShift(false);
            return;
        }
        boolean auto = false;
        if (isTextEditorForAutoCap()) {
            String b = textBefore(4);
            int i = b.length() - 1;
            while (i >= 0 && (b.charAt(i) == ' ' || b.charAt(i) == '\u00A0')) i--;
            if (i < 0) auto = true;
            else {
                char c = b.charAt(i);
                auto = (c == '.' || c == '!' || c == '?' || c == '\n');
            }
        }
        kb.setAutoShift(auto);
    }

    private void updateSuggestions() {
        if (kb == null) return;
        if (kb.isVoiceActive() || kb.getVoiceState() != KeyboardView.VOICE_IDLE) return;
        String prefix = currentWordPrefix();
        String[] s = sugg.suggest(currentLang, prefix);
        kb.setSuggestions(s);
    }

    private void afterEdit() {
        updateAutoShift();
        updateSuggestions();
    }

    private void learnWordBefore() {
        String prefix = currentWordPrefix();
        if (prefix.length() >= 2) sugg.learn(currentLang, prefix);
    }

    // ------------------------------------------------------------------ KeyboardView.Listener

    @Override
    public void onCommit(String text) {
        commitText(text);
        Log.d(TAG, "IME commit [" + text + "]");
        afterEdit();
    }

    @Override
    public void onSpace() {
        String b = textBefore(2);
        if (b.length() == 2 && b.charAt(1) == ' ' && Character.isLetterOrDigit(b.charAt(0))) {
            // iOS double-space -> period + space
            InputConnection c = ic();
            if (c != null) c.deleteSurroundingTextInCodePoints(1, 0);
            commitText(". ");
            Log.d(TAG, "IME double-space -> '. '");
        } else {
            learnWordBefore();
            commitText(" ");
            Log.d(TAG, "IME space");
        }
        afterEdit();
    }

    @Override
    public void onBackspace() {
        InputConnection c = ic();
        if (c == null) return;
        boolean done = false;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                c.deleteSurroundingTextInCodePoints(1, 0);
                done = true;
            } catch (Throwable ignored) {
            }
        }
        if (!done) c.deleteSurroundingText(1, 0);
        afterEdit();
    }

    @Override
    public void onEnter() {
        sendDefaultEditorAction(true);
        Log.d(TAG, "IME enter");
        afterEdit();
    }

    @Override
    public void onShiftChanged(boolean shifted) {
        // visual only; suggestions don't depend on shift
    }

    @Override
    public void onLanguageSwitch() {
        currentLang = currentLang == KeyboardView.LANG_FA ? KeyboardView.LANG_EN : KeyboardView.LANG_FA;
        prefs.setLanguage(currentLang);
        if (kb != null) {
            kb.setLanguage(currentLang);
            kb.setVoiceStatusLanguage(currentLang == KeyboardView.LANG_EN);
            kb.showSpaceFlash(currentLang == KeyboardView.LANG_FA ? "فارسی" : "English");
        }
        Log.d(TAG, "IME language -> " + (currentLang == KeyboardView.LANG_FA ? "fa" : "en"));
        afterEdit();
    }

    @Override
    public void onSuggestion(String word) {
        if (word == null || word.isEmpty()) return;
        String prefix = currentWordPrefix();
        InputConnection c = ic();
        if (c != null && !prefix.isEmpty()) {
            c.deleteSurroundingTextInCodePoints(prefix.length(), 0);
        }
        commitText(word + " ");
        sugg.learn(currentLang, word);
        Log.d(TAG, "IME suggestion -> " + word);
        afterEdit();
    }

    // ------------------------------------------------------------------ voice

    private String tr(String fa, String en) {
        return currentLang == KeyboardView.LANG_FA ? fa : en;
    }

    @Override
    public void onVoiceMicDown() {
        if (VoiceEngine.get(this).isRunning()) return;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
                && checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            if (kb != null) {
                kb.setVoiceState(KeyboardView.VOICE_MESSAGE, tr("دسترسی میکروفون داده نشده است", "Microphone permission is not granted"), true);
            }
            hideVoiceMessageLater(2800);
            try {
                Intent i = new Intent(this, MainActivity.class);
                i.setAction(MainActivity.ACTION_REQUEST_MIC);
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(i);
            } catch (Throwable t) {
                Log.w(TAG, "cannot open permission screen", t);
            }
            return;
        }
        voiceTapMode = false;
        pendingStop = false;
        voiceWasListening = false;
        String ds = prefs.debugVoiceSample();
        String want = currentLang == KeyboardView.LANG_FA ? "fa" : "en";
        boolean debugSample = ds != null && (ds.equals(want) || ds.equals("auto"));
        if (kb != null) {
            kb.setVoiceTapMode(false);
            kb.setVoicePartial("");
            kb.setVoiceStatusLanguage(currentLang == KeyboardView.LANG_EN);
            kb.setVoiceState(KeyboardView.VOICE_PREPARING, tr("آماده‌سازی موتور صوت…", "Preparing speech engine…"), false);
        }
        Log.d(TAG, "voice start lang=" + want + " debugSample=" + debugSample);
        VoiceEngine.get(this).start(currentLang, debugSample, engineCallback);
    }

    @Override
    public void onVoiceMicUp(long heldMs) {
        if (VoiceEngine.get(this).isRunning()) {
            if (kb == null) return;
            int st = kb.getVoiceState();
            if (st == KeyboardView.VOICE_LISTENING || st == KeyboardView.VOICE_PREPARING) {
                if (heldMs < 350 && !voiceTapMode) {
                    // tap: keep listening and show Stop / Cancel buttons (handled in tap mode)
                    voiceTapMode = true;
                    kb.setVoiceTapMode(true);
                    Log.d(TAG, "voice tap mode");
                } else {
                    stopVoiceNow();
                }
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
        if (kb != null) kb.setVoiceState(KeyboardView.VOICE_IDLE, "", false);
        Log.d(TAG, "voice cancelled");
    }

    @Override
    public void onVoicePermissionNeeded() {
        // handled inside onVoiceMicDown
    }

    private void stopVoiceNow() {
        pendingStop = false;
        if (kb == null) return;
        int st = kb.getVoiceState();
        if (st == KeyboardView.VOICE_LISTENING) {
            VoiceEngine.get(this).requestStop();
            kb.setVoiceState(KeyboardView.VOICE_WORKING, tr("در حال تبدیل به متن…", "Transcribing…"), false);
            Log.d(TAG, "voice stop requested");
        } else if (st == KeyboardView.VOICE_PREPARING) {
            pendingStop = true;
            Log.d(TAG, "voice stop pending until engine ready");
        }
    }

    private void hideVoiceMessageLater(long delay) {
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

    private final VoiceEngine.Callback engineCallback = new VoiceEngine.Callback() {
        @Override
        public void onPreparing(boolean cached) {
            if (kb == null) return;
            Log.d(TAG, "voice preparing cached=" + cached);
            if (!cached && kb.getVoiceState() == KeyboardView.VOICE_PREPARING) {
                kb.setVoiceState(KeyboardView.VOICE_PREPARING,
                        tr("آماده‌سازی موتور صوت (بار اول)…", "Preparing speech engine (first run)…"), false);
            }
        }

        @Override
        public void onListening() {
            voiceWasListening = true;
            if (kb == null) return;
            Log.d(TAG, "voice listening");
            if (pendingStop) {
                pendingStop = false;
                VoiceEngine.get(HellboyImeService.this).requestStop();
                kb.setVoiceState(KeyboardView.VOICE_WORKING, tr("در حال تبدیل به متن…", "Transcribing…"), false);
                Log.d(TAG, "voice stop requested (pending)");
                return;
            }
            kb.setVoiceState(KeyboardView.VOICE_LISTENING, tr("در حال شنیدن…", "Listening…"), false);
            kb.setVoiceTapMode(voiceTapMode);
        }

        @Override
        public void onPartial(String text) {
            if (kb != null) kb.setVoicePartial(text);
        }

        @Override
        public void onLevel(float level) {
            if (kb != null) kb.pushVoiceLevel(level);
        }

        @Override
        public void onFinal(String text) {
            Log.d(TAG, "ASR_RESULT: " + text);
            if (kb != null) {
                kb.setVoiceState(KeyboardView.VOICE_IDLE, "", false);
                commitText(text);
                Log.d(TAG, "IME commit [" + text + "] (voice)");
                afterEdit();
            }
            voiceTapMode = false;
        }

        @Override
        public void onCancelled() {
            if (kb != null) kb.setVoiceState(KeyboardView.VOICE_IDLE, "", false);
            afterEdit();
        }

        @Override
        public void onError(String message) {
            Log.w(TAG, "voice error: " + message);
            if (kb != null) {
                kb.setVoiceState(KeyboardView.VOICE_MESSAGE, message, true);
                hideVoiceMessageLater(2600);
            }
            voiceTapMode = false;
        }
    };
}
