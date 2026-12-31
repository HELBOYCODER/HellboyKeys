package ir.hellboykeys.keyboard;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.text.Editable;
import android.text.InputType;
import android.text.TextWatcher;
import android.util.Log;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.inputmethod.InputMethodManager;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.CompoundButton;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.util.List;

/** HellboyKeys setup, theme/language/feedback settings and offline voice self-test screen. */
public class MainActivity extends Activity {
    public static final String ACTION_REQUEST_MIC = "ir.hellboykeys.REQUEST_MIC";
    private static final String TAG = "HellboyTest";
    private static final int REQ_MIC = 41;

    private Prefs prefs;
    private TextView tvStatus;
    private EditText editText;
    private TextView tvAsrResult;
    private CheckBox cbDebug;

    private int dp(float v) {
        return Math.round(TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, getResources().getDisplayMetrics()));
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        prefs = new Prefs(this);
        setContentView(buildUi());
        if (ACTION_REQUEST_MIC.equals(getIntent().getAction())) requestMicIfNeeded();
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        if (ACTION_REQUEST_MIC.equals(intent.getAction())) requestMicIfNeeded();
    }

    private void requestMicIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
                && checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, REQ_MIC);
        }
    }

    private TextView label(String text, float sp, boolean bold, int color) {
        TextView tv = new TextView(this);
        tv.setText(text);
        tv.setTextSize(sp);
        tv.setTextColor(color);
        if (bold) tv.setTypeface(Typeface.DEFAULT_BOLD);
        tv.setPadding(0, dp(6), 0, dp(4));
        return tv;
    }

    private Button button(String text, View.OnClickListener l) {
        Button b = new Button(this);
        b.setText(text);
        b.setAllCaps(false);
        b.setTextSize(14);
        b.setOnClickListener(l);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, dp(2), dp(6), dp(2));
        b.setLayoutParams(lp);
        return b;
    }

    private LinearLayout row() {
        LinearLayout r = new LinearLayout(this);
        r.setOrientation(LinearLayout.HORIZONTAL);
        r.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        r.setGravity(Gravity.CENTER_VERTICAL);
        return r;
    }

    private View buildUi() {
        ScrollView sv = new ScrollView(this);
        sv.setFillViewport(true);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        root.setPadding(dp(18), dp(22), dp(18), dp(22));
        root.setBackgroundColor(0xFF111518);
        sv.addView(root);

        TextView title = new TextView(this);
        title.setText("HellboyKeys");
        title.setTextSize(28);
        title.setTextColor(Color.WHITE);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        root.addView(title);

        TextView sub = label("کیبورد فارسی و انگلیسی شبیه کیبورد آیفون + ویس آفلاین (Vosk)", 14, false, 0xFFB0B9BF);
        root.addView(sub);

        tvStatus = label("", 14, true, 0xFFFFB347);
        root.addView(tvStatus);

        LinearLayout setupRow = row();
        setupRow.addView(button("۱. فعال‌سازی کیبورد", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(new Intent(Settings.ACTION_INPUT_METHOD_SETTINGS));
            }
        }));
        setupRow.addView(button("۲. انتخاب کیبورد", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                InputMethodManager imm = (InputMethodManager) getSystemService(Context.INPUT_METHOD_SERVICE);
                if (imm != null) imm.showInputMethodPicker();
            }
        }));
        root.addView(setupRow);

        // ---- text field for trying the keyboard
        root.addView(label("میدان تست تایپ (روی آن بزنید تا کیبورد بیاید):", 14, false, 0xFFB0BFBF));
        editText = new EditText(this);
        editText.setHint("اینجا تایپ کن…");
        editText.setHintTextColor(0xFF7E868E);
        editText.setTextColor(Color.WHITE);
        editText.setTextSize(20);
        editText.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE
                | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES);
        editText.setGravity(Gravity.TOP | Gravity.START);
        editText.setMinLines(3);
        GradientDrawable bg = new GradientDrawable();
        bg.setColor(0xFF1F2429);
        bg.setCornerRadius(dp(12));
        bg.setStroke(dp(1), 0xFF39444B);
        editText.setBackground(bg);
        editText.setPadding(dp(12), dp(10), dp(12), dp(10));
        LinearLayout.LayoutParams elp = new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(130));
        elp.setMargins(0, dp(4), 0, dp(8));
        editText.setLayoutParams(elp);
        editText.addTextChangedListener(new TextWatcher() {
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
            }
        });
        root.addView(editText);

        LinearLayout editRow = row();
        editRow.addView(button("پاک کردن متن", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                editText.setText("");
                editText.setSelection(0);
            }
        }));
        editRow.addView(button("نمایش کیبورد", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                editText.requestFocus();
                InputMethodManager imm = (InputMethodManager) getSystemService(Context.INPUT_METHOD_SERVICE);
                if (imm != null) imm.showSoftInput(editText, InputMethodManager.SHOW_IMPLICIT);
            }
        }));
        editRow.addView(button("بازیگوشی کیبورد ▶", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Intent i = new Intent(MainActivity.this, PlaygroundActivity.class);
                int lang = prefs.language();
                i.putExtra("lang", lang == KeyboardView.LANG_FA ? "fa" : "en");
                startActivity(i);
            }
        }));
        root.addView(editRow);

        // ---- language
        root.addView(label("زبان پیش‌فرض کیبورد (با دکمهٔ کره روی کیبورد هم عوض می‌شود):", 14, false, 0xFFB0B9BF));
        LinearLayout langRow = row();
        langRow.addView(button("English", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                prefs.setLanguage(KeyboardView.LANG_EN);
                HellboyImeService.reloadFromPrefs();
                toast("زبان کیبورد: English");
            }
        }));
        langRow.addView(button("فارسی", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                prefs.setLanguage(KeyboardView.LANG_FA);
                HellboyImeService.reloadFromPrefs();
                toast("زبان کیبورد: فارسی");
            }
        }));
        root.addView(langRow);

        // ---- theme
        root.addView(label("تم کیبورد:", 14, false, 0xFFB0B9BF));
        LinearLayout themeRow = row();
        themeRow.addView(button("خودکار (سیستم)", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                setKbTheme(0);
            }
        }));
        themeRow.addView(button("روشن", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                setKbTheme(1);
            }
        }));
        themeRow.addView(button("تیره", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                setKbTheme(2);
            }
        }));
        root.addView(themeRow);

        // ---- feedback
        LinearLayout fbRow = row();
        CheckBox cbHaptic = new CheckBox(this);
        cbHaptic.setText("لرزش");
        cbHaptic.setTextColor(Color.WHITE);
        cbHaptic.setChecked(prefs.haptic());
        cbHaptic.setOnCheckedChangeListener(new CompoundButton.OnCheckedChangeListener() {
            @Override
            public void onCheckedChanged(CompoundButton buttonView, boolean isChecked) {
                prefs.setHaptic(isChecked);
                HellboyImeService.reloadFromPrefs();
            }
        });
        fbRow.addView(cbHaptic);
        CheckBox cbSound = new CheckBox(this);
        cbSound.setText("صدای کلیک");
        cbSound.setTextColor(Color.WHITE);
        cbSound.setChecked(prefs.sound());
        cbSound.setOnCheckedChangeListener(new CompoundButton.OnCheckedChangeListener() {
            @Override
            public void onCheckedChanged(CompoundButton buttonView, boolean isChecked) {
                prefs.setSound(isChecked);
                HellboyImeService.reloadFromPrefs();
            }
        });
        fbRow.addView(cbSound);
        root.addView(fbRow);

        // ---- voice test
        root.addView(label("تست موتور صوت آفلاین (Vosk — مدل‌های فارسی و انگلیسی داخل اپ):", 14, false, 0xFFB0B9BF));
        LinearLayout voiceRow = row();
        voiceRow.addView(button("تست نمونهٔ فارسی", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                runSampleTest(KeyboardView.LANG_FA);
            }
        }));
        voiceRow.addView(button("تست نمونهٔ انگلیسی", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                runSampleTest(KeyboardView.LANG_EN);
            }
        }));
        root.addView(voiceRow);

        tvAsrResult = label("", 15, true, Color.WHITE);
        tvAsrResult.setTextIsSelectable(true);
        root.addView(tvAsrResult);

        LinearLayout micRow = row();
        micRow.addView(button("دادن دسترسی میکروفون", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                requestMicIfNeeded();
            }
        }));
        root.addView(micRow);

        cbDebug = new CheckBox(this);
        cbDebug.setText("حالت تست: در کیبورد به‌جای میکروفون، فایل نمونه پخش شود");
        cbDebug.setTextSize(13);
        cbDebug.setTextColor(0xFFB0B9BF);
        String ds = prefs.debugVoiceSample();
        cbDebug.setChecked(ds != null && ds.equals("auto"));
        cbDebug.setOnCheckedChangeListener(new CompoundButton.OnCheckedChangeListener() {
            @Override
            public void onCheckedChanged(CompoundButton buttonView, boolean isChecked) {
                prefs.setDebugVoiceSample(isChecked ? "auto" : null);
            }
        });
        root.addView(cbDebug);

        TextView footer = label("نسخه 1.0.0 · GPL-3.0-or-later · github.com/HELBOYCODER/HellboyKeys (android)", 12, false, 0xFF7E868E);
        root.addView(footer);
        return sv;
    }

    private void setKbTheme(int mode) {
        prefs.setThemeMode(mode);
        HellboyImeService.reloadFromPrefs();
        toast("تم: " + (mode == 0 ? "خودکار" : mode == 1 ? "روشن" : "تیره"));
    }

    private void toast(String s) {
        Toast.makeText(this, s, Toast.LENGTH_SHORT).show();
    }

    private void runSampleTest(int lang) {
        if (VoiceEngine.get(this).isRunning()) {
            tvAsrResult.setText("موتور صوت مشغول است؛ چند لحظه بعد امتحان کنید.");
            return;
        }
        final String langName = lang == KeyboardView.LANG_FA ? "fa" : "en";
        tvAsrResult.setText("در حال آماده‌سازی موتور صوت…");
        VoiceEngine.get(this).transcribeSample(lang, new VoiceEngine.Callback() {
            @Override
            public void onPreparing(boolean cached) {
                if (!cached) tvAsrResult.setText("بار اول: آماده‌سازی مدل صوت (چند ثانیه)…");
            }

            @Override
            public void onListening() {
            }

            @Override
            public void onPartial(String text) {
                tvAsrResult.setText("… " + text);
            }

            @Override
            public void onLevel(float level) {
            }

            @Override
            public void onFinal(String text) {
                tvAsrResult.setText("نتیجه (" + langName + "): «" + text + "»");
                Log.d(TAG, "ASR_SAMPLE_" + langName.toUpperCase() + "=" + text);
            }

            @Override
            public void onCancelled() {
                tvAsrResult.setText("لغو شد");
            }

            @Override
            public void onError(String message) {
                tvAsrResult.setText("خطا: " + message);
                Log.d(TAG, "ASR_SAMPLE_" + langName.toUpperCase() + "_ERROR=" + message);
            }
        });
    }

    private boolean isImeEnabled() {
        InputMethodManager imm = (InputMethodManager) getSystemService(Context.INPUT_METHOD_SERVICE);
        if (imm == null) return false;
        String myId = getPackageName() + "/" + HellboyImeService.class.getName();
        List<android.view.inputmethod.InputMethodInfo> list = imm.getEnabledInputMethodList();
        for (android.view.inputmethod.InputMethodInfo info : list) {
            if (myId.equals(info.getId())) return true;
        }
        return false;
    }

    private boolean isImeSelected() {
        String cur = Settings.Secure.getString(getContentResolver(), Settings.Secure.DEFAULT_INPUT_METHOD);
        String myId = getPackageName() + "/" + HellboyImeService.class.getName();
        return myId.equals(cur);
    }

    @Override
    protected void onResume() {
        super.onResume();
        boolean en = isImeEnabled();
        boolean sel = isImeSelected();
        if (sel) tvStatus.setText("کیبورد HellboyKeys فعال و انتخاب شده است ✓");
        else if (en) tvStatus.setText("کیبورد فعال است؛ با دکمهٔ «انتخاب کیبورد» آن را انتخاب کنید.");
        else tvStatus.setText("کیبورد هنوز فعال نشده؛ دکمهٔ «فعال‌سازی کیبورد» را بزنید و HellboyKeys را روشن کنید.");
        if (cbDebug != null) {
            String ds = prefs.debugVoiceSample();
            cbDebug.setChecked(ds != null && ds.equals("auto"));
        }
    }
}
