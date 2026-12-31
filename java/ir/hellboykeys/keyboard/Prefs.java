package ir.hellboykeys.keyboard;

import android.content.Context;
import android.content.SharedPreferences;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/** Small SharedPreferences wrapper shared by the IME service and the settings activity. */
public final class Prefs {
    private static final String NAME = "hellboykeys";
    private final SharedPreferences sp;

    public Prefs(Context ctx) {
        sp = ctx.getApplicationContext().getSharedPreferences(NAME, Context.MODE_PRIVATE);
    }

    // ---- language: 0 = English, 1 = Persian; -1 = not chosen yet (use system locale)
    public int language() {
        return sp.getInt("lang", -1);
    }

    public void setLanguage(int lang) {
        sp.edit().putInt("lang", lang).apply();
    }

    // ---- theme: 0 = auto (follow system), 1 = light, 2 = dark
    public int themeMode() {
        return sp.getInt("theme", 0);
    }

    public void setThemeMode(int mode) {
        sp.edit().putInt("theme", mode).apply();
    }

    public boolean haptic() {
        return sp.getBoolean("haptic", true);
    }

    public void setHaptic(boolean on) {
        sp.edit().putBoolean("haptic", on).apply();
    }

    public boolean sound() {
        return sp.getBoolean("sound", true);
    }

    public void setSound(boolean on) {
        sp.edit().putBoolean("sound", on).apply();
    }

    /**
     * Debug/testing hook only: when set to "fa" or "en", the keyboard microphone button
     * runs the same Vosk recognition pipeline on the bundled sample WAV instead of the
     * device microphone. Used to test the voice flow on devices without a microphone.
     */
    public String debugVoiceSample() {
        return sp.getString("debugVoiceSample", null);
    }

    public void setDebugVoiceSample(String lang) {
        if (lang == null) sp.edit().remove("debugVoiceSample").apply();
        else sp.edit().putString("debugVoiceSample", lang).apply();
    }

    // ---- learned words (most recent first)
    public List<String> learned(int lang) {
        String key = lang == 0 ? "learned_en" : "learned_fa";
        String raw = sp.getString(key, "");
        List<String> out = new ArrayList<>();
        if (raw != null && !raw.isEmpty()) {
            for (String w : raw.split(" ")) {
                if (!w.isEmpty()) out.add(w);
            }
        }
        return out;
    }

    public void addLearned(int lang, String word) {
        if (word == null) return;
        word = word.trim().toLowerCase();
        if (word.length() < 2) return;
        String key = lang == 0 ? "learned_en" : "learned_fa";
        List<String> list = learned(lang);
        list.remove(word);
        list.add(0, word);
        while (list.size() > 150) list.remove(list.size() - 1);
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < list.size(); i++) {
            if (i > 0) sb.append(' ');
            sb.append(list.get(i));
        }
        sp.edit().putString(key, sb.toString()).apply();
    }

    public void clearLearned() {
        sp.edit().remove("learned_en").remove("learned_fa").apply();
    }

    public int keyboardHeightPreset() {
        // 0 = standard, 1 = tall (iOS-like sheet with a little breathing room)
        return sp.getInt("heightPreset", 0);
    }

    public void setKeyboardHeightPreset(int p) {
        sp.edit().putInt("heightPreset", p).apply();
    }
}
