package ir.hellboykeys.keyboard;

import android.content.Context;
import android.util.Log;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;

/**
 * Lightweight on-device suggestion engine: bundled frequency word lists (top 8000 words per
 * language) + words the user typed (persisted in prefs). No network, no big dictionary.
 */
public final class SuggestionEngine {
    private static final String TAG = "HellboyKeys";
    private final Prefs prefs;
    private final List<String>[] words;
    private final HashSet<String>[] sets;

    @SuppressWarnings("unchecked")
    public SuggestionEngine(Context ctx, Prefs prefs) {
        this.prefs = prefs;
        words = new List[2];
        sets = new HashSet[2];
        words[0] = load(ctx, "words/en.txt");
        words[1] = load(ctx, "words/fa.txt");
        sets[0] = new HashSet<>(words[0]);
        sets[1] = new HashSet<>(words[1]);
    }

    private static List<String> load(Context ctx, String path) {
        List<String> out = new ArrayList<>(8200);
        try (BufferedReader br = new BufferedReader(new InputStreamReader(ctx.getAssets().open(path), "UTF-8"))) {
            String line;
            while ((line = br.readLine()) != null) {
                line = line.trim();
                if (!line.isEmpty()) out.add(line);
            }
        } catch (Throwable t) {
            Log.w(TAG, "wordlist load failed: " + path, t);
        }
        return out;
    }

    public static String normalize(int lang, String s) {
        if (s == null) return "";
        s = s.toLowerCase();
        if (lang == 1) s = s.replace('ي', 'ی').replace('ك', 'ک');
        return s;
    }

    public String[] suggest(int lang, String rawPrefix) {
        String prefix = normalize(lang, rawPrefix);
        String[] out = new String[3];
        int n = 0;
        List<String> learned = prefs.learned(lang);
        if (prefix.isEmpty()) {
            for (String w : learned) {
                if (n >= 3) break;
                out[n++] = w;
            }
            String[] def = lang == 1 ? new String[]{"و", "که", "در"} : new String[]{"I", "the", "and"};
            for (String w : def) {
                if (n >= 3) break;
                if (!contains(out, n, w)) out[n++] = w;
            }
            return out;
        }
        // learned words first
        for (String w : learned) {
            if (n >= 3) break;
            if (w.length() > prefix.length() && w.startsWith(prefix)) out[n++] = w;
        }
        // frequency list
        List<String> dict = words[lang];
        for (int i = 0; i < dict.size() && n < 3; i++) {
            String w = dict.get(i);
            if (w.length() > prefix.length() && w.startsWith(prefix) && !contains(out, n, w)) {
                out[n++] = w;
            }
        }
        // if nothing found, offer the typed word itself as a candidate
        if (n == 0) return new String[]{"", "", ""};
        return out;
    }

    private static boolean contains(String[] arr, int n, String w) {
        for (int i = 0; i < n; i++) if (w.equals(arr[i])) return true;
        return false;
    }

    public void learn(int lang, String word) {
        if (word == null) return;
        word = normalize(lang, word.trim());
        if (word.length() < 2) return;
        if (word.length() > 28) return;
        prefs.addLearned(lang, word);
    }
}
